// Portable, local QA launcher. No entry point into the retail Windows game.
using System;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Windows.Forms;

internal static class Study
{
#if RELATIONS
    private static readonly string Scenario = "relations";
    private const string SeedFile = "relations-1465.json";
    private const string SeedHash = Build.RelationsHash;
#elif WINTER
    private static readonly string Scenario = "winter";
    private const string SeedFile = "winter-1470.json";
    private const string SeedHash = "CCAC1DEEEC2D4F124893AC42211DCFEEB3FCEFCC33EE9BD7428753D1CCAC5DA7";
#else
    private static readonly string Scenario = "start";
    private const string SeedFile = "";
    private const string SeedHash = "";
#endif

    private static void CheckFile(string path, string expected)
    {
        using (var stream = File.OpenRead(path))
        using (var sha = SHA256.Create())
        {
            if (BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "") != expected)
                throw new InvalidDataException("Файл отличается от проверенной версии. " + Path.GetFileName(path));
        }
    }

    private static int Run(bool check)
    {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        string exe = Path.Combine(root, "game", Build.Game);
        CheckFile(exe, Build.Hash);
        string scenario = Scenario;
        string folder = (check ? "check-" : "play-") + scenario + "-" +
            DateTime.UtcNow.ToString("yyyyMMdd-HHmmss-fff", CultureInfo.InvariantCulture) +
            "-" + Guid.NewGuid().ToString("N").Substring(0, 8);
        string profile = Path.Combine(root, folder);
        if (Directory.Exists(profile)) throw new IOException("Повторите запуск в новой папке.");
        Directory.CreateDirectory(profile);
        string settings = Path.Combine(profile, "GreatSteppe");
        string saves = Path.Combine(settings, "campaigns");
        string quick = Path.Combine(saves, "quick.json");
        if (scenario != "start")
        {
            Directory.CreateDirectory(saves);
            File.Copy(Path.Combine(root, SeedFile), quick, false);
            CheckFile(quick, SeedHash);
        }

        var start = new ProcessStartInfo(exe);
        start.WorkingDirectory = Path.GetDirectoryName(exe);
        start.UseShellExecute = false;
        start.EnvironmentVariables["APPDATA"] = profile;
        start.EnvironmentVariables["LOCALAPPDATA"] = profile;
        if (check)
        {
            start.WindowStyle = ProcessWindowStyle.Hidden;
            start.Arguments = "--windowed --resolution 1280x720 --quit-after 180";
        }
        int code;
        var elapsed = Stopwatch.StartNew();
        using (var game = Process.Start(start))
        {
            if (!check) game.WaitForExit();
            else if (!game.WaitForExit(90000))
            {
                game.Kill();
                throw new TimeoutException("Игра не завершила проверку запуска.");
            }
            code = game.ExitCode;
        }
        elapsed.Stop();

        string log = Path.Combine(settings, "logs", "godot.log");
        bool loaded = false;
        bool clean = true;
        foreach (string line in File.ReadLines(log, Encoding.UTF8))
        {
            if (line.StartsWith("Shu valley loaded V" + Build.Version + " ")) loaded = true;
            if (line.StartsWith("SCRIPT ERROR:") || line.StartsWith("ERROR:") ||
                line.StartsWith("WARNING:") || line.StartsWith("FATAL ERROR:")) clean = false;
        }
        // Only fixed build identifiers, flags and timings. No account names, paths or input.
        string result = string.Format(CultureInfo.InvariantCulture,
            "{{\"version\":\"{0}\",\"sha256\":\"{1}\",\"scenario\":\"{2}\",\"interactive\":{3}," +
            "\"exitCode\":{4},\"loaded\":{5},\"cleanLog\":{6},\"ms\":{7}}}\n",
            Build.Version, Build.Hash, scenario, check ? "false" : "true", code,
            loaded ? "true" : "false", clean ? "true" : "false", elapsed.ElapsedMilliseconds);
        File.WriteAllText(Path.Combine(profile, "launch.json"), result, new UTF8Encoding(false));
        if (code != 0 || !loaded || !clean) throw new IOException("Проверьте журнал игры. " + log);
        if (check)
        {
            if (scenario != "start") CheckFile(quick, SeedHash);
            else if (File.Exists(quick)) throw new IOException("В новом профиле обнаружено сохранение.");
        }
        return 0;
    }

    [STAThread]
    private static int Main(string[] args)
    {
        bool check = args.Length == 1 && args[0] == "--check";
        if (args.Length > 0 && !check) return 2;
        try { return Run(check); }
        catch (Exception ex)
        {
            if (check) Console.Error.WriteLine(ex.Message);
            else MessageBox.Show(ex.Message, "Великая степь • Пробная партия", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return 1;
        }
    }
}
