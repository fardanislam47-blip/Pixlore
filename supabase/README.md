# Pixlore Phase 1: Supabase Backend & Authentication Setup

## 1. Create Supabase Project
1. Go to [supabase.com](https://supabase.com) and create a new project.
2. Open **SQL Editor** and run [`migrations/001_phase1_auth_profiles.sql`](migrations/001_phase1_auth_profiles.sql).

## 2. Configure Authentication Providers
1. In **Authentication → URL Configuration**:
   - Add **Redirect URLs**:
     - `https://pixlore.app/index.html` (for the Windows WebView2 Desktop App)
     - `http://localhost:8080/Pixlore.html` (optional, for local browser testing)
2. In **Authentication → Providers → Email**:
   - Ensure **Email** provider is enabled.
   - *(Optional)* Disable "Confirm email" during testing if you want instant login after signup, or keep it enabled for production SaaS security.
3. In **Authentication → Providers → Google**:
   - Enable **Google** and enter your Google Cloud OAuth **Client ID** and **Client Secret**.
   - In Google Cloud Console, add your Supabase callback URL (`https://<YOUR-PROJECT-REF>.supabase.co/auth/v1/callback`) to Authorized Redirect URIs.

## 3. Connect the Desktop App (Public Keys Only)
1. In **Project Settings → API**, copy:
   - **Project URL** (`https://<YOUR-PROJECT-REF>.supabase.co`)
   - **anon / public key** (safe to include in client apps; protected by RLS)
2. **NEVER** copy or embed the `service_role` secret key anywhere in `src/index.html`, `Pixlore.html`, or `desktop/PixloreApp.cs`.
3. In `src/index.html`, set `AUTH_CONFIG.supabaseUrl` and `AUTH_CONFIG.supabaseAnonKey` (then run `update-version.ps1` or sync to `Pixlore.html`).

## 4. Assign the Owner Role (Manual Only)
1. Open Pixlore and register/sign in with your personal Owner account.
2. By default, the database trigger assigns `role = 'customer'`.
3. In **Supabase → SQL Editor**, run:
   ```sql
   UPDATE public.profiles
   SET role = 'owner'
   WHERE lower(email) = lower('your-owner-email@gmail.com');
   ```
4. Re-open or refresh Pixlore — your profile will now show the **Owner** role from the database.
