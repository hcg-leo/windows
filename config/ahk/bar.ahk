class Bar {
    static height := Px(28), gap := 4, strips := [], open := Map(), order := [], used := "", screen := DllCall("GetDesktopWindow", "ptr"), minute := "", reaped := "", under := false, tick := ObjBindMethod(this, "Beat")
    static numerals := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
    static wants := Map(), blinks := 0, pulse := ObjBindMethod(this, "Blink")
    static front := 0, idle := Map()
    static soon := Map(-1, ObjBindMethod(this, "Refresh"), -40, ObjBindMethod(this, "Refresh"), -150, ObjBindMethod(this, "Refresh", true))
    static names := Map("windowsterminal", "terminal", "rustcord", "discord", "explorer", "files", "localsend_app", "localsend", "javaw", "minecraft", "prismlauncher", "prism")

    static wide => A_ScreenWidth - 2 * this.gap
    static foot => this.gap + this.height

    static Start() {
        this.canvas := Canvas(this.wide, this.height, "+E0x08000000"), this.canvas.flat := true
        this.Dock()
        DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.canvas.hwnd, "int", 34, "uint*", 0xfffffffe, "int", 4)
        dock := () => DllCall("GetDpiForWindow", "ptr", this.canvas.hwnd) = A_ScreenDPI ? this.Dock() : Reload(), wait := (*) => SetTimer(dock, -1000)
        OnMessage(DllCall("RegisterWindowMessage", "str", "TaskbarCreated"), wait)
        OnMessage(0x7E, wait), OnMessage(0x2E0, wait)
        OnMessage(0x8001, ObjBindMethod(this, "Notice"))
        OnMessage(0x218, (kind, data, *) => (Level.Power(kind, data), kind != 0x8013 && this.Changed()))
        OnMessage(DllCall("RegisterWindowMessage", "str", "SHELLHOOK"), ObjBindMethod(this, "Shell"))
        DllCall("RegisterShellHookWindow", "ptr", A_ScriptHwnd)
        DllCall("SetWinEventHook", "uint", 0x8017, "uint", 0x8018, "ptr", 0, "ptr", CallbackCreate((*) => Bar.Changed(), "F", 7), "uint", 0, "uint", 0, "uint", 2, "ptr")
        DllCall("SetWinEventHook", "uint", 0x800C, "uint", 0x800C, "ptr", 0, "ptr", CallbackCreate((hook, event, hwnd, object, *) => object = 0 && this.Renamed(hwnd), "F", 7), "uint", 0, "uint", 0, "uint", 2, "ptr")
        OnExit(ObjBindMethod(this, "Leave"))
    }

    static Tell(message, hwnd := this.canvas.hwnd, state := 0, edge := 1, area := [0, 0, A_ScreenWidth, this.foot + this.gap]) {
        NumPut("uint", 48, data := Buffer(48, 0))
        NumPut("ptr", hwnd, "uint", 0x8001, "uint", edge, "int", area[1], "int", area[2], "int", area[3], "int", area[4], "ptr", state, data, 8)
        return DllCall("shell32\SHAppBarMessage", "uint", message, "ptr", data, "ptr")
    }

    static Dock() {
        this.Hide(true)
        for message in [1, 0, 2, 3]
            this.Tell(message)
        this.Inset(), this.canvas.Size(this.wide, this.height)
        this.canvas.gui.Show(Format("NA x{} y{} w{} h{}", this.gap, this.gap, this.wide, this.height))
        this.Refresh()
    }

    static Inset() {
        this.Clear()
        Loop MonitorGetCount() {
            MonitorGet(A_Index, &left, &top, &right, &bottom)
            for edge, area in Map(0, [left, top, left + this.gap, bottom], 1, [left, top, right, top + this.gap], 2, [right - this.gap, top, right, bottom], 3, [left, bottom - this.gap, right, bottom]) {
                if edge = 1 && A_Index = MonitorGetPrimary()
                    continue
                this.strips.Push(strip := Gui("-Caption +ToolWindow"))
                for message in [0, 2, 3]
                    this.Tell(message, strip.Hwnd, 0, edge, area)
            }
        }
    }

    static Clear() {
        for strip in this.strips
            this.Tell(1, strip.Hwnd), strip.Destroy()
        this.strips := []
    }

    static Hide(hidden) {
        this.Tell(10, Tray(), hidden)
        try WinSetTransparent(hidden ? 0 : "Off", Tray()), WinSetExStyle(hidden ? "+0x20" : "-0x20", Tray())
    }

    static Notice(wide, long, number, hwnd) {
        if wide != 2 || hwnd != this.canvas.hwnd
            return
        WinSetAlwaysOnTop(!long, this.canvas.hwnd)
        if long
            WinMoveBottom(this.canvas.hwnd)
        this.under := long, this.Refresh()
    }

    static Leave(reason, *) {
        this.Clear(), this.Tell(1)
        if !(reason ~= "Single|Reload")
            this.Hide(false)
    }

    static Shell(event, hwnd, *) {
        if event = 1 {
            for wait in [1, 40, 250, 900]
                SetTimer(Bare.Bind(hwnd), -wait)
        }
        if event = 12
            Level.Key(hwnd >> 16 & 0xFFF)
        if event = 0x8006
            this.Want(hwnd)
        if event = 1 || event = 2 || event = 6 && !this.open.Has(hwnd)
            this.Changed()
    }

    static Want(hwnd) {
        if this.wants.Has(hwnd) || WinActive(hwnd) || !this.Shown(hwnd, 2)
            return
        this.wants[hwnd] := true, this.blinks := 6
        this.Refresh(true), SetTimer(this.pulse, 300)
    }

    static Blink() {
        if !this.wants.Count || --this.blinks <= 0
            this.blinks := 0, SetTimer(this.pulse, 0)
        this.Refresh()
    }

    static Settled() {
        gone := []
        for hwnd in this.wants
            if hwnd = this.front || !DllCall("IsWindow", "ptr", hwnd)
                gone.Push(hwnd)
        for hwnd in gone
            this.wants.Delete(hwnd)
        return gone.Length
    }

    static Lit(wanted, ink) => wanted && !Mod(this.blinks, 2) ? Nord.frost : ink

    static Renamed(hwnd) {
        if hwnd = this.screen || hwnd = this.front && this.open.Get(hwnd, "") != this.Name(hwnd)
            this.Changed()
    }

    static Reap() {
        if !Tray()
            return
        DetectHiddenWindows true
        shell := WinGetPID(Tray()), found := Map(), idle := Map()
        for hwnd in WinGetList("ahk_exe explorer.exe")
            try found[WinGetPID(hwnd)] := true
        DetectHiddenWindows false
        for pid in found
            if pid != shell && !WinExist("ahk_pid " pid)
                this.idle.Has(pid) ? ProcessClose(pid) : idle[pid] := true
        this.idle := idle
    }

    static Changed() {
        for wait, refresh in this.soon
            SetTimer(refresh, wait)
    }

    static Refresh(scan := false) {
        this.front := WinExist("A")
        if this.Settled() || scan || !this.used
            this.used := this.Scan()
        left := [], this.Desktops(left), this.Windows(left)
        right := this.Status(), x := 0, start := this.wide, gap := Px(14)
        for item in right
            start -= this.Place(item, 0)
        for item in left
            x := this.Place(item, x + (!item.roman && x && left[A_Index - 1].roman ? gap : 0))
        while x > start
            x -= left.Pop().w
        lines := []
        for item in left
            if !item.roman && A_Index > 1
                lines.Push(this.Line(item.x - (left[A_Index - 1].roman ? gap // 3 : 1)))
        left.Push(this.Middle(x, start)*)
        for item in right {
            if A_Index > 1
                lines.Push(this.Line(start - 1))
            start := this.Place(item, start), left.Push(item)
        }
        left.Push(lines*), this.canvas.Set(left), this.minute := A_Min, this.Mute(), this.Next()
    }

    static Middle(x, start) {
        room := Min(start - x, Px(700)) - Px(20), name := Media.name, by := Media.artist = "" ? "" : "  " Media.artist
        if name = "" || room <= Px(100)
            return []
        if this.canvas.Width(name by) > room
            by := ""
        if this.canvas.Width(name) > room {
            while name != "" && this.canvas.Width(name "...") > room
                name := SubStr(name, 1, -1)
            name := RTrim(name) "..."
        }
        item := Cell(name by, ink := Media.on ? Nord.text : Nord.faint, (middle, *) => middle || Media.Press(false)), item.other := () => Media.Press(true), item.parts := [[name, ink], [by, Nord.faint]], this.Place(item, 0)
        item.x := Max(x, Min((this.wide - item.w) // 2, start - item.w))
        return [item]
    }

    static Mute() {
        static popup := 0
        if DllCall("IsWindow", "ptr", popup)
            return
        popup := 0
        while popup := DllCall("FindWindowEx", "ptr", 0, "ptr", popup, "str", "XamlExplorerHostIslandWindow", "ptr", 0, "ptr")
            if WinGetExStyle(popup) & 0x8000000
                return WinSetTransparent(0, popup)
    }

    static Beat() {
        if A_Min != this.reaped
            this.reaped := A_Min, Level.Settle(), this.Reap()
        if !this.under && Media.Check() | Buds.Check() | Study.Check() || A_Min != this.minute
            return this.Refresh(true)
        if !this.under
            this.clock.text := this.Time(), this.canvas.Set(this.canvas.items)
        this.Next()
    }

    static Next() => SetTimer(this.tick, this.under ? -2000 : A_MSec - 1005)

    static Time() => FormatTime(, "HH:mm")

    static Place(item, x) {
        item.x := x, item.h := this.height, item.w := item.roman ? this.canvas.Width(item.text, this.canvas.roman) + Px(12) : Max(this.canvas.Width(item.text) + Px(20), this.height)
        return x + item.w
    }

    static Line(x) => (line := Cell("", Nord.edge, , Nord.edge), line.x := x, line.w := 1, line.h := Px(13), line.y := (this.height - line.h) // 2, line)

    static Desktops(row) {
        key := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VirtualDesktops"
        ids := RegRead(key, "VirtualDesktopIDs", ""), now := RegRead(key, "CurrentVirtualDesktop", "")
        Loop Min(StrLen(ids) // 32, 10) {
            id := SubStr(ids, A_Index * 32 - 31, 32), go := ObjBindMethod(this, "Go", A_Index), busy := this.used.Has(id), ink := this.Lit(this.used.Get(id, 0) = 2, busy ? Nord.text : Nord.faint)
            if busy || id = now || A_Index <= 5
                row.Push(item := Cell(this.numerals[A_Index], id = now ? Nord.frost : ink, go)), item.roman := row.Length
        }
    }

    static Go(n, *) => (Desktop(n, 9), this.Changed())

    static Scan() {
        static desktops := ComObject("{AA509086-5CA9-4C25-8F95-589D3C07B48A}", "{A5CD92FF-29BE-454C-8D04-D82879FB3F1B}")
        DetectHiddenWindows true
        used := Map()
        for hwnd in WinGetList() {
            if !this.Shown(hwnd, 2)
                continue
            try {
                ComCall(4, desktops, "ptr", hwnd, "ptr", id := Buffer(16, 0)), text := ""
                Loop 16
                    text .= Format("{:02X}", NumGet(id, A_Index - 1, "uchar"))
                used[text] := this.wants.Has(hwnd) ? 2 : used.Get(text, 1)
            }
        }
        DetectHiddenWindows false
        return used
    }

    static Shown(hwnd, cloak := 0, bare := false) => Shown(hwnd, cloak, bare)

    static Windows(row) {
        open := Map(), order := [], count := Map(), now := WinExist("A")
        for hwnd in WinGetList()
            if this.Shown(hwnd)
                open[hwnd] := this.Name(hwnd)
        for hwnd in this.order
            if open.Has(hwnd)
                order.Push(hwnd)
        for hwnd in open
            if !this.open.Has(hwnd)
                order.Push(hwnd)
        this.open := open, this.order := order
        for hwnd in order {
            name := open[hwnd], number := count[name] := count.Get(name, 0) + 1, pick := ObjBindMethod(this, "Pick", hwnd)
            if number > 1
                name .= " " number
            row.Push(hwnd = now ? Cell(name, Nord.bright, pick) : Cell(name, this.Lit(this.wants.Has(hwnd), Nord.faint), pick))
        }
    }

    static Name(hwnd) {
        try {
            name := RegExReplace(StrLower(WinGetProcessName(hwnd)), "\.exe$")
            return name = "applicationframehost" ? StrLower(SubStr(WinGetTitle(hwnd), 1, 20)) : this.names.Get(name, name)
        }
        return "?"
    }

    static Jump(n, *) {
        if n <= this.order.Length
            Strike(0xE8), Focus(this.order[n])
    }

    static Pick(hwnd, close, *) {
        try close ? WinClose(hwnd) : WinActive(hwnd) ? WinMinimize(hwnd) : Focus(hwnd)
        this.Changed()
    }

    static Status() {
        row := [], settings := (*) => Send("#a")
        if !DllCall("wininet\InternetGetConnectedState", "uint*", 0, "uint", 0)
            row.Push(Cell("offline", Nord.red, settings))
        if Buds.linked || Buds.lid || Buds.trying || Buds.shown
            row.Push(Buds.Item())
        DllCall("GetSystemPowerStatus", "ptr", power := Buffer(12, 0))
        charge := NumGet(power, 2, "uchar")
        if NumGet(power, 0, "uchar") != 1 && !(NumGet(power, 1, "uchar") & 128) && charge <= 20
            row.Push(Label("bat", charge, settings, Nord.red))
        if time := Study.Item()
            row.Push(time)
        row.Push(Cell(StrLower(FormatTime(, "ddd d MMM")), Nord.text, panel := (*) => Send("#n")))
        row.Push(this.clock := Cell(this.Time(), Nord.bright, panel))
        return row
    }
}
