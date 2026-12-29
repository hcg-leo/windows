class Vpn {
    static name := "", kind := "", state := 0, since := 0, missed := 0, held := false, echo := false, tick := ObjBindMethod(this, "Watch")

    static Start() {
        OnMessage(0x8004, (index, *) => (this.Pick(index && index <= Vpns().Length ? Vpns()[index] : ""), 0))
        for name in Vpns()
            for kind in ["udp", "tls"]
                if this.Service(kind "-" name) = 4
                    this.name := name, this.kind := kind, this.held := true, this.Turn(3)
        if !this.state
            this.Service("hold", 1)
    }

    static Item() => Cell("vpn " (this.state = 4 ? "failed" : this.name), this.state = 3 && this.missed < 3 ? Nord.frost : this.state = 4 || this.held ? Nord.red : Nord.soft, (*) => this.Pick(""))

    static Pick(name) {
        if name = ""
            this.held := false, this.Service("hold", 1)
        this.name := name, this.kind := "", this.Stop(), this.Turn(name != "")
    }

    static Turn(state) {
        this.state := state, this.since := A_TickCount, this.missed := 0, this.echo := false
        SetTimer(this.tick, state ? [200, 200, 5000, -4000][state] : 0), Bar.Refresh()
    }

    static Retry() {
        if this.kind = "tls" && !this.held
            return (this.Stop(), this.Turn(4))
        this.kind := this.kind = "udp" ? "udp" : "", this.Stop(), this.Turn(1)
    }

    static Look() => this.state = 3 && SetTimer(this.tick, 200)

    static Watch() {
        gone := A_TickCount - this.since
        if this.state = 4
            return this.Pick("")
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
        if good
            this.echo := false
        if this.missed > 5
            this.kind := "", this.Retry()
        else
            Bar.Refresh()
    }

    static Join() => (this.held := true, this.Service("hold", 0), this.Turn(3))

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
        static kept := DllCall("LoadLibrary", "str", "iphlpapi", "ptr"), port := DllCall("iphlpapi\IcmpCreateFile", "ptr"), done := DllCall("CreateEvent", "ptr", 0, "int", true, "int", false, "ptr", 0, "ptr"), reply := Buffer(256, 0)
        if this.echo && DllCall("WaitForSingleObject", "ptr", done, "uint", 0)
            return false
        good := this.echo && DllCall("iphlpapi\IcmpParseReplies", "ptr", reply, "uint", 256) && !NumGet(reply, 4, "uint")
        DllCall("ResetEvent", "ptr", done)
        this.echo := DllCall("iphlpapi\IcmpSendEcho2Ex", "ptr", port, "ptr", done, "ptr", 0, "ptr", 0, "uint", 0x0200020A, "uint", 0x0100020A, "ptr", reply, "ushort", 8, "ptr", 0, "ptr", reply, "uint", 256, "uint", 1500) || A_LastError = 997
        return good
    }
}
