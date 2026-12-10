using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyTitle("Five Minutes More")]

internal static class LocalErrorWindow
{
#if PROLOGUE
    const string Edition = "独立序章";
    const string Profile = "prologue";
#else
    const string Edition = "主游戏";
    const string Profile = "full";
#endif

    sealed class RecentLog
    {
        static readonly Regex Severity = new Regex(@"^(?:SCRIPT ERROR|SHADER ERROR|ERROR|FATAL(?: ERROR)?)\s*:\s*", RegexOptions.IgnoreCase);
        const string MessageEnd = @"(?=\s|:|[.!]$|$)";
        readonly List<string> recent = new List<string>();
        readonly List<string> errors = new List<string>();
        readonly string marker;
        string cause = "";
        string evidence = "";
        bool reachedRuntime;
        bool startupFailure;

        public RecentLog(string id) { marker = "[5MinMore session] " + id; }

        public void Add(string raw, bool explicitlyError = false)
        {
            string line = Clean(raw);
            if (line.Length == 0) return;
            lock (recent)
            {
                if (line == marker) { reachedRuntime = true; return; }
                Remember(recent, line, 7);
                var level = Severity.Match(line);
                string message = level.Success ? line.Substring(level.Length) : line;
                if (cause.Length == 0)
                {
                    if (Regex.IsMatch(message, @"^(?:Vulkan:\s*)?(?:vk[A-Za-z0-9_]+\b.*?\s)?VK_ERROR_DEVICE_LOST" + MessageEnd, RegexOptions.IgnoreCase))
                        cause = "引擎报告 Vulkan 设备连接已丢失。";
                    else if (Regex.IsMatch(message, @"^(?:Vulkan:\s*)?(?:(?:failed|unable) to initialize Vulkan|could not initialize Vulkan|VK_ERROR_(?:INCOMPATIBLE_DRIVER|INITIALIZATION_FAILED)|vkCreateInstance (?:failed|returned an error))" + MessageEnd, RegexOptions.IgnoreCase))
                    {
                        cause = "引擎未能完成 Vulkan 图形初始化。";
                        startupFailure = true;
                    }
                    else if (Regex.IsMatch(message, @"^(?:couldn['’]t load project data|failed to (?:open|load) (?:the )?project data|invalid (?:PCK|pack) header)" + MessageEnd, RegexOptions.IgnoreCase))
                    {
                        cause = "引擎未能读取本次启动所需的游戏资源包。";
                        startupFailure = true;
                    }
                    if (cause.Length > 0) evidence = line;
                }
                // Paths, filenames and informational messages can legitimately contain "error".
                if (explicitlyError || level.Success || evidence == line || Regex.IsMatch(message, @"^CrashHandlerException\s*:", RegexOptions.IgnoreCase))
                    Remember(errors, line, 3);
            }
        }

        static void Remember(List<string> list, string value, int count)
        {
            if (list.Count > 0 && list[list.Count - 1] == value) return;
            list.Add(value);
            if (list.Count > count) list.RemoveAt(0);
        }

        public string Excerpt()
        {
            lock (recent)
            {
                var lines = new List<string>();
                if (evidence.Length > 0) lines.Add(evidence);
                foreach (string error in errors)
                    if (!recent.Contains(error) && error != evidence) lines.Add(error);
                foreach (string line in recent)
                    if (line != evidence) lines.Add(line);
                return lines.Count == 0 ? "本次进程没有留下可读取的日志。" : String.Join(Environment.NewLine, lines);
            }
        }

        public string LastError()
        {
            lock (recent)
            {
                return errors.Count == 0 ? "" : errors[errors.Count - 1];
            }
        }

        public string ObservedCause()
        {
            lock (recent) { return cause; }
        }

        public bool FailedBeforeRuntime()
        {
            lock (recent) { return startupFailure && !reachedRuntime; }
        }
    }

    static string Clean(string raw)
    {
        if (String.IsNullOrEmpty(raw)) return "";
        string text = raw.Length > 1600 ? raw.Substring(0, 1600) : raw;
        text = Regex.Replace(text, @"\x1b\[[0-?]*[ -/]*[@-~]|[\x00-\x08\x0b-\x1f]", "");
        text = Regex.Replace(text, @"(?i)\b[A-Z]:[\\/]Users[\\/][^\\/:""<>|\x00-\x1f]+", "%USERPROFILE%");
        text = text.Trim();
        return text.Length > 230 ? text.Substring(0, 228) + "…" : text;
    }

    // ProcessStartInfo on the built-in Windows Framework takes one Win32 command line.
    static string Quote(string arg)
    {
        var value = new StringBuilder("\"");
        int slashes = 0;
        foreach (char c in arg)
        {
            if (c == '\\') { ++slashes; continue; }
            value.Append('\\', c == '"' ? 2 * slashes + 1 : slashes);
            value.Append(c);
            slashes = 0;
        }
        return value.Append('\\', 2 * slashes).Append('"').ToString();
    }

    static bool Interactive(string[] args)
    {
        for (int i = 0; i < args.Length; ++i)
        {
            string arg = args[i];
            if (arg == "--" || arg == "++") break;
            if (arg == "--headless" || arg == "--version" || arg == "--help" || arg == "-h") return false;
            if (arg == "--display-driver=headless" || (arg == "--display-driver" && i + 1 < args.Length && args[i + 1] == "headless")) return false;
        }
        return Environment.UserInteractive;
    }

    static string SessionDirectory()
    {
        foreach (string parent in new[] { Environment.GetEnvironmentVariable("LOCALAPPDATA"), Path.GetTempPath() })
        {
            if (String.IsNullOrEmpty(parent) || !Path.IsPathRooted(parent)) continue;
            try { return Directory.CreateDirectory(Path.Combine(parent, "FiveMinuteMore", "Diagnostics", Profile, "sessions")).FullName; }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            catch (ArgumentException) { }
        }
        return "";
    }

    // A reader per pipe prevents a full stderr or stdout pipe from blocking the game.
    // Only the bounded excerpt is retained; redirected command-line runs still receive output.
    static readonly Encoding StrictUtf8 = new UTF8Encoding(false, true);

    static string DecodeLine(byte[] line, int count, bool truncated)
    {
        try
        {
            var text = new char[count];
            int used = StrictUtf8.GetDecoder().GetChars(line, 0, count, text, 0, !truncated);
            return new string(text, 0, used);
        }
        catch (DecoderFallbackException)
        {
            // Windows Godot and driver messages can use the system ANSI code page.
            return Encoding.Default.GetString(line, 0, count);
        }
    }

    static Thread ReadOutput(Stream input, Stream output, RecentLog log)
    {
        var thread = new Thread(delegate()
        {
            try
            {
                byte[] buffer = new byte[4096];
                byte[] line = new byte[2048];
                int count = 0;
                bool truncated = false;
                int length;
                while ((length = input.Read(buffer, 0, buffer.Length)) > 0)
                {
                    if (output != null)
                    {
                        try { output.Write(buffer, 0, length); }
                        catch (IOException) { output = null; }
                    }
                    for (int i = 0; i < length; ++i)
                    {
                        byte c = buffer[i];
                        if (c == '\r' || c == '\n')
                        {
                            if (count > 0) log.Add(DecodeLine(line, count, truncated));
                            count = 0;
                            truncated = false;
                        }
                        else if (count < line.Length) line[count++] = c;
                        else truncated = true;
                    }
                }
                if (count > 0) log.Add(DecodeLine(line, count, truncated));
            }
            catch (IOException) { }
            catch (ObjectDisposedException) { }
        });
        thread.IsBackground = true;
        thread.Start();
        return thread;
    }

    static void ReadJournal(string path, RecentLog log, ref string stage, ref string version)
    {
        if (String.IsNullOrEmpty(path) || !File.Exists(path)) return;
        try
        {
            using (var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var reader = new StreamReader(file, Encoding.UTF8))
            {
                var parser = new JavaScriptSerializer();
                // The game writes short, capped JSON lines. Never load an entire dump.
                if (file.Length > 65536)
                {
                    file.Seek(-65536, SeekOrigin.End);
                    reader.ReadLine();
                }
                string line;
                while ((line = reader.ReadLine()) != null)
                {
                    if (line.Length > 4096) continue;
                    Dictionary<string, object> fields;
                    try { fields = parser.Deserialize<Dictionary<string, object>>(line); }
                    catch (ArgumentException) { continue; }
                    catch (InvalidOperationException) { continue; }
                    if (fields == null || !fields.ContainsKey("kind")) continue;
                    string kind = fields["kind"] as string;
                    object value;
                    if (kind == "start")
                    {
                        if (fields.TryGetValue("version", out value) && value is string) version = Clean((string)value);
                        if (fields.TryGetValue("stage", out value) && value is string) stage = Clean((string)value);
                    }
                    else if (fields.TryGetValue("text", out value) && value is string)
                    {
                        if (kind == "stage") stage = Clean((string)value);
                        if (kind == "error") log.Add((string)value, true);
                    }
                }
            }
        }
        catch (IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    static void Acknowledge(string journal)
    {
        if (String.IsNullOrEmpty(journal)) return;
        foreach (string suffix in new[] { "", ".live", ".tmp" })
        {
            try { File.Delete(journal + suffix); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }

    static string SaveReport(string directory, string id, string report)
    {
        if (String.IsNullOrEmpty(directory)) return "";
        try
        {
            string reports = Directory.CreateDirectory(Path.Combine(directory, "..", "reports")).FullName;
            string target = Path.Combine(reports, "error-" + id + ".txt");
            File.WriteAllText(target, report, new UTF8Encoding(true));
            var files = new DirectoryInfo(reports).GetFiles("error-*.txt");
            Array.Sort(files, delegate(FileInfo a, FileInfo b) { return b.LastWriteTimeUtc.CompareTo(a.LastWriteTimeUtc); });
            for (int i = 8; i < files.Length; ++i)
                if (Regex.IsMatch(files[i].Name, @"^error-[0-9a-f]{32}\.txt$")) files[i].Delete();
            return target;
        }
        catch (IOException) { return ""; }
        catch (UnauthorizedAccessException) { return ""; }
    }

    [STAThread]
    static int Main(string[] args)
    {
        string self = Assembly.GetExecutingAssembly().Location;
        string engine = Path.ChangeExtension(self, "engine.exe");
        string id = Guid.NewGuid().ToString("N");
        string directory = SessionDirectory();
        string journal = directory.Length == 0 ? "" : Path.Combine(directory, "run-" + id + ".jsonl");
        string version = "未知";
        var buildVersion = (AssemblyInformationalVersionAttribute)Attribute.GetCustomAttribute(
            Assembly.GetExecutingAssembly(), typeof(AssemblyInformationalVersionAttribute));
        if (buildVersion != null) version = buildVersion.InformationalVersion;
        string stage = "Windows 启动";
        string title = "游戏无法启动";
        string reason = "";
        int code = 2;
        var log = new RecentLog(id);
        if (!File.Exists(engine))
        {
            reason = "找不到游戏程序。请将完整游戏包解压到同一个文件夹。";
            log.Add("缺少文件  " + Path.GetFileName(engine));
        }
#if EXTERNAL_PACK
        else if (!File.Exists(Path.ChangeExtension(engine, "pck")))
        {
            reason = "找不到游戏资源包。请将完整游戏包解压到同一个文件夹。";
            log.Add("缺少文件  " + Path.GetFileName(Path.ChangeExtension(engine, "pck")));
        }
#endif
        else
        {
            var start = new ProcessStartInfo(engine, String.Join(" ", Array.ConvertAll(args, Quote)));
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.WorkingDirectory = Environment.CurrentDirectory;
            start.RedirectStandardOutput = true;
            start.RedirectStandardError = true;
            start.EnvironmentVariables["FMM_DIAGNOSTIC_LAUNCHER"] = "1";
            start.EnvironmentVariables["FMM_DIAGNOSTIC_RUN_ID"] = id;
            start.EnvironmentVariables["FMM_DIAGNOSTIC_SESSION_DIR"] = directory;
            try
            {
                using (var game = Process.Start(start))
                {
                    var stdout = ReadOutput(game.StandardOutput.BaseStream, Console.OpenStandardOutput(), log);
                    var stderr = ReadOutput(game.StandardError.BaseStream, Console.OpenStandardError(), log);
                    game.WaitForExit();
                    code = game.ExitCode;
                    stdout.Join(700);
                    stderr.Join(700);
                }
                bool sessionStarted = journal.Length > 0 && File.Exists(journal);
                bool startupFailure = log.FailedBeforeRuntime();
                if (code == 0 && !sessionStarted && !startupFailure) return 0;
                title = sessionStarted ? "游戏意外结束" : (startupFailure ? "游戏无法启动" : "游戏启动或运行中断");
                reason = code == 0 ? "游戏进程已结束，但没有留下正常退出记录。" : "游戏进程异常结束。强制关闭也可能产生此结果。";
                stage = sessionStarted ? "游戏运行中" : (startupFailure ? "引擎启动，尚未进入游戏" : "游戏引擎，未记录具体阶段");
                ReadJournal(journal, log, ref stage, ref version);
                string lastError = log.LastError();
                string observedCause = log.ObservedCause();
                switch (unchecked((uint)code))
                {
                    case 0xC0000005: reason = "Windows 报告了内存访问异常。"; break;
                    case 0xC000001D: reason = "Windows 报告了无效的处理器指令。"; break;
                    case 0xC0000135: reason = "Windows 加载程序所需的动态链接库失败。"; break;
                    case 0xC000007B: reason = "Windows 无法加载程序或其依赖的二进制文件。"; break;
                    default:
                        if (lastError.Length > 0)
                            reason = "最后记录的错误：" + (lastError.Length > 110 ? lastError.Substring(0, 108) + "…" : lastError);
                        break;
                }
                if (observedCause.Length > 0) reason = observedCause;
            }
            catch (System.ComponentModel.Win32Exception ex)
            {
                code = ex.NativeErrorCode;
                reason = "Windows 无法启动游戏程序。";
                log.Add("Windows  " + ex.Message);
            }
        }
        string meta = String.Format("{0}  ·  版本 {1}  ·  {2:yyyy-MM-dd HH:mm:ss}", Edition, version, DateTime.Now);
        string status = String.Format("阶段  {0}\r\n代码  {1}  (0x{1:X8})", stage, code);
        string details = log.Excerpt();
        string report = title + "\r\n" + reason + "\r\n" + meta + "\r\n" + status + "\r\n\r\n最近日志\r\n" + details;
        string saved = SaveReport(directory, id, report);
        if (!Interactive(args))
        {
            Console.Error.WriteLine(report);
            Acknowledge(journal);
            return code;
        }
        ShowWindow(title, reason, meta, status, details, saved, journal);
        return code;
    }

    static void ShowWindow(string title, string reason, string meta, string status, string details, string saved, string journal)
    {
        Application.EnableVisualStyles();
        using (var form = new Form())
        using (var font = new Font("Microsoft YaHei UI", 10f))
        using (var headingFont = new Font(font.FontFamily, 16f, FontStyle.Bold))
        {
            form.Text = "再多五分钟 · " + title;
            form.Font = font;
            form.StartPosition = FormStartPosition.CenterScreen;
            form.ClientSize = new Size(Math.Min(760, Screen.PrimaryScreen.WorkingArea.Width - 40),
                                       Math.Min(480, Screen.PrimaryScreen.WorkingArea.Height - 80));
            var panel = new TableLayoutPanel { Dock = DockStyle.Fill, ColumnCount = 1, RowCount = 7, Padding = new Padding(18) };
            for (int i = 0; i < 7; ++i)
                panel.RowStyles.Add(i == 5 ? new RowStyle(SizeType.Percent, 100) : new RowStyle(SizeType.AutoSize));
            panel.ColumnStyles.Add(new ColumnStyle(SizeType.Percent, 100));
            form.Controls.Add(panel);
            panel.Controls.Add(new Label { Text = title, AutoSize = true, Font = headingFont }, 0, 0);
            panel.Controls.Add(new Label { Text = reason, AutoSize = true, MaximumSize = new Size(form.ClientSize.Width - 46, 0) }, 0, 1);
            panel.Controls.Add(new Label { Text = meta, AutoSize = true, ForeColor = Color.DimGray, Margin = new Padding(3, 9, 3, 4) }, 0, 2);
            panel.Controls.Add(new Label { Text = status, AutoSize = true }, 0, 3);
            panel.Controls.Add(new Label { Text = "最近日志  ·  可截取整个窗口给开发者", AutoSize = true, Margin = new Padding(3, 12, 3, 4) }, 0, 4);
            panel.Controls.Add(new TextBox { Text = details, Multiline = true, ReadOnly = true, Dock = DockStyle.Fill,
                ScrollBars = ScrollBars.Vertical, BackColor = Color.White, TabStop = true }, 0, 5);
            var buttons = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.RightToLeft, AutoSize = true };
            var close = new Button { Text = "关闭", AutoSize = true, DialogResult = DialogResult.OK };
            buttons.Controls.Add(close);
            if (saved.Length > 0)
            {
                var open = new Button { Text = "打开日志", AutoSize = true };
                open.Click += delegate
                {
                    try { Process.Start(new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "notepad.exe"), Quote(saved))); }
                    catch (System.ComponentModel.Win32Exception) { }
                };
                buttons.Controls.Add(open);
            }
            panel.Controls.Add(buttons, 0, 6);
            form.AcceptButton = form.CancelButton = close;
            form.Shown += delegate { Acknowledge(journal); close.Focus(); };
            form.ShowDialog();
        }
    }
}
