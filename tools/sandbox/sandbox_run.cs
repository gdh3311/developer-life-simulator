// sandbox_run — runs one program (the bundled Node) inside a Windows AppContainer and a Job Object.
// M9 prototype (docs/ROADMAP_M9_M15.md, ADR-002). Build: tools/sandbox/build.ps1 (csc from .NET Framework 4.x).
//
//   sandbox_run.exe --rw <dir> [--rw <dir>] [--ro <dir>] [--cwd <dir>] [--mem <MB>] [--procs <n>]
//                   [--timeout <sec>] -- <exe> [args...]
//
// What the child gets:
//   - an AppContainer token with no capabilities: no network (outbound, inbound or loopback),
//     no access to the user's files except the folders granted here (--rw read/write, --ro read/execute);
//   - a Job Object: at most <procs> processes, <mem> MB committed memory, killed with the whole tree
//     when the timeout passes or when this helper exits;
//   - a minimal environment (SystemRoot, TEMP inside the first --rw folder, PATH = the exe's folder).
// stdin/stdout/stderr are passed through. Exit code: the child's, 124 on timeout, 125 on setup failure.
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;

static class SandboxRun
{
    const string ContainerName = "DeveloperLifeSimulator.Sandbox";

    static int Main(string[] argv)
    {
        var rw = new List<string>();
        var ro = new List<string>();
        string cwd = null;
        string temp = null;
        long memMb = 1024;
        int procs = 8;
        double timeout = 30;
        int i = 0;
        for (; i < argv.Length && argv[i] != "--"; i++)
        {
            switch (argv[i])
            {
                case "--rw": rw.Add(Path.GetFullPath(argv[++i])); break;
                case "--ro": ro.Add(Path.GetFullPath(argv[++i])); break;
                case "--cwd": cwd = Path.GetFullPath(argv[++i]); break;
                case "--temp": temp = Path.GetFullPath(argv[++i]); break;
                case "--mem": memMb = long.Parse(argv[++i]); break;
                case "--procs": procs = int.Parse(argv[++i]); break;
                case "--timeout": timeout = double.Parse(argv[++i], System.Globalization.CultureInfo.InvariantCulture); break;
                default: return Fail("unknown option " + argv[i]);
            }
        }
        if (i >= argv.Length - 1 || rw.Count == 0)
            return Fail("usage: sandbox_run --rw <dir> [--ro <dir>] [--cwd <dir>] [--mem MB] [--procs n] [--timeout s] -- <exe> [args]");
        string exe = Path.GetFullPath(argv[i + 1]);
        var childArgs = new List<string>();
        for (int k = i + 2; k < argv.Length; k++) childArgs.Add(argv[k]);
        try
        {
            IntPtr sid = ContainerSid();
            string sidText = SidString(sid);
            foreach (var d in rw) Grant(d, sidText, "M");
            foreach (var d in ro) Grant(d, sidText, "RX");
            // The runtime folder only needs read/execute. Under Program Files that is already granted to
            // ALL APPLICATION PACKAGES and icacls would need admin rights, so a failure here is not fatal.
            try { Grant(Path.GetDirectoryName(exe), sidText, "RX"); } catch (Exception) { }
            temp = temp ?? Path.Combine(rw[0], ".tmp");
            Directory.CreateDirectory(temp);
            Grant(temp, sidText, "M");
            return Run(sid, exe, childArgs, cwd ?? rw[0], temp, memMb, procs, timeout);
        }
        catch (Exception e)
        {
            return Fail(e.Message);
        }
    }

    static int Fail(string message)
    {
        Console.Error.WriteLine("sandbox_run: " + message);
        return 125;
    }

    // --- AppContainer profile ---------------------------------------------------------------------

    static IntPtr ContainerSid()
    {
        IntPtr sid;
        int hr = Native.CreateAppContainerProfile(ContainerName, "Developer Life Simulator sandbox",
            "Runs the player's code with no network and only the game's folders.", IntPtr.Zero, 0, out sid);
        if (hr == unchecked((int)0x800700B7)) // ERROR_ALREADY_EXISTS
            hr = Native.DeriveAppContainerSidFromAppContainerName(ContainerName, out sid);
        if (hr != 0) throw new Win32Exception(hr, "AppContainer profile failed (0x" + hr.ToString("X8") + ")");
        return sid;
    }

    static string SidString(IntPtr sid)
    {
        IntPtr p;
        if (!Native.ConvertSidToStringSid(sid, out p)) throw new Win32Exception();
        string s = Marshal.PtrToStringUni(p);
        Native.LocalFree(p);
        return s;
    }

    // Grants the container SID access to a folder (inherited by everything inside, including files
    // created later). Skipped when the folder's ACL already names the SID, so it runs once per folder.
    static void Grant(string dir, string sid, string rights)
    {
        if (string.IsNullOrEmpty(dir) || !Directory.Exists(dir)) return;
        string target = dir.TrimEnd('\\');
        string current = Icacls("\"" + target + "\"");
        // Only an ACE set on this folder itself counts; an inherited one reads "SID:(I)(OI)(CI)(RX)".
        if (current.IndexOf(sid + ":(OI)(CI)(" + rights + ")", StringComparison.OrdinalIgnoreCase) >= 0) return;
        Icacls("\"" + target + "\" /grant *" + sid + ":(OI)(CI)" + rights + " /Q", true);
    }

    static string Icacls(string args, bool mustSucceed = false)
    {
        var psi = new ProcessStartInfo("icacls.exe", args)
        {
            UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true
        };
        using (var p = Process.Start(psi))
        {
            string output = p.StandardOutput.ReadToEnd();
            string error = p.StandardError.ReadToEnd();
            p.WaitForExit();
            if (mustSucceed && p.ExitCode != 0) throw new Exception("icacls " + args + " failed: " + error);
            return output;
        }
    }

    // --- process --------------------------------------------------------------------------------

    static int Run(IntPtr sid, string exe, List<string> args, string cwd, string temp, long memMb, int procs, double timeout)
    {
        IntPtr job = Native.CreateJobObject(IntPtr.Zero, null);
        if (job == IntPtr.Zero) throw new Win32Exception();
        var limits = new Native.JOBOBJECT_EXTENDED_LIMIT_INFORMATION();
        limits.BasicLimitInformation.LimitFlags = Native.JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE | Native.JOB_OBJECT_LIMIT_ACTIVE_PROCESS
            | Native.JOB_OBJECT_LIMIT_JOB_MEMORY | Native.JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION;
        limits.BasicLimitInformation.ActiveProcessLimit = (uint)procs;
        limits.JobMemoryLimit = (UIntPtr)(ulong)(memMb * 1024 * 1024);
        int size = Marshal.SizeOf(limits);
        IntPtr buf = Marshal.AllocHGlobal(size);
        Marshal.StructureToPtr(limits, buf, false);
        if (!Native.SetInformationJobObject(job, 9 /* JobObjectExtendedLimitInformation */, buf, (uint)size))
            throw new Win32Exception();
        Marshal.FreeHGlobal(buf);

        // SECURITY_CAPABILITIES with no capabilities: the container gets nothing beyond its granted folders.
        var caps = new Native.SECURITY_CAPABILITIES { AppContainerSid = sid, Capabilities = IntPtr.Zero, CapabilityCount = 0, Reserved = 0 };
        IntPtr capsPtr = Marshal.AllocHGlobal(Marshal.SizeOf(caps));
        Marshal.StructureToPtr(caps, capsPtr, false);
        IntPtr attrSize = IntPtr.Zero;
        Native.InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref attrSize);
        IntPtr attrs = Marshal.AllocHGlobal(attrSize);
        if (!Native.InitializeProcThreadAttributeList(attrs, 1, 0, ref attrSize)) throw new Win32Exception();
        if (!Native.UpdateProcThreadAttribute(attrs, 0, (IntPtr)Native.PROC_THREAD_ATTRIBUTE_SECURITY_CAPABILITIES, capsPtr,
            (IntPtr)Marshal.SizeOf(caps), IntPtr.Zero, IntPtr.Zero)) throw new Win32Exception();

        var si = new Native.STARTUPINFOEX();
        si.StartupInfo.cb = Marshal.SizeOf(si);
        si.StartupInfo.dwFlags = Native.STARTF_USESTDHANDLES;
        si.StartupInfo.hStdInput = Native.GetStdHandle(-10);
        si.StartupInfo.hStdOutput = Native.GetStdHandle(-11);
        si.StartupInfo.hStdError = Native.GetStdHandle(-12);
        si.lpAttributeList = attrs;

        var cmd = new StringBuilder(Quote(exe));
        foreach (var a in args) cmd.Append(' ').Append(Quote(a));
        // Windows wants the block sorted by name, each entry NUL-terminated, the block ending in an extra NUL.
        var vars = new SortedDictionary<string, string>(StringComparer.OrdinalIgnoreCase)
        {
            { "NO_COLOR", "1" }, { "PATH", Path.GetDirectoryName(exe) },
            { "SystemDrive", Environment.GetEnvironmentVariable("SystemDrive") },
            { "SystemRoot", Environment.GetEnvironmentVariable("SystemRoot") },
            { "TEMP", temp }, { "TMP", temp },
            // AppContainer creation looks these up in the new environment (error 203 without them).
            // They point inside the sandbox, never at the real user profile.
            { "LOCALAPPDATA", temp }, { "USERPROFILE", temp }, { "APPDATA", temp },
        };
        var envText = new StringBuilder();
        foreach (var kv in vars) envText.Append(kv.Key).Append('=').Append(kv.Value).Append('\0');
        envText.Append('\0');
        string env = envText.ToString();
        IntPtr envPtr = Marshal.AllocHGlobal(env.Length * 2 + 2);
        Marshal.Copy(env.ToCharArray(), 0, envPtr, env.Length);
        Marshal.WriteInt16(envPtr, env.Length * 2, 0);

        Native.PROCESS_INFORMATION pi;
        uint flags = Native.EXTENDED_STARTUPINFO_PRESENT | Native.CREATE_SUSPENDED | Native.CREATE_UNICODE_ENVIRONMENT | Native.CREATE_NO_WINDOW;
        if (Environment.GetEnvironmentVariable("DLS_SANDBOX_INHERIT_ENV") == "1") { envPtr = IntPtr.Zero; flags &= ~Native.CREATE_UNICODE_ENVIRONMENT; }
        if (!Native.CreateProcess(null, cmd, IntPtr.Zero, IntPtr.Zero, true, flags, envPtr, cwd, ref si, out pi))
            { int err = Marshal.GetLastWin32Error(); throw new Win32Exception(err, "CreateProcess failed (" + err + "): " + new Win32Exception(err).Message); }
        if (!Native.AssignProcessToJobObject(job, pi.hProcess))
        {
            Native.TerminateProcess(pi.hProcess, 125);
            throw new Win32Exception();
        }
        Native.ResumeThread(pi.hThread);
        uint wait = Native.WaitForSingleObject(pi.hProcess, (uint)Math.Max(1, timeout * 1000));
        if (wait != 0)
        {
            Native.TerminateJobObject(job, 124);
            Console.Error.WriteLine("sandbox_run: timed out after " + timeout + "s");
            return 124;
        }
        uint code;
        Native.GetExitCodeProcess(pi.hProcess, out code);
        Native.TerminateJobObject(job, 0); // anything the child left behind goes too
        return (int)code;
    }

    // Windows command-line quoting (CommandLineToArgvW rules).
    static string Quote(string a)
    {
        if (a.Length > 0 && a.IndexOfAny(new[] { ' ', '\t', '"' }) < 0) return a;
        var sb = new StringBuilder("\"");
        int slashes = 0;
        foreach (char c in a)
        {
            if (c == '\\') { slashes++; continue; }
            if (c == '"') sb.Append('\\', slashes * 2 + 1);
            else sb.Append('\\', slashes);
            slashes = 0;
            sb.Append(c);
        }
        sb.Append('\\', slashes * 2).Append('"');
        return sb.ToString();
    }
}

static class Native
{
    public const uint JOB_OBJECT_LIMIT_ACTIVE_PROCESS = 0x8;
    public const uint JOB_OBJECT_LIMIT_JOB_MEMORY = 0x200;
    public const uint JOB_OBJECT_LIMIT_DIE_ON_UNHANDLED_EXCEPTION = 0x400;
    public const uint JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE = 0x2000;
    public const int PROC_THREAD_ATTRIBUTE_SECURITY_CAPABILITIES = 0x20009;
    public const uint EXTENDED_STARTUPINFO_PRESENT = 0x80000;
    public const uint CREATE_SUSPENDED = 0x4;
    public const uint CREATE_UNICODE_ENVIRONMENT = 0x400;
    public const uint CREATE_NO_WINDOW = 0x08000000;
    public const int STARTF_USESTDHANDLES = 0x100;

    [StructLayout(LayoutKind.Sequential)]
    public struct SECURITY_CAPABILITIES { public IntPtr AppContainerSid; public IntPtr Capabilities; public uint CapabilityCount; public uint Reserved; }

    [StructLayout(LayoutKind.Sequential)]
    public struct JOBOBJECT_BASIC_LIMIT_INFORMATION
    {
        public long PerProcessUserTimeLimit; public long PerJobUserTimeLimit; public uint LimitFlags;
        public UIntPtr MinimumWorkingSetSize; public UIntPtr MaximumWorkingSetSize; public uint ActiveProcessLimit;
        public UIntPtr Affinity; public uint PriorityClass; public uint SchedulingClass;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct IO_COUNTERS { public ulong a, b, c, d, e, f; }

    [StructLayout(LayoutKind.Sequential)]
    public struct JOBOBJECT_EXTENDED_LIMIT_INFORMATION
    {
        public JOBOBJECT_BASIC_LIMIT_INFORMATION BasicLimitInformation; public IO_COUNTERS IoInfo;
        public UIntPtr ProcessMemoryLimit; public UIntPtr JobMemoryLimit; public UIntPtr PeakProcessMemoryUsed; public UIntPtr PeakJobMemoryUsed;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct STARTUPINFO
    {
        public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct STARTUPINFOEX { public STARTUPINFO StartupInfo; public IntPtr lpAttributeList; }

    [StructLayout(LayoutKind.Sequential)]
    public struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }

    [DllImport("userenv.dll", CharSet = CharSet.Unicode)]
    public static extern int CreateAppContainerProfile(string name, string display, string desc, IntPtr caps, uint count, out IntPtr sid);
    [DllImport("userenv.dll", CharSet = CharSet.Unicode)]
    public static extern int DeriveAppContainerSidFromAppContainerName(string name, out IntPtr sid);
    [DllImport("advapi32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool ConvertSidToStringSid(IntPtr sid, out IntPtr str);
    [DllImport("kernel32.dll")] public static extern IntPtr LocalFree(IntPtr p);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern IntPtr CreateJobObject(IntPtr attrs, string name);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool SetInformationJobObject(IntPtr job, int cls, IntPtr info, uint len);
    [DllImport("kernel32.dll", SetLastError = true)] public static extern bool AssignProcessToJobObject(IntPtr job, IntPtr proc);
    [DllImport("kernel32.dll", SetLastError = true)] public static extern bool TerminateJobObject(IntPtr job, uint code);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attr, IntPtr value, IntPtr size, IntPtr prev, IntPtr retSize);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool CreateProcess(string app, StringBuilder cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags, IntPtr env,
        string cwd, ref STARTUPINFOEX si, out PROCESS_INFORMATION pi);
    [DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int which);
    [DllImport("kernel32.dll")] public static extern uint ResumeThread(IntPtr thread);
    [DllImport("kernel32.dll")] public static extern uint WaitForSingleObject(IntPtr h, uint ms);
    [DllImport("kernel32.dll")] public static extern bool GetExitCodeProcess(IntPtr h, out uint code);
    [DllImport("kernel32.dll")] public static extern bool TerminateProcess(IntPtr h, uint code);
}
