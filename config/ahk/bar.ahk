class Bar {
    static dpi := Density(), height := Px(28), gap := 4, strips := [], used := Map(), wants := Map(), idle := Map(), under := false, title := "", peek := false, fixed := false, hush := false, power := 0, net := 1, front := 0, order := [], open := Map()
    static aliases := Map("windowsterminal", "terminal", "rustcord", "discord", "explorer", "files", "localsend_app", "localsend", "javaw", "minecraft", "prismlauncher", "prism")
    static numerals := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"], path := "Software\Microsoft\Windows\CurrentVersion\Explorer\VirtualDesktops"
    static later := ObjBindMethod(this, "Refresh", true), sweep := ObjBindMethod(this, "Reap"), named := ObjBindMethod(this, "Name"), look := ObjBindMethod(this, "Refresh")

    static wide => A_ScreenWidth - 2 * this.gap

    static Start() {
        this.canvas := Canvas(this.wide, this.height, "+E0x08000000"), this.canvas.moved := () => this.Refresh(), this.Dock()
        dock := () => (left := Busy()) ? SetTimer(dock, -left) : Density() = this.dpi ? this.Dock() : Reload(), wait := (*) => SetTimer(dock, -1000)
        OnMessage(DllCall("RegisterWindowMessage", "str", "TaskbarCreated"), wait), OnMessage(0x7E, wait), OnMessage(0x2E0, wait)
        OnMessage(0x1E, (*) => this.Turn())
        OnMessage(0x8001, ObjBindMethod(this, "Notice"))
        OnMessage(0x218, (kind, data, *) => (Level.Power(kind, data), kind = 0xA && this.Plug(), kind != 0x8013 && this.Turn()))
        OnMessage(DllCall("RegisterWindowMessage", "str", "SHELLHOOK"), ObjBindMethod(this, "Shell")), DllCall("RegisterShellHookWindow", "ptr", A_ScriptHwnd)
        DllCall("SetWinEventHook", "uint", 0x8017, "uint", 0x8018, "ptr", 0, "ptr", CallbackCreate((*) => this.Changed(), "F", 7), "uint", 0, "uint", 0, "uint", 2, "ptr")
        Event.Key(this.path, () => (this.Refresh(), this.Changed())), Event.Network(() => (this.Wire(), this.Refresh(), Vpn.Look()))
        OnExit(ObjBindMethod(this, "Leave")), this.power := Stats.Charge(), this.net := Online(), this.Turn(), this.Refresh(true), this.Name()
    }

    static Tell(message, hwnd := this.canvas.hwnd, state := 0, edge := 1, area := [0, 0, A_ScreenWidth, this.height + 2 * this.gap]) {
        NumPut("uint", 48, data := Buffer(48, 0))
        NumPut("ptr", hwnd, "uint", 0x8001, "uint", edge, "int", area[1], "int", area[2], "int", area[3], "int", area[4], "ptr", state, data, 8)
        return DllCall("shell32\SHAppBarMessage", "uint", message, "ptr", data, "ptr")
    }

    static Dock() {
        this.Hide(true)
        for message in [1, 0, 2, 3]
            this.Tell(message)
        this.Inset(), this.canvas.Size(this.wide, this.height), this.Refresh()
        this.canvas.gui.Show(Format("NA x{1} y{1} w{2} h{3}", this.gap, this.wide, this.height))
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
        Veil(hidden ? 0 : "Off")
    }

    static Notice(wide, long, number, hwnd) {
        if wide != 2 || hwnd != this.canvas.hwnd
            return
        if !long && (Covered() || Borrowed())
            return SetTimer(this.named, -1000)
        this.under := long, WinSetAlwaysOnTop(!long, hwnd)
        long ? WinMoveBottom(hwnd) : this.Refresh(true)
    }

    static Lift(on) {
        if this.under
            WinSetAlwaysOnTop(on, this.canvas.hwnd), on || WinMoveBottom(this.canvas.hwnd)
    }

    static Name() {
        if this.under && !Covered()
            this.Notice(2, 0, 0, this.canvas.hwnd)
        try {
            hwnd := DllCall("GetForegroundWindow", "ptr")
            if !(blank := !hwnd || WinGetClass(hwnd) ~= "^(Progman|WorkerW)$") && !Shown(hwnd, 2)
                return
            app := blank ? "" : RegExReplace(WinGetProcessName(hwnd), "\.exe$")
            title := blank ? "" : RegExReplace(StrLower(WinGetTitle(hwnd)), "i)^([\p{So}·•*\s]|\(\d+\))+| \W (\Q" app "\E|chromium|file explorer).*$|\s+$")
        } catch
            return
        if !blank && !this.open.Has(hwnd)
            this.Changed()
        if title != this.title || hwnd != this.front
            this.title := title, this.front := hwnd, this.Refresh()
    }

    static Leave(reason, *) {
        this.Clear(), this.Tell(1)
        if !(reason ~= "Single|Reload")
            this.Hide(false)
    }

    static Shell(event, hwnd, *) {
        if event = 1
            for wait in [1, 40, 250, 900]
                SetTimer(Bare.Bind(hwnd), -wait)
        if event = 2
            SetTimer(this.sweep, -5000), SetTimer(this.named, -100)
        if event = 6 && WinActive(hwnd)
            this.Name()
        if event = 12
            Level.Key(hwnd >> 16 & 0xFFF)
        if event = 0x8006 && !WinActive(hwnd) && Shown(hwnd, 2)
            this.wants[hwnd] := true, this.Changed()
        if event = 1 || event = 2
            this.Changed()
    }

    static Seen(hwnd) => this.wants.Has(hwnd) && (this.wants.Delete(hwnd), this.Changed())

    static Plug() {
        was := this.power, this.power := Stats.Charge(&text)
        if this.power && was != this.power
            Level.Say("battery", text)
    }

    static Wire() {
        was := this.net, this.net := Online()
        if was != this.net
            Level.Say("wifi", this.net ? "on" : "off")
    }

    static Reap() {
        DetectHiddenWindows true
        shell := WinGetPID("ahk_id " Tray()), found := Map(), idle := Map()
        for hwnd in WinGetList("ahk_exe explorer.exe")
            try found[WinGetPID(hwnd)] := true
        DetectHiddenWindows false
        for pid in found
            if pid != shell && !WinExist("ahk_pid " pid)
                this.idle.Has(pid) ? ProcessClose(pid) : idle[pid] := true
        this.idle := idle
        if idle.Count
            SetTimer(this.sweep, -60000)
    }

    static Changed() => SetTimer(this.later, -50)

    static Turn() {
        static id := 0, ring := CallbackCreate((*) => (Stats.Take(), this.Turn()),, 4)
        id := DllCall("SetTimer", "ptr", 0, "ptr", id, "uint", 60001 - A_Sec * 1000 - A_MSec, "ptr", ring, "ptr"), Buds.Check(), this.Wire(), this.Refresh()
    }

    static Refresh(scan := false, *) {
        if this.under && !Level.until
            return
        if scan
            this.used := this.Scan(), this.List()
        row := [clock := this.Clock()], x := 0, start := this.wide - Px(3) - this.canvas.Width(clock.text) - Px(16), this.Place(clock, start)
        if Buds.linked || Buds.lid || Buds.trying
            row.Push(item := Buds.Item()), this.Place(item, 0), item.x := start -= item.w
        for item in this.Desktops()
            x := this.Place(item, x), row.Push(item)
        edge := x, x += Px(14)
        for item in this.Apps() {
            if (x := this.Place(item, x)) > this.wide // 2 - Px(180)
                break
            edge := x, row.Push(item)
        }
        x := edge, this.Middle(row, x, start), this.canvas.level := Level.Fills() ? Level.Share() : Study.Share(), this.canvas.Set(row)
    }

    static Place(item, x) => (item.x := x, item.w := Max(item.w, this.canvas.Width(item.text, item.roman ? this.canvas.roman : this.canvas.font) + Px(16)), item.h := this.height, x + item.w)

    static Middle(row, left, right) {
        more := this.Going(), room := wide := 0
        for item in more
            room := this.Place(item, room)
        items := this.peek ? Stats.Items() : this.Names(left, right -= room, more.Length)
        for item in items
            wide := this.Place(item, wide)
        while items.Length > 1 && wide > 2 * Min(this.wide // 2 - left, right - this.wide // 2)
            wide -= items.RemoveAt(1).w
        x := (this.wide - (wide || room)) // 2, items.Push(more*)
        for item in items
            item.x := x, x += item.w, row.Push(item)
        SetTimer(this.look, this.peek ? -1000 : Study.Share() ? -5000 : 0)
    }

    static Toggle(*) => (this.fixed := !this.fixed, this.hush := !this.fixed, this.Refresh())

    static Names(left, right, busy) {
        half := this.wide // 2, room := 2 * Min(half // 2, half - left, right - half), pad := Px(16), song := Media.name, name := busy || Media.on && song != "" ? "" : this.title, by := Media.artist = "" ? "" : "  " Media.artist
        if StrLen(song) > 3 && InStr(name, song)
            name := ""
        if song != "" {
            if this.canvas.Width(name song by) + 2 * pad > room
                by := ""
            song := this.Cut(song, (name = "" ? room : room // 2) - pad), room -= this.canvas.Width(song by) + pad
        }
        items := []
        if room < Px(100)
            return items
        if name != ""
            items.Push(Cell(this.Cut(name, room - pad), Nord.text))
        if song != "" {
            items.Push(item := Cell(song by, ink := Media.on ? Nord.frost : Nord.faint, (middle, *) => middle || Media.Press(false)))
            item.other := () => Media.Press(true), item.parts := [[song, ink], [by, Media.on ? Nord.soft : Nord.faint]]
        }
        return items
    }

    static Cut(text, room) {
        if this.canvas.Width(text) <= room
            return text
        while text != "" && this.canvas.Width(text "...") > room
            text := RTrim(SubStr(text, 1, -1))
        return text "..."
    }

    static Desktops() {
        row := [], ids := Order(), now := Current()
        Loop Max(5, Min(StrLen(ids) // 32, 10)) {
            id := SubStr(ids, A_Index * 32 - 31, 32), here := A_Index = now, state := this.used.Get(id, 0)
            if A_Index < 6 || here || state
                row.Push(item := Cell(this.numerals[A_Index], here ? Nord.bg : [Nord.dim, Nord.bright, Nord.frost][state + 1], Desktop.Bind(A_Index, 9), here ? Nord.frost : "")), item.roman := true
        }
        return row
    }

    static List() {
        open := Map(), order := [], known := Map()
        for hwnd in this.order
            if DllCall("IsWindow", "ptr", hwnd)
                order.Push(hwnd), known[hwnd] := true
        for hwnd in WinGetList()
            if Shown(hwnd)
                open[hwnd] := this.Called(hwnd), known.Has(hwnd) || order.Push(hwnd)
        this.open := open, this.order := order
    }

    static Called(hwnd) {
        try {
            name := RegExReplace(StrLower(WinGetProcessName(hwnd)), "\.exe$")
            return name = "applicationframehost" ? this.Cut(StrLower(WinGetTitle(hwnd)), Px(160)) : this.aliases.Get(name, name)
        }
        return "?"
    }

    static Apps() {
        row := [], count := Map()
        for hwnd in this.order {
            if !this.open.Has(hwnd)
                continue
            name := this.open[hwnd], number := count[name] := count.Get(name, 0) + 1
            ink := hwnd = this.front ? Nord.bright : this.wants.Has(hwnd) ? Nord.frost : Nord.faint
            row.Push(Cell(number > 1 ? name " " number : name, ink, ObjBindMethod(this, "Pick", hwnd)))
        }
        return row
    }

    static Jump(n, *) {
        this.List()
        for hwnd in this.order
            if this.open.Has(hwnd) && !--n
                return (Strike(0xE8), Focus(hwnd))
    }

    static Pick(hwnd, close, *) {
        try close ? WinClose(hwnd) : WinActive(hwnd) ? WinMinimize(hwnd) : Focus(hwnd)
    }

    static Scan() {
        static desktops := ComObject("{AA509086-5CA9-4C25-8F95-589D3C07B48A}", "{A5CD92FF-29BE-454C-8D04-D82879FB3F1B}")
        DetectHiddenWindows true
        used := Map(), wants := Map()
        for hwnd in WinGetList()
            if Shown(hwnd, 2)
                try {
                    ComCall(4, desktops, "ptr", hwnd, "ptr", id := Buffer(16, 0)), text := ""
                    Loop 16
                        text .= Format("{:02X}", NumGet(id, A_Index - 1, "uchar"))
                    if this.wants.Has(hwnd)
                        wants[hwnd] := true
                    used[text] := wants.Has(hwnd) ? 2 : used.Get(text, 1)
                }
        DetectHiddenWindows false
        this.wants := wants
        return used
    }

    static Clock() {
        text := StrLower(FormatTime(, "ddd d  HH:mm")), mouse := this.canvas.mouse
        over := mouse != -1 && (mouse << 48 >> 48) >= this.wide - Px(3) - this.canvas.Width(text) - Px(16)
        this.hush := this.hush && over, this.peek := this.fixed || over && !this.hush
        return Cell(text, Nord.bright, ObjBindMethod(this, "Toggle"))
    }

    static Going() {
        DllCall("GetSystemPowerStatus", "ptr", power := Buffer(12, 0)), charge := NumGet(power, 2, "uchar"), row := []
        if NumGet(power, 0, "uchar") != 1 && charge <= 20
            row.Push(Cell("battery " charge, Nord.red, (*) => Run("ms-settings:powersleep")))
        if !this.net
            row.Push(Cell("offline", Nord.red, (*) => Run("ms-settings:network-wifi")))
        if Vpn.state && !Vpn.Fine()
            row.Push(Vpn.Item())
        if Study.Share()
            row.Push(Study.Item())
        if Level.until
            row.Push(Level.Item())
        return row
    }
}
