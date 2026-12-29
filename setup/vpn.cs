using System;
using System.IO;
using System.Net;
using System.Runtime.InteropServices;

static class Vpn {
    const string Remote = "b235ae9a-1d64-49b8-a44c-5ff3d9095045", Local = "d9ee00de-c1ef-4617-bfe3-ffd8f5a08957";
    const string Port = "c35a604d-d22b-4e1a-91b4-68f674ee674b", Flags = "632ce23b-5167-435c-86d7-e903684aa80c";
    const string Four = "c38d57d1-05a7-4c33-904f-7fbceee60e82", Six = "4a72393b-319f-44bc-84c3-ba54dcb3b6b4";
    static readonly string[] home = { "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "169.254.0.0/16", "224.0.0.0/4", "255.255.255.255", "fe80::/10", "fc00::/7", "ff00::/8" };
    static readonly string layer = Guid.NewGuid().ToString();
    static readonly IntPtr name = Marshal.StringToHGlobalUni("vpn");
    static readonly Handler handler = Hear;
    static IntPtr engine, service;

    delegate void Body(int count, IntPtr words);
    delegate int Handler(int control, int kind, IntPtr data, IntPtr context);
    [StructLayout(LayoutKind.Sequential)] struct Entry { [MarshalAs(UnmanagedType.LPWStr)] public string name; public Body body; }
    [StructLayout(LayoutKind.Sequential)] struct Status { public int kind, state, accepts, code, own, step, wait; }

    [DllImport("tunnel.dll", EntryPoint = "WireGuardTunnelService", CallingConvention = CallingConvention.Cdecl)]
    static extern bool Udp([MarshalAs(UnmanagedType.LPWStr)] string file);
    [DllImport("wireguard-tunnel-tcp.dll", EntryPoint = "WireGuardTunnelService", CallingConvention = CallingConvention.Cdecl)]
    static extern bool Tcp([MarshalAs(UnmanagedType.LPWStr)] string file, [MarshalAs(UnmanagedType.LPWStr)] string kind);
    [DllImport("fwpuclnt.dll")] static extern int FwpmEngineOpen0(IntPtr server, int service, IntPtr identity, IntPtr session, out IntPtr engine);
    [DllImport("fwpuclnt.dll")] static extern int FwpmEngineClose0(IntPtr engine);
    [DllImport("fwpuclnt.dll")] static extern int FwpmSubLayerAdd0(IntPtr engine, IntPtr layer, IntPtr security);
    [DllImport("fwpuclnt.dll")] static extern int FwpmFilterAdd0(IntPtr engine, IntPtr filter, IntPtr security, out ulong id);

    [DllImport("advapi32.dll", EntryPoint = "StartServiceCtrlDispatcherW")] static extern bool StartServiceCtrlDispatcher([In] Entry[] table);
    [DllImport("advapi32.dll", EntryPoint = "RegisterServiceCtrlHandlerExW", CharSet = CharSet.Unicode)] static extern IntPtr RegisterServiceCtrlHandlerEx(string name, Handler handler, IntPtr context);
    [DllImport("advapi32.dll")] static extern bool SetServiceStatus(IntPtr service, ref Status status);

    static int Main(string[] args) {
        if (args[0] == "hold") return StartServiceCtrlDispatcher(new[] { new Entry { name = "", body = Hold }, new Entry() }) ? 0 : 1;
        return (args[1] == "udp" ? Udp(args[0]) : Tcp(args[0], args[1])) ? 0 : 1;
    }

    static void Hold(int count, IntPtr words) {
        service = RegisterServiceCtrlHandlerEx("", handler, IntPtr.Zero);
        try { Block(); Say(4, 0); } catch { Say(1, 1066); }
    }

    static int Hear(int control, int kind, IntPtr data, IntPtr context) {
        if (control == 4) return 0;
        if (control != 1 && control != 5) return 120;
        FwpmEngineClose0(engine);
        Say(1, 0);
        return 0;
    }

    static void Say(int state, int code) {
        Status status = new Status { kind = 16, state = state, accepts = state == 4 ? 5 : 0, code = code };
        SetServiceStatus(service, ref status);
    }

    static void Block() {
        IntPtr session = Room(72), own = Room(72);
        Marshal.WriteIntPtr(session, 16, name);
        Marshal.WriteInt32(session, 32, 1);
        Check(FwpmEngineOpen0(IntPtr.Zero, 10, IntPtr.Zero, session, out engine));
        Id(own, 0, layer);
        Marshal.WriteIntPtr(own, 16, name);
        Marshal.WriteInt16(own, 64, -1);
        Check(FwpmSubLayerAdd0(engine, own, IntPtr.Zero));
        foreach (string file in Directory.GetFiles(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "tls"), "*.conf"))
            foreach (string line in File.ReadAllLines(file)) {
                if (line.StartsWith("Address")) foreach (string one in line.Split('=')[1].Split(',')) Allow(14, Local, one.Trim());
                if (line.StartsWith("Endpoint")) Allow(12, Remote, line.Split('=')[1].Trim().Split(':')[0]);
            }
        foreach (string one in home) Allow(12, Remote, one);
        foreach (string family in new[] { Four, Six }) {
            Rule(family, 15, true, Flags, 6, 3, 1);
            Rule(family, 13, false, Port, 0, 2, 53);
            Rule(family, 0, false, null, 0, 0, 0);
        }
    }

    static void Allow(byte weight, string field, string text) {
        string[] part = text.Split('/');
        byte[] raw = IPAddress.Parse(part[0]).GetAddressBytes();
        int bits = part.Length > 1 ? int.Parse(part[1]) : raw.Length * 8;
        IntPtr at = Room(24);
        if (raw.Length == 16) { Marshal.Copy(raw, 0, at, 16); Marshal.WriteByte(at, 16, (byte)bits); }
        else { Array.Reverse(raw); Marshal.Copy(raw, 0, at, 4); Marshal.WriteInt32(at, 4, (int)(uint.MaxValue << 32 - bits)); }
        Rule(raw.Length == 16 ? Six : Four, weight, true, field, 0, raw.Length == 16 ? 0x101 : 0x100, at.ToInt64());
    }

    static void Rule(string family, byte weight, bool allow, string field, int match, int type, long value) {
        IntPtr filter = Room(200), condition = Room(40);
        ulong id;
        Marshal.WriteIntPtr(filter, 16, name);
        Id(filter, 64, family);
        Id(filter, 80, layer);
        Marshal.WriteInt32(filter, 96, 1);
        Marshal.WriteByte(filter, 104, weight);
        Marshal.WriteInt32(filter, 128, allow ? 0x1002 : 0x1001);
        if (field != null) {
            Id(condition, 0, field);
            Marshal.WriteInt32(condition, 16, match);
            Marshal.WriteInt32(condition, 24, type);
            Marshal.WriteInt64(condition, 32, value);
            Marshal.WriteInt32(filter, 112, 1);
            Marshal.WriteIntPtr(filter, 120, condition);
        }
        Check(FwpmFilterAdd0(engine, filter, IntPtr.Zero, out id));
    }

    static void Check(int code) { if (code != 0) throw new Exception("firewall " + code.ToString("x")); }
    static void Id(IntPtr at, int offset, string id) { Marshal.Copy(new Guid(id).ToByteArray(), 0, at + offset, 16); }
    static IntPtr Room(int size) { IntPtr at = Marshal.AllocHGlobal(size); Marshal.Copy(new byte[size], 0, at, size); return at; }
}
