using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Text.RegularExpressions;
using System.Windows.Forms;

internal static class PatchInstaller
{
    private const string Prefix = "AimForge/";
    private const string Pack = "pack1";
    private const string VersionFile = "VERSION.txt";

    [STAThread]
    private static int Main(string[] args)
    {
        bool console = args.Length == 2 && args[0] == "--apply";
        try
        {
            string exe;
            if (console)
            {
                exe = args[1];
            }
            else
            {
                Application.EnableVisualStyles();
                using (var picker = new OpenFileDialog())
                {
                    picker.Title = "Chọn AimForge.exe trong thư mục Gói 1";
                    picker.Filter = "AimForge.exe|AimForge.exe";
                    picker.FileName = "AimForge.exe";
                    picker.CheckFileExists = true;
                    if (picker.ShowDialog() != DialogResult.OK) return 0;
                    exe = picker.FileName;
                }
            }

            Install(Path.GetFullPath(exe));
            if (console) Console.WriteLine("INSTALL_OK");
            else MessageBox.Show("Đã cập nhật. Mở lại AimForge.exe để chơi.",
                "AimForge Patch", MessageBoxButtons.OK, MessageBoxIcon.Information);
            return 0;
        }
        catch (Exception ex)
        {
            if (console) Console.Error.WriteLine(ex.Message);
            else MessageBox.Show(ex.Message, "AimForge Patch", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static void Install(string exe)
    {
        string root = Path.GetDirectoryName(exe);
        if (!String.Equals(Path.GetFileName(exe), "AimForge.exe", StringComparison.OrdinalIgnoreCase)
            || !File.Exists(exe) || !File.Exists(Path.Combine(root, "project.godot"))
            || !File.Exists(Path.Combine(root, "engine", "Godot.exe"))
            || !File.Exists(Path.Combine(root, VersionFile)))
            throw new IOException("Hãy chọn AimForge.exe trong thư mục game Gói 1 đã giải nén.");

        using (var installLock = new FileStream(Path.Combine(root, ".aimforge-patch.lock"),
            FileMode.CreateNew, FileAccess.Write, FileShare.None, 1, FileOptions.DeleteOnClose))
        {
            InstallPayload(root);
        }
    }

    private static void InstallPayload(string root)
    {
        string installed = File.ReadAllText(Path.Combine(root, VersionFile)).Trim();
        var revisions = new Regex("^" + Pack + @"(?:-patch([1-9][0-9]*))?$");
        Match current = revisions.Match(installed);
        if (!current.Success) throw new IOException("Thư mục đã chọn không thuộc Gói 1.");

        using (Stream payload = Assembly.GetExecutingAssembly().GetManifestResourceStream("PatchPayload"))
        using (var zip = new ZipArchive(payload, ZipArchiveMode.Read))
        {
            var versionEntry = zip.GetEntry(Prefix + VersionFile);
            string version;
            using (var reader = new StreamReader(versionEntry.Open())) version = reader.ReadToEnd().Trim();
            Match target = revisions.Match(version);
            if (!target.Success || !target.Groups[1].Success)
                throw new IOException("Gói cập nhật không hợp lệ.");
            if (current.Groups[1].Success && Int32.Parse(current.Groups[1].Value) > Int32.Parse(target.Groups[1].Value))
                throw new IOException("Game đã có patch mới hơn.");

            foreach (var process in System.Diagnostics.Process.GetProcessesByName("Godot"))
            {
                using (process)
                {
                    string path = null;
                    try { path = process.MainModule.FileName; }
                    catch (System.ComponentModel.Win32Exception) { }
                    catch (InvalidOperationException) { }
                    if (String.Equals(path, Path.Combine(root, "engine", "Godot.exe"), StringComparison.OrdinalIgnoreCase))
                        throw new IOException("Thoát AimForge rồi chạy lại trình cài.");
                }
            }

            var paths = new Dictionary<string, ZipArchiveEntry>(StringComparer.OrdinalIgnoreCase);
            foreach (var entry in zip.Entries)
            {
                if (!entry.FullName.StartsWith(Prefix, StringComparison.Ordinal))
                    throw new IOException("Đường dẫn trong gói cập nhật không hợp lệ.");
                string name = entry.FullName.Substring(Prefix.Length);
                if (!Allowed(name))
                    throw new IOException("Tệp không thuộc phạm vi cập nhật: " + name);
                ValidatePath(root, name);
                paths.Add(name, entry);
            }
            Apply(root, paths);
        }
    }

    private static bool Allowed(string name)
    {
        return Regex.IsMatch(name,
            @"\A(?:[a-zA-Z0-9_-]+\.(?:gd|tscn|godot)|missions\.json|VERSION\.txt|[A-Z_-]+\.md|dem_to_map\.py|engine/Godot\.exe|AimForge\.exe|GODOT-LICENSES\.txt|art/(?:[a-zA-Z0-9_-]+\.(?:afm|bin)|routes\.json)|examples/[a-zA-Z0-9_-]+\.(?:afnav|json)|sound/(?:(?:interface|combat_voice)/)?[a-zA-Z0-9_-]+\.(?:wav|ogg))\z");
    }

    private static void ValidatePath(string root, string name)
    {
        string path = root;
        foreach (string part in name.Split('/'))
        {
            path = Path.Combine(path, part);
            if ((File.Exists(path) || Directory.Exists(path)) &&
                (File.GetAttributes(path) & FileAttributes.ReparsePoint) != 0)
                throw new IOException("Không thể cập nhật qua liên kết: " + path);
        }
    }

    private sealed class Change
    {
        public string Target;
        public string Backup;
        public bool HasBackup;
        public bool Installed;
    }

    private static void Apply(string root, Dictionary<string, ZipArchiveEntry> paths)
    {
        string work = Path.Combine(root, ".aimforge-patch-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(work);
        var changes = new List<Change>();
        bool retainRecovery = false;
        try
        {
            foreach (var entry in paths)
            {
                string staged = Path.Combine(work, "new", entry.Key);
                Directory.CreateDirectory(Path.GetDirectoryName(staged));
                entry.Value.ExtractToFile(staged);
            }
            var order = new List<string>(paths.Keys);
            order.Remove(VersionFile);
            order.Add(VersionFile);

            foreach (string relative in order)
            {
                var change = new Change {
                    Target = Path.Combine(root, relative),
                    Backup = Path.Combine(work, "old", relative)
                };
                changes.Add(change);
                Directory.CreateDirectory(Path.GetDirectoryName(change.Target));
                if (File.Exists(change.Target))
                {
                    Directory.CreateDirectory(Path.GetDirectoryName(change.Backup));
                    File.Move(change.Target, change.Backup);
                    change.HasBackup = true;
                }
                File.Move(Path.Combine(work, "new", relative), change.Target);
                change.Installed = true;
            }
        }
        catch
        {
            for (int i = changes.Count - 1; i >= 0; --i)
            {
                var change = changes[i];
                try
                {
                    if (change.Installed) File.Delete(change.Target);
                    if (change.HasBackup) File.Move(change.Backup, change.Target);
                }
                catch (IOException) { retainRecovery = true; }
                catch (UnauthorizedAccessException) { retainRecovery = true; }
            }
            if (retainRecovery)
                throw new IOException("Không thể hoàn tác toàn bộ. Bản sao lưu nằm ở " + work);
            throw;
        }
        finally
        {
            if (!retainRecovery)
            {
                try { Directory.Delete(work, true); }
                catch (IOException) { }
                catch (UnauthorizedAccessException) { }
            }
        }
    }
}
