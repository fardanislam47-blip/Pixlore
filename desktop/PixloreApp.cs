using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Net;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace PixloreDesktop
{
    public static class Program
    {
        private static string binDir;
        private static string appHtmlDir;

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        private static extern bool SetDllDirectory(string lpPathName);

        [STAThread]
        public static void Main()
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            string appDataRoot = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Pixlore"
            );
            binDir = Path.Combine(appDataRoot, "bin");
            appHtmlDir = Path.Combine(appDataRoot, "app");
            Directory.CreateDirectory(binDir);
            Directory.CreateDirectory(appHtmlDir);

            ExtractResourceIfUpdated("WebView2Loader.dll", Path.Combine(binDir, "WebView2Loader.dll"));
            ExtractResourceIfUpdated("Microsoft.Web.WebView2.Core.dll", Path.Combine(binDir, "Microsoft.Web.WebView2.Core.dll"));
            ExtractResourceIfUpdated("Microsoft.Web.WebView2.WinForms.dll", Path.Combine(binDir, "Microsoft.Web.WebView2.WinForms.dll"));
            ExtractResourceIfUpdated("Pixlore.ico", Path.Combine(appDataRoot, "Pixlore.ico"));

            SeedInitialAppFromResources(appHtmlDir);

            SetDllDirectory(binDir);
            AppDomain.CurrentDomain.AssemblyResolve += ResolveEmbeddedAssembly;

            RunAppForm(appDataRoot, appHtmlDir);
        }

        [MethodImpl(MethodImplOptions.NoInlining)]
        private static void RunAppForm(string appDataRoot, string htmlDir)
        {
            Application.Run(new PixloreForm(appDataRoot, htmlDir));
        }

        private static Assembly ResolveEmbeddedAssembly(object sender, ResolveEventArgs args)
        {
            try
            {
                string shortName = new AssemblyName(args.Name).Name + ".dll";
                string candidate = Path.Combine(binDir, shortName);
                if (File.Exists(candidate))
                {
                    return Assembly.LoadFrom(candidate);
                }
            }
            catch { }
            return null;
        }

        private static void ExtractResourceIfUpdated(string resourceName, string targetPath)
        {
            Assembly asm = Assembly.GetExecutingAssembly();
            using (Stream s = asm.GetManifestResourceStream(resourceName))
            {
                if (s == null) return;
                if (File.Exists(targetPath) && new FileInfo(targetPath).Length == s.Length)
                {
                    return;
                }
                using (FileStream fs = File.Create(targetPath))
                {
                    s.CopyTo(fs);
                }
            }
        }

        private static void SeedInitialAppFromResources(string htmlDir)
        {
            string targetHtml = Path.Combine(htmlDir, "index.html");
            string targetVer = Path.Combine(htmlDir, "version.json");

            Assembly asm = Assembly.GetExecutingAssembly();
            int embeddedCode = 0;
            string embeddedVerJson = null;
            using (Stream vs = asm.GetManifestResourceStream("version.json"))
            {
                if (vs != null)
                {
                    using (StreamReader sr = new StreamReader(vs, Encoding.UTF8))
                    {
                        embeddedVerJson = sr.ReadToEnd();
                    }
                    embeddedCode = ReadVersionCodeFromText(embeddedVerJson);
                }
            }

            int currentCode = File.Exists(targetVer)
                ? ReadVersionCodeFromText(File.ReadAllText(targetVer, Encoding.UTF8))
                : 0;

            if (!File.Exists(targetHtml) || embeddedCode > currentCode)
            {
                using (Stream hs = asm.GetManifestResourceStream("index.html"))
                {
                    if (hs != null)
                    {
                        using (FileStream fs = File.Create(targetHtml))
                        {
                            hs.CopyTo(fs);
                        }
                    }
                }
                if (!string.IsNullOrEmpty(embeddedVerJson))
                {
                    File.WriteAllText(targetVer, embeddedVerJson, new UTF8Encoding(false));
                }
            }
        }

        private static int ReadVersionCodeFromText(string text)
        {
            try
            {
                JavaScriptSerializer js = new JavaScriptSerializer();
                Dictionary<string, object> d = js.Deserialize<Dictionary<string, object>>(text);
                if (d != null && d.ContainsKey("versionCode"))
                {
                    return Convert.ToInt32(d["versionCode"]);
                }
            }
            catch { }
            return 0;
        }
    }

    public class PixloreForm : Form
    {
        private const string VirtualHost = "pixlore.app";
        private const string LocalWorkspaceUpdateJson = @"C:\Users\theva\.gemini\antigravity\scratch\Pixlore\update.json";
        private const string LocalWorkspaceHtml = @"C:\Users\theva\.gemini\antigravity\scratch\Pixlore\src\index.html";

        private readonly WebView2 webView;
        private readonly string appDataRoot;
        private readonly string appHtmlDir;
        private readonly string userDataDir;
        private readonly JavaScriptSerializer json = new JavaScriptSerializer();

        [DllImport("dwmapi.dll")]
        private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

        public PixloreForm(string dataRoot, string htmlDir)
        {
            ServicePointManager.SecurityProtocol = SecurityProtocolType.Tls12 | (SecurityProtocolType)3072;

            appDataRoot = dataRoot;
            appHtmlDir = htmlDir;
            userDataDir = Path.Combine(appDataRoot, "UserData");
            Directory.CreateDirectory(userDataDir);

            Text = "Pixlore";
            Width = 1280;
            Height = 860;
            MinimumSize = new Size(820, 620);
            StartPosition = FormStartPosition.CenterScreen;
            BackColor = Color.FromArgb(10, 10, 10);

            try
            {
                string icoPath = Path.Combine(appDataRoot, "Pixlore.ico");
                if (File.Exists(icoPath))
                {
                    Icon = new Icon(icoPath);
                }
                else
                {
                    Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
                }
            }
            catch { }

            webView = new WebView2();
            webView.Dock = DockStyle.Fill;
            webView.DefaultBackgroundColor = Color.FromArgb(10, 10, 10);
            Controls.Add(webView);

            Load += OnFormLoad;
        }

        protected override void OnHandleCreated(EventArgs e)
        {
            base.OnHandleCreated(e);
            try
            {
                int useDark = 1;
                DwmSetWindowAttribute(Handle, 20, ref useDark, sizeof(int));
            }
            catch { }
        }

        private int ReadVersionCode(string verFile)
        {
            try
            {
                if (!File.Exists(verFile)) return 0;
                Dictionary<string, object> d = json.Deserialize<Dictionary<string, object>>(File.ReadAllText(verFile, Encoding.UTF8));
                if (d != null && d.ContainsKey("versionCode"))
                {
                    return Convert.ToInt32(d["versionCode"]);
                }
            }
            catch { }
            return 0;
        }

        private string ReadVersionName(string verFile)
        {
            try
            {
                if (!File.Exists(verFile)) return "1.0.0";
                Dictionary<string, object> d = json.Deserialize<Dictionary<string, object>>(File.ReadAllText(verFile, Encoding.UTF8));
                if (d != null && d.ContainsKey("versionName"))
                {
                    return Convert.ToString(d["versionName"]);
                }
            }
            catch { }
            return "1.0.0";
        }

        private async void OnFormLoad(object sender, EventArgs e)
        {
            try
            {
                CoreWebView2Environment env = await CoreWebView2Environment.CreateAsync(null, userDataDir);
                await webView.EnsureCoreWebView2Async(env);

                webView.CoreWebView2.Settings.AreDefaultContextMenusEnabled = true;
                webView.CoreWebView2.Settings.AreDevToolsEnabled = true;
                webView.CoreWebView2.Settings.IsStatusBarEnabled = false;

                webView.CoreWebView2.SetVirtualHostNameToFolderMapping(
                    VirtualHost,
                    appHtmlDir,
                    CoreWebView2HostResourceAccessKind.Allow
                );

                webView.CoreWebView2.WebMessageReceived += OnWebMessageReceived;
                webView.CoreWebView2.NewWindowRequested += OnNewWindowRequested;

                webView.CoreWebView2.Navigate("https://" + VirtualHost + "/index.html");
            }
            catch (Exception ex)
            {
                MessageBox.Show("Could not start Pixlore WebView2:\n" + ex.Message, "Pixlore Error", MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
        }

        private void OnNewWindowRequested(object sender, CoreWebView2NewWindowRequestedEventArgs e)
        {
            if (!string.IsNullOrEmpty(e.Uri) && e.Uri.StartsWith("http", StringComparison.OrdinalIgnoreCase))
            {
                e.Handled = true;
                try { Process.Start(new ProcessStartInfo(e.Uri) { UseShellExecute = true }); } catch { }
            }
        }

        private void OnWebMessageReceived(object sender, CoreWebView2WebMessageReceivedEventArgs e)
        {
            try
            {
                string raw = e.TryGetWebMessageAsString();
                Dictionary<string, object> msg = json.Deserialize<Dictionary<string, object>>(raw);
                if (msg == null || !msg.ContainsKey("type")) return;

                string type = Convert.ToString(msg["type"]);
                if (type == "checkUpdate")
                {
                    string feedUrl = msg.ContainsKey("feedUrl") ? Convert.ToString(msg["feedUrl"]) : "";
                    bool silent = msg.ContainsKey("silent") && Convert.ToBoolean(msg["silent"]);
                    ThreadPool.QueueUserWorkItem(delegate { CheckUpdateWorker(feedUrl, silent); });
                }
                else if (type == "runUpdate")
                {
                    Dictionary<string, object> info = msg.ContainsKey("info") ? msg["info"] as Dictionary<string, object> : null;
                    ThreadPool.QueueUserWorkItem(delegate { RunUpdateWorker(info); });
                }
            }
            catch { }
        }

        private void EvalJs(string script)
        {
            if (IsDisposed || webView == null || webView.IsDisposed) return;
            try
            {
                BeginInvoke((MethodInvoker)delegate
                {
                    if (!IsDisposed && webView != null && webView.CoreWebView2 != null)
                    {
                        webView.CoreWebView2.ExecuteScriptAsync(script);
                    }
                });
            }
            catch { }
        }

        private static int CompareSemver(string a, string b)
        {
            string[] pa = (a ?? "0").TrimStart('v', 'V').Split('.');
            string[] pb = (b ?? "0").TrimStart('v', 'V').Split('.');
            int len = Math.Max(pa.Length, pb.Length);
            for (int i = 0; i < len; i++)
            {
                int va = 0;
                int vb = 0;
                if (i < pa.Length) int.TryParse(pa[i], out va);
                if (i < pb.Length) int.TryParse(pb[i], out vb);
                if (va != vb) return va.CompareTo(vb);
            }
            return 0;
        }

        private void CheckUpdateWorker(string feedUrl, bool silent)
        {
            string verFile = Path.Combine(appHtmlDir, "version.json");
            int currentCode = ReadVersionCode(verFile);
            string currentName = ReadVersionName(verFile);

            Dictionary<string, object> found = null;
            string lastError = null;

            if (!string.IsNullOrWhiteSpace(feedUrl))
            {
                try
                {
                    string fetchFeed = feedUrl;
                    if (fetchFeed.IndexOf("raw.githubusercontent.com", StringComparison.OrdinalIgnoreCase) >= 0 && fetchFeed.IndexOf("t=", StringComparison.OrdinalIgnoreCase) < 0)
                    {
                        fetchFeed += (fetchFeed.Contains("?") ? "&" : "?") + "t=" + DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
                    }
                    using (WebClient wc = new WebClient())
                    {
                        wc.Encoding = Encoding.UTF8;
                        wc.Headers.Add("User-Agent", "Pixlore-Desktop");
                        wc.Headers.Add("Cache-Control", "no-cache");
                        string body = wc.DownloadString(fetchFeed);
                        Dictionary<string, object> data = json.Deserialize<Dictionary<string, object>>(body);
                        found = ParseUpdatePayload(data);
                    }
                }
                catch (Exception ex)
                {
                    lastError = ex.Message;
                }
            }

            try
            {
                if (File.Exists(LocalWorkspaceUpdateJson))
                {
                    string localBody = File.ReadAllText(LocalWorkspaceUpdateJson, Encoding.UTF8);
                    Dictionary<string, object> localData = json.Deserialize<Dictionary<string, object>>(localBody);
                    Dictionary<string, object> localInfo = ParseUpdatePayload(localData);
                    if (localInfo != null)
                    {
                        if (File.Exists(LocalWorkspaceHtml))
                        {
                            localInfo["localHtmlPath"] = LocalWorkspaceHtml;
                        }
                        if (found == null || IsNewer(localInfo, Convert.ToInt32(found["versionCode"]), Convert.ToString(found["versionName"])))
                        {
                            found = localInfo;
                        }
                    }
                }
            }
            catch { }

            if (found != null && IsNewer(found, currentCode, currentName))
            {
                string payload = json.Serialize(found);
                EvalJs("window.__onDesktopUpdateResult && window.__onDesktopUpdateResult('available', " + payload + ", " + (silent ? "true" : "false") + ");");
            }
            else if (!silent)
            {
                if (found == null && !string.IsNullOrEmpty(lastError))
                {
                    EvalJs("window.__onDesktopUpdateResult && window.__onDesktopUpdateResult('error', " + json.Serialize(lastError) + ", false);");
                }
                else
                {
                    EvalJs("window.__onDesktopUpdateResult && window.__onDesktopUpdateResult('latest', " + json.Serialize(currentName) + ", false);");
                }
            }
        }

        private bool IsNewer(Dictionary<string, object> info, int currentCode, string currentName)
        {
            int remoteCode = info.ContainsKey("versionCode") ? Convert.ToInt32(info["versionCode"]) : 0;
            string remoteName = info.ContainsKey("versionName") ? Convert.ToString(info["versionName"]) : "0.0.0";
            return remoteCode > currentCode || CompareSemver(remoteName, currentName) > 0;
        }

        private Dictionary<string, object> ParseUpdatePayload(Dictionary<string, object> data)
        {
            if (data == null) return null;
            Dictionary<string, object> info = new Dictionary<string, object>();

            if (data.ContainsKey("tag_name"))
            {
                info["versionName"] = Convert.ToString(data["tag_name"]).TrimStart('v', 'V');
                info["versionCode"] = 0;
                info["notes"] = data.ContainsKey("body") ? Convert.ToString(data["body"]) : "New release available.";
                string webUrl = "";
                object[] assets = data.ContainsKey("assets") ? data["assets"] as object[] : null;
                if (assets != null)
                {
                    foreach (object item in assets)
                    {
                        Dictionary<string, object> a = item as Dictionary<string, object>;
                        if (a == null) continue;
                        string name = a.ContainsKey("name") ? Convert.ToString(a["name"]) : "";
                        string dl = a.ContainsKey("browser_download_url") ? Convert.ToString(a["browser_download_url"]) : "";
                        if (name.EndsWith(".html", StringComparison.OrdinalIgnoreCase))
                        {
                            webUrl = dl;
                            break;
                        }
                    }
                }
                info["webUrl"] = webUrl;
                return info;
            }

            info["versionName"] = data.ContainsKey("versionName") ? Convert.ToString(data["versionName"]).TrimStart('v', 'V') : "1.0.0";
            info["versionCode"] = data.ContainsKey("versionCode") ? Convert.ToInt32(data["versionCode"]) : 0;
            info["notes"] = data.ContainsKey("notes") ? Convert.ToString(data["notes"]) : "Bug fixes and improvements.";
            info["webUrl"] = data.ContainsKey("webUrl") ? Convert.ToString(data["webUrl"]) : "";
            return info;
        }

        private void RunUpdateWorker(Dictionary<string, object> info)
        {
            if (info == null)
            {
                EvalJs("window.__onUpdateStatus && window.__onUpdateStatus('error', 'Missing update metadata.');");
                return;
            }

            try
            {
                EvalJs("window.__onUpdateProgress && window.__onUpdateProgress(15, 0, 0);");
                Thread.Sleep(180);

                string newHtmlContent = null;
                string webUrl = info.ContainsKey("webUrl") ? Convert.ToString(info["webUrl"]) : "";
                string localPath = info.ContainsKey("localHtmlPath") ? Convert.ToString(info["localHtmlPath"]) : "";

                if (!string.IsNullOrEmpty(localPath) && File.Exists(localPath))
                {
                    EvalJs("window.__onUpdateProgress && window.__onUpdateProgress(55, 0, 0);");
                    Thread.Sleep(220);
                    newHtmlContent = File.ReadAllText(localPath, Encoding.UTF8);
                }
                else if (!string.IsNullOrEmpty(webUrl) && webUrl.StartsWith("http", StringComparison.OrdinalIgnoreCase))
                {
                    string fetchWeb = webUrl;
                    if (fetchWeb.IndexOf("raw.githubusercontent.com", StringComparison.OrdinalIgnoreCase) >= 0 && fetchWeb.IndexOf("t=", StringComparison.OrdinalIgnoreCase) < 0)
                    {
                        fetchWeb += (fetchWeb.Contains("?") ? "&" : "?") + "t=" + DateTimeOffset.UtcNow.ToUnixTimeMilliseconds();
                    }
                    HttpWebRequest req = (HttpWebRequest)WebRequest.Create(fetchWeb);
                    req.UserAgent = "Pixlore-Desktop";
                    req.Headers.Add("Cache-Control", "no-cache");
                    req.Timeout = 30000;
                    using (HttpWebResponse resp = (HttpWebResponse)req.GetResponse())
                    using (Stream stream = resp.GetResponseStream())
                    using (MemoryStream ms = new MemoryStream())
                    {
                        long total = resp.ContentLength;
                        byte[] buf = new byte[8192];
                        long readTotal = 0;
                        int n;
                        while ((n = stream.Read(buf, 0, buf.Length)) > 0)
                        {
                            ms.Write(buf, 0, n);
                            readTotal += n;
                            int pct = total > 0 ? (int)Math.Min(90, 20 + (readTotal * 70 / total)) : 65;
                            EvalJs("window.__onUpdateProgress && window.__onUpdateProgress(" + pct + ", " + readTotal + ", " + total + ");");
                        }
                        newHtmlContent = Encoding.UTF8.GetString(ms.ToArray());
                    }
                }
                else
                {
                    throw new Exception("No update source URL or local update file found.");
                }

                if (string.IsNullOrWhiteSpace(newHtmlContent) || newHtmlContent.IndexOf("<html", StringComparison.OrdinalIgnoreCase) < 0)
                {
                    throw new Exception("Downloaded update file is invalid.");
                }

                EvalJs("window.__onUpdateProgress && window.__onUpdateProgress(92, 0, 0);");
                Thread.Sleep(180);

                string targetHtml = Path.Combine(appHtmlDir, "index.html");
                string tempHtml = Path.Combine(appHtmlDir, "index.html.new");
                File.WriteAllText(tempHtml, newHtmlContent, new UTF8Encoding(false));
                if (File.Exists(targetHtml)) File.Delete(targetHtml);
                File.Move(tempHtml, targetHtml);

                Dictionary<string, object> verObj = new Dictionary<string, object>();
                verObj["versionName"] = info.ContainsKey("versionName") ? Convert.ToString(info["versionName"]) : "1.0.2";
                verObj["versionCode"] = info.ContainsKey("versionCode") ? Convert.ToInt32(info["versionCode"]) : 3;
                File.WriteAllText(Path.Combine(appHtmlDir, "version.json"), json.Serialize(verObj), new UTF8Encoding(false));

                EvalJs("window.__onUpdateProgress && window.__onUpdateProgress(100, 1, 1);");
                EvalJs("window.__onUpdateStatus && window.__onUpdateStatus('ready', 'Update setup complete! Reloading Pixlore...');");
                Thread.Sleep(900);

                BeginInvoke((MethodInvoker)delegate
                {
                    if (!IsDisposed && webView != null && webView.CoreWebView2 != null)
                    {
                        webView.CoreWebView2.Reload();
                    }
                });
            }
            catch (Exception ex)
            {
                EvalJs("window.__onUpdateStatus && window.__onUpdateStatus('error', " + json.Serialize(ex.Message) + ");");
            }
        }
    }
}
