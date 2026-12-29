class Stats {
    static at := 0, idle := 0, all := 0, card := 0, got := 0, sent := 0, busy := 0, down := 0, up := 0, heat := 0, draw := ""

    static Take() {
        gone := A_TickCount - this.at
        if gone < 900
            return
        DllCall("GetSystemTimes", "int64*", &idle := 0, "int64*", &kernel := 0, "int64*", &user := 0), all := kernel + user
        this.busy := all > this.all ? Round(100 - 100 * (idle - this.idle) / (all - this.all)) : 0, this.idle := idle, this.all := all
        DllCall("iphlpapi\GetBestInterface", "uint", 0x01010101, "uint*", &card := 0), NumPut("uint", card, row := Buffer(1352, 0), 8), DllCall("iphlpapi\GetIfEntry2", "ptr", row)
        got := NumGet(row, 1208, "int64"), sent := NumGet(row, 1280, "int64"), same := card = this.card
        this.down := same ? (got - this.got) / gone / 125 : 0, this.up := same ? (sent - this.sent) / gone / 125 : 0
        this.card := card, this.got := got, this.sent := sent, this.at := A_TickCount, this.heat := this.Heated(), this.draw := this.Drawn(gone)
    }

    static Items() {
        this.Take(), DllCall("GlobalMemoryStatusEx", "ptr", NumPut("uint", 64, ram := Buffer(64)) - 4), full := NumGet(ram, 4, "uint")
        row := [this.Pair("uptime", Study.Time(A_TickCount // 60000)), Study.More()*]
        row.Push(this.Pair("cpu", Format("{:3}%", this.busy), this.busy > 90))
        if this.draw != ""
            row.Push(this.Pair("gpu", Format("{:3}%", this.draw)))
        row.Push(this.Pair("ram", Format("{:.1f} gb", (NumGet(ram, 8, "int64") - NumGet(ram, 16, "int64")) / 2 ** 30), full > 90))
        if this.heat
            row.Push(this.Pair("heat", this.heat "°", this.heat > 94))
        row.Push(this.Pair("down", Format("{:5.1f}", this.down)), this.Pair("up", Format("{:5.1f} mbps", this.up)))
        if this.Charge(&text, &low)
            row.Push(this.Pair("battery", text, low))
        if Vpn.Fine()
            row.Push(item := this.Pair("vpn", Vpn.name)), item.click := (*) => Vpn.Pick("")
        return row
    }

    static Charge(&text := "", &low := 0) {
        DllCall("GetSystemPowerStatus", "ptr", power := Buffer(12, 0)), on := NumGet(power, 0, "uchar"), charge := NumGet(power, 2, "uchar"), left := NumGet(power, 4, "int")
        text := charge "% " (on ? "ac" : "dc") (left > 0 ? " " Study.Time(left // 60) : ""), low := charge <= 20
        return charge < 101 && 1 + on
    }

    static Pair(name, value, bad := false) => (item := Cell(name " " value, 0), item.parts := [[name " ", Nord.faint], [value, bad ? Nord.red : Nord.bright]], item)

    static Drawn(gone) {
        static card := 0, was := 0
        if !card
            StrPut(MonitorGetName(MonitorGetPrimary()), open := Buffer(80, 0)), DllCall("gdi32\D3DKMTOpenAdapterFromGdiDisplayName", "ptr", open), card := NumGet(open, 68, "int64")
        NumPut("uint", 5, "int64", card, ask := Buffer(808, 0))
        if DllCall("gdi32\D3DKMTQueryStatistics", "ptr", ask)
            return (card := 0, "")
        time := NumGet(ask, 24, "int64"), used := Round((time - was) / gone / 100), was := time
        return Max(0, Min(100, used))
    }

    static Heated() {
        static query := 0, zone := 0
        if !query
            DllCall("LoadLibrary", "str", "pdh"), DllCall("pdh\PdhOpenQuery", "ptr", 0, "ptr", 0, "ptr*", &query := 0), DllCall("pdh\PdhAddEnglishCounter", "ptr", query, "str", "\Thermal Zone Information(*)\Temperature", "ptr", 0, "ptr*", &zone := 0)
        DllCall("pdh\PdhCollectQueryData", "ptr", query)
        return DllCall("pdh\PdhGetFormattedCounterValue", "ptr", zone, "uint", 0x100, "ptr", 0, "ptr", value := Buffer(16, 0)) ? 0 : NumGet(value, 8, "int") - 273
    }
}
