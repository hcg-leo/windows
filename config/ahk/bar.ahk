class Bar {
    static dpi := Density(), height := Px(28), gap := 4, strips := [], used := Map(), wants := Map(), idle := Map(), under := false, title := ""
    static numerals := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"], path := "Software\Microsoft\Windows\CurrentVersion\Explorer\VirtualDesktops"
    static later := ObjBindMethod(this, "Refresh", true), step := ObjBindMethod(this, "Line"), sweep := ObjBindMethod(this, "Reap"), named := ObjBindMethod(this, "Name")

    static wide => A_ScreenWidth - 2 * this.gap

    static Start() {
        this.canvas := Canvas(this.wide, this.height, "+E0x08000000"), this.canvas.moved := () => this.Refresh(), this.Dock()
        dock := () => Density() = this.dpi ? this.Dock() : Reload(), wait := (*) => SetTimer(dock, -1000)
        OnMessage(DllCall("RegisterWindowMessage", "str", "TaskbarCreated"), wait), OnMessage(0x7E, wait), OnMessage(0x2E0, wait)
        OnMessage(0x1E, (*) => this.Turn())
        OnMessage(0x8001, ObjBindMethod(this, "Notice"))
        OnMessage(0x218, (kind, data, *) => (Level.Power(kind, data), kind != 0x8013 && this.Turn()))
        OnMessage(DllCall("RegisterWindowMessage", "str", "SHELLHOOK"), ObjBindMethod(this, "Shell")), DllCall("RegisterShellHookWindow", "ptr", A_ScriptHwnd)
        DllCall("SetWinEventHook", "uint", 0x8017, "uint", 0x8018, "ptr", 0, "ptr", CallbackCreate((*) => this.Changed(), "F", 7), "uint", 0, "uint", 0, "uint", 2, "ptr")
        Event.Key(this.path, () => (this.Refresh(), this.Changed())), Event.Network(() => (this.Refresh(), Vpn.Look()))
        OnExit(ObjBindMethod(this, "Leave")), this.Turn(), this.Refresh(true), this.Name()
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
        this.under := long, WinSetAlwaysOnTop(!long, hwnd)
        long ? WinMoveBottom(hwnd) : this.Refresh(true)
    }

    static Lift(on) {
        if this.under
            WinSetAlwaysOnTop(on, this.canvas.hwnd), on || WinMoveBottom(this.canvas.hwnd)
    }

    static Name() {
        try {
            hwnd := DllCall("GetForegroundWindow", "ptr")
            if !(blank := !hwnd || WinGetClass(hwnd) ~= "^(Progman|WorkerW)$") && !Shown(hwnd, 2)
                return
            app := blank ? "" : RegExReplace(WinGetProcessName(hwnd), "\.exe$")
            title := blank ? "" : RegExReplace(StrLower(WinGetTitle(hwnd)), "i)^([\p{So}·•*\s]|\(\d+\))+| \W (\Q" app "\E|chromium|file explorer).*$|\s+$")
        } catch
            return
        if title != this.title
            this.title := title, this.Refresh()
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
        static id := 0, ring := CallbackCreate((*) => this.Turn(),, 4)
        id := DllCall("SetTimer", "ptr", 0, "ptr", id, "uint", 60001 - A_Sec * 1000 - A_MSec, "ptr", ring, "ptr"), Buds.Check(), this.Refresh()
    }

    static Refresh(scan := false, *) {
        if this.under && !Level.until
            return
        if scan
            this.used := this.Scan()
        row := [], x := 0, start := this.wide - Px(3)
        for item in this.Status()
            start := this.Place(item, start - this.canvas.Width(item.text) - Px(16)) - item.w, row.Push(item)
        for item in this.Desktops()
            x := this.Place(item, x), row.Push(item)
        this.Middle(row, x, start), this.Edge(row), this.canvas.Set(row), this.Line()
    }

    static Line() {
        left := Study.Left(), this.canvas.Line(Round(left * this.wide)), SetTimer(this.step, left ? 1000 : 0)
    }

    static Place(item, x) => (item.x := x, item.w := this.canvas.Width(item.text, item.roman ? this.canvas.roman : this.canvas.font) + Px(16), item.h := this.height, x + item.w)

    static Middle(row, left, right) {
        half := this.wide // 2, room := 2 * Min(half // 2, half - left, right - half), pad := Px(16), name := this.title, song := Media.name, by := Media.artist = "" ? "" : "  " Media.artist
        if StrLen(song) > 3 && InStr(name, song)
            name := ""
        if song != "" {
            if this.canvas.Width(name song by) + 2 * pad > room
                by := ""
            song := this.Cut(song, (name = "" ? room : room // 2) - pad), room -= this.canvas.Width(song by) + pad
        }
        items := []
        if name != ""
            items.Push(Cell(this.Cut(name, room - pad), Nord.text))
        if song != "" {
            items.Push(item := Cell(song by, ink := Media.on ? Nord.frost : Nord.faint, (middle, *) => middle || Media.Press(false)))
            item.other := () => Media.Press(true), item.parts := [[song, ink], [by, Media.on ? Nord.soft : Nord.faint]]
        }
        wide := 0
        for item in items
            wide := this.Place(item, wide)
        for item in items
            item.x += half - wide // 2, row.Push(item)
    }

    static Cut(text, room) {
        if this.canvas.Width(text) <= room
            return text
        while text != "" && this.canvas.Width(text "...") > room
            text := RTrim(SubStr(text, 1, -1))
        return text "..."
    }

    static Edge(row) {
        if Level.until && IsNumber(value := Level.Value()) && tall := Round(this.height * value / 100)
            row.Push(item := Cell("", 0,, Nord.frost)), item.x := this.wide - Px(3), item.y := this.height - tall, item.w := Px(3), item.h := tall
    }

    static Desktops() {
        row := [], ids := RegRead("HKCU\" this.path, "VirtualDesktopIDs", ""), now := Current()
        Loop Max(5, Min(StrLen(ids) // 32, 10)) {
            id := SubStr(ids, A_Index * 32 - 31, 32), here := A_Index = now, state := this.used.Get(id, 0)
            if A_Index < 6 || here || state
                row.Push(item := Cell(this.numerals[A_Index], here ? Nord.bg : [Nord.dim, Nord.bright, Nord.frost][state + 1], Desktop.Bind(A_Index, 9), here ? Nord.frost : "")), item.roman := true
        }
        return row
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

    static Status() {
        DllCall("GetSystemPowerStatus", "ptr", power := Buffer(12, 0)), charge := NumGet(power, 2, "uchar")
        text := StrLower(FormatTime(, "ddd d  HH:mm")), mouse := this.canvas.mouse
        if charge < 101 && mouse != -1 && (mouse << 48 >> 48) >= this.wide - Px(3) - this.canvas.Width(text) - Px(16)
            text := Format("{:" StrLen(text) "}", charge "%")
        row := [Level.until ? Level.Item() : Cell(text, Nord.bright, (*) => Run("ms-settings:powersleep"))]
        if time := Study.Item()
            row.Push(time)
        if NumGet(power, 0, "uchar") != 1 && charge <= 20
            row.Push(Cell("battery " charge, Nord.red, (*) => Run("ms-settings:powersleep")))
        if Buds.linked || Buds.lid || Buds.trying
            row.Push(Buds.Item())
        if Vpn.state
            row.Push(Vpn.Item())
        if !DllCall("wininet\InternetGetConnectedState", "uint*", 0, "uint", 0)
            row.Push(Cell("offline", Nord.red, (*) => Run("ms-settings:network-wifi")))
        return row
    }
}
