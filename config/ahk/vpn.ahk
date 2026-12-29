class Vpn {
    static home := "main", key := "HKCU\Volatile Environment", tries := 0, name := "", kind := "", state := 0, since := 0, missed := 0, held := false, echo := false, tick := ObjBindMethod(this, "Watch"), loose := ObjBindMethod(this, "Free")

    static Start() {
        OnMessage(0x8004, (index, *) => (this.Pick(index && index <= Vpns().Length ? Vpns()[index] : ""), 0))
        for name in Vpns()
            for kind in ["udp", "tls"]
                if this.Service(kind "-" name) = 4
                    this.name := name, this.kind := kind, this.held := true, this.Turn(3)
        if !this.state
            this.Free(), this.First()
    }

    static First() {
        if !this.state && this.tries < 3 && Online() && RegRead(this.key, "vpn", "") = "" && FileExist(Vault() "\tls\" this.home ".conf")
            this.tries += 1, this.Pick(this.home, true)
    }

    static Fine() => this.state = 3 && this.missed < 3

    static Free() => SetTimer(this.loose, this.state || !this.Stop() && this.Service("hold", 1) = 1 ? 0 : 100)

    static Item() => Cell("vpn " (this.state = 4 ? "failed" : this.name), this.state = 4 || this.held ? Nord.red : Nord.soft, (*) => this.Pick(""))

    static Pick(name, alone := false) {
        Critical()
        if !alone
            this.tries := 3, RegWrite("seen", "REG_SZ", this.key, "vpn")
        if name = "" && this.held
            Level.Say("vpn", "off")
        this.name := name, this.kind := "", this.held := this.held && name != "", this.Stop(), this.Turn(name != "")
        if name = ""
            this.Free()
    }

    static Turn(state) {
        this.state := state, this.since := A_TickCount, this.missed := 0, this.echo := false
        SetTimer(this.tick, state ? [200, 200, 5000, -4000][state] : 0), Bar.Refresh()
    }

    static Retry() {
        if this.kind = "tls" && !this.held
            return (this.Stop(), this.Turn(4))
        again := this.tries = 1 && !this.held, this.tries += again
        this.kind := this.kind = "udp" && !again ? "udp" : "", this.Stop(), this.Turn(1)
    }

    static Look() => this.state = 3 ? SetTimer(this.tick, 200) : this.First()

    static Watch() {
        Critical()
        gone := A_TickCount - this.since
        if this.state = 4
            return (this.Pick("", true), this.First())
        if this.state = 1 {
            if this.Stop()
                return gone > 10000 && this.Turn(4)
            this.kind := this.kind = "" && FileExist(Vault() "\udp\" this.name ".conf") ? "udp" : "tls"
            return (this.Service(this.kind "-" this.name, 0), this.Turn(2))
        }
        good := this.Ping()
        if this.state = 2
            return good ? this.Join() : gone > (this.kind = "udp" ? 4000 : 12000) && this.Retry()
        this.missed := good ? 0 : this.missed + 1, SetTimer(this.tick, good ? 5000 : 1000)
        if this.missed = 3
            Level.Say("vpn", this.name " lost")
        if this.missed > 5
            this.kind := "", this.Retry()
        else
            Bar.Refresh()
    }

    static Join() => (RegWrite("seen", "REG_SZ", this.key, "vpn"), this.held := true, this.Service("hold", 0), this.Turn(3), Level.Say("vpn", this.name " on"))

    static Stop() {
        busy := false
        for name in Vpns()
            for kind in ["udp", "tls"]
                if this.Service(kind "-" name, 1) != 1
                    busy := true
        return busy
    }

    static Service(name, act := -1) {
        static manager := DllCall("advapi32\OpenSCManager", "ptr", 0, "ptr", 0, "uint", 1, "ptr")
        if !service := DllCall("advapi32\OpenService", "ptr", manager, "str", "vpn-" name, "uint", 0x34, "ptr")
            return 1
        state := Buffer(28, 0)
        if act = 0
            DllCall("advapi32\StartService", "ptr", service, "uint", 0, "ptr", 0)
        if act = 1
            DllCall("advapi32\ControlService", "ptr", service, "uint", 1, "ptr", state)
        DllCall("advapi32\QueryServiceStatus", "ptr", service, "ptr", state), DllCall("advapi32\CloseServiceHandle", "ptr", service)
        return NumGet(state, 4, "uint")
    }

    static Ping() {
        static kept := DllCall("LoadLibrary", "str", "ws2_32", "ptr"), on := DllCall("ws2_32\WSAStartup", "ushort", 0x202, "ptr", Buffer(408)), line := -1, sent := 0
        if this.echo && DllCall("ws2_32\recv", "ptr", line, "ptr", Buffer(1500), "int", 1500, "int", 0) > 0
            return !(this.echo := false)
        if this.echo && A_TickCount - sent < 500
            return false
        if !this.echo {
            DllCall("ws2_32\closesocket", "ptr", line), line := DllCall("ws2_32\socket", "int", 2, "int", 2, "int", 17, "ptr")
            DllCall("ws2_32\ioctlsocket", "ptr", line, "int", 0x8004667E, "uint*", 1)
            NumPut("ushort", 2, "ushort", 0, "uint", 0x0200020A, from := Buffer(16, 0))
            if DllCall("ws2_32\bind", "ptr", line, "ptr", from, "int", 16)
                return false
        }
        NumPut("ushort", 2, "ushort", 0x3500, "uint", 0x0100020A, to := Buffer(16, 0)), NumPut("int64", 0x0000010000013412, "int64", 0x0002000000000000, "uchar", 1, ask := Buffer(17))
        this.echo := DllCall("ws2_32\sendto", "ptr", line, "ptr", ask, "int", 17, "int", 0, "ptr", to, "int", 16) = 17, sent := A_TickCount
        return false
    }
}
