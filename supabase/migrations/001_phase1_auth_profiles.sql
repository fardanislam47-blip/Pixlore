-- ============================================================================
-- Pixlore SaaS - Phase 1: Authentication, Profiles, Roles & Row Level Security
-- ============================================================================
-- Run this script in your Supabase Dashboard -> SQL Editor.
-- Guarantees:
--   1. Every new user (Email or Google OAuth) is ALWAYS assigned role = 'customer'.
--   2. Clients can NEVER self-assign 'owner' or modify 'role' / 'credits_balance'.
--   3. Only a manual SQL Editor / service_role operation can promote an Owner.
-- ============================================================================

-- 1. Role enum ('customer' | 'owner')
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'user_role' AND typnamespace = 'public'::regnamespace) THEN
    CREATE TYPE public.user_role AS ENUM ('customer', 'owner');
  END IF;
END
$$;

-- 2. Customer & Owner profiles table linked 1:1 with Supabase auth.users
CREATE TABLE IF NOT EXISTS public.profiles (
  id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email text NOT NULL UNIQUE,
  full_name text,
  avatar_url text,
  auth_provider text NOT NULL DEFAULT 'email',
  role public.user_role NOT NULL DEFAULT 'customer',
  credits_balance integer NOT NULL DEFAULT 100 CHECK (credits_balance >= 0),
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_profiles_email ON public.profiles (lower(email));
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles (role);

-- 3. Automatically update updated_at timestamp
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

-- 4. Server-controlled profile creation on signup (ALWAYS role = 'customer')
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_name text;
  v_avatar text;
  v_provider text;
BEGIN
  v_name := COALESCE(
    NULLIF(trim(NEW.raw_user_meta_data ->> 'full_name'), ''),
    NULLIF(trim(NEW.raw_user_meta_data ->> 'name'), ''),
    split_part(COALESCE(NEW.email, ''), '@', 1)
  );
  v_avatar := NULLIF(trim(NEW.raw_user_meta_data ->> 'avatar_url'), '');
  v_provider := COALESCE(NULLIF(trim(NEW.raw_app_meta_data ->> 'provider'), ''), 'email');

  INSERT INTO public.profiles (
    id,
    email,
    full_name,
    avatar_url,
    auth_provider,
    role,
    credits_balance
  )
  VALUES (
    NEW.id,
    lower(COALESCE(NEW.email, '')),
    v_name,
    v_avatar,
    v_provider,
    'customer', -- Hardcoded: 'owner' can NEVER be assigned during registration
    100         -- Initial starter credits for new customers (managed server-side in Phase 2)
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- 5. Protect sensitive columns (role, credits_balance, is_active, email, id)
--    Even though RLS lets users update their own row, this trigger blocks
--    any non-service_role / non-admin client from tampering with protected fields.
CREATE OR REPLACE FUNCTION public.protect_profile_sensitive_columns()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF current_user IN ('anon', 'authenticated') THEN
    IF NEW.role IS DISTINCT FROM OLD.role THEN
      RAISE EXCEPTION 'Forbidden: role cannot be modified by client';
    END IF;
    IF NEW.credits_balance IS DISTINCT FROM OLD.credits_balance THEN
      RAISE EXCEPTION 'Forbidden: credits_balance cannot be modified by client';
    END IF;
    IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
      RAISE EXCEPTION 'Forbidden: is_active cannot be modified by client';
    END IF;
    IF NEW.id IS DISTINCT FROM OLD.id THEN
      RAISE EXCEPTION 'Forbidden: id cannot be modified';
    END IF;
    IF NEW.email IS DISTINCT FROM OLD.email THEN
      RAISE EXCEPTION 'Forbidden: email must be changed through auth';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_columns ON public.profiles;
CREATE TRIGGER trg_protect_profile_columns
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.protect_profile_sensitive_columns();

-- 6. Enable Row Level Security (RLS)
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Drop existing policies if re-running migration
DROP POLICY IF EXISTS "Users can view own profile" ON public.profiles;
DROP POLICY IF EXISTS "Users can update own safe profile fields" ON public.profiles;

-- Policy: Authenticated users can ONLY read their own profile
CREATE POLICY "Users can view own profile"
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (auth.uid() = id);

-- Policy: Authenticated users can ONLY update their own row (protected fields guarded by trigger)
CREATE POLICY "Users can update own safe profile fields"
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = id)
  WITH CHECK (auth.uid() = id);

-- NOTE: Intentionally NO INSERT or DELETE policies for 'anon' or 'authenticated'.
-- Profiles are created exclusively by on_auth_user_created and deleted via auth.users cascade.

-- ============================================================================
-- MANUAL OWNER PROMOTION (Run once in Supabase SQL Editor after signing up)
-- ============================================================================
-- Replace with your own email address after registering your account:
--
--   UPDATE public.profiles
--   SET role = 'owner'
--   WHERE lower(email) = lower('your-owner-email@gmail.com');
--
-- Verify:
--   SELECT id, email, role, credits_balance FROM public.profiles WHERE role = 'owner';
-- ============================================================================
