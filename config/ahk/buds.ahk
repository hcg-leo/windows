class Buds {
    static home := EnvGet("LOCALAPPDATA") "\WPods", log := this.home "\logs\wpods.log", settings := this.home "\settings.json"
    static exe := EnvGet("ProgramFiles") "\WPods\WPods.exe", here := FileExist(this.exe) != ""
    static modes := ["× off", "● noise cancelling", "○ transparency", "◐ adaptive"], kinds := ["off", "noiseCancellation", "transparency", "adaptive"]
    static host := 0, main := 0, hook := 0, at := 0, linked := false, power := Map(), mode := 0, ids := Map(), stamp := ""
    static lid := false, told := false, asked := 0, flash := 0, until := 0, trying := 0, send := 0, tick := ObjBindMethod(this, "Watch")

    static Start() {
        if !this.here
            return
        OnMessage(0x8002, (*) => (this.Check(), this.linked || this.Connect(), 0)), OnMessage(0x219, (*) => (this.Follow(), ""))
        if !ProcessExist("WPods.exe")
            try RunWait("sc.exe start WPodsService",, "Hide"), Run('"' this.exe '" --startup')
        this.Follow(20000)
    }

    static Check() {
        if !this.here
            return false
        was := this.State()
        if !DllCall("IsWindow", "ptr", this.host)
            this.Find()
        if this.host
            this.Learn(), this.Read()
        if this.State() = was
            return false
        if this.linked
            this.trying := 0
        return true
    }

    static State() => this.linked "," this.Level(4) "," this.Level(2) "," this.Level(8) "," this.mode "," this.stamp "," this.lid "," this.told

    static Level(part) => this.power.Get(part, "")

    static Find() {
        this.host := this.main := window := this.at := 0, this.linked := false
        for title in ["WPods", "airpods"]
            while window := DllCall("FindWindowEx", "ptr", 0, "ptr", window, "ptr", 0, "str", title, "ptr") {
                style := DllCall("GetWindowLong", "ptr", window, "int", -20)
                if style & 0x80
                    this.host := window
                else if style & 0x40000
                    this.main := window
            }
        DllCall("UnhookWinEvent", "ptr", this.hook), this.hook := 0
        if !this.host
            return
        DllCall("GetWindowThreadProcessId", "ptr", this.host, "uint*", &id := 0)
        static moved := CallbackCreate((hook, event, hwnd, object, *) => object = 0 && Buds.Moved(hwnd), "F", 7)
        this.hook := DllCall("SetWinEventHook", "uint", 0x8000, "uint", 0x800B, "ptr", 0, "ptr", moved, "uint", id, "uint", 0, "uint", 0, "ptr")
        this.Edges()
    }

    static Learn() {
        try stamp := FileGetTime(this.settings)
        catch
            return
        if stamp = this.stamp
            return
        try facts := FileRead(this.settings, "UTF-8")
        catch
            return
        this.stamp := stamp, this.ids := Map(), keys := Map(), spot := 1
        while spot := RegExMatch(facts, 'i)"(\w+\.\w+)":\s*\{\s*"vk":\s*(\d+),\s*"mods":\s*(\d+)', &bind, spot) {
            spot += bind.Len, key := bind[2] "," bind[3]
            if !keys.Has(key)
                keys[key] := 100 + keys.Count
            this.ids[bind[1]] := keys[key]
        }
        if !this.mode && RegExMatch(facts, '"listeningMode":\s*"(\w+)"', &now)
            for index, kind in this.kinds
                if kind = now[1]
                    this.mode := index
    }

    static Read() {
        try file := FileOpen(this.log, "r", "CP28591")
        catch
            return
        if file.Length < this.at
            this.at := 0
        if file.Length = this.at
            return
        first := !this.at, file.Pos := start := Max(this.at, file.Length - 0x100000), text := file.Read(), text := SubStr(text, 1, InStr(text, "`n",, -1)), this.at := start + StrLen(text), spot := 1, was := this.mode
        while spot := RegExMatch(text, "RX aap: 04000400(?:04000[1-3]((?:\w{10})+)|09000D0([1-4]))|ui: conn: .*attached=(\w+)|nearby: \w+ lid (open|closed), bud in case=(\w+)|popup command battery value=`"(-?\d+) (-?\d+) (-?\d+)|app: start", &line, spot) {
            spot += line.Len
            if line[4] {
                if line[4] = "open" && line[5] = "True"
                    this.told := this.lid && this.told, this.lid := true, this.asked := A_TickCount + 15000
                else
                    this.asked := Min(this.asked, A_TickCount + 600)
                continue
            }
            if line[6] != "" {
                this.told := true
                for index, part in [4, 2, 8]
                    this.power[part] := (level := Integer(line[5 + index])) < 0 ? "" : level
                continue
            }
            this.linked := line[3] ? line[3] != "none" : SubStr(line[0], 1, 2) = "RX"
            if line[2]
                this.mode := Integer(line[2])
            Loop StrLen(line[1]) // 10
                if SubStr(part := SubStr(line[1], A_Index * 10 - 9, 10), 7, 2) != "04" && (level := Integer("0x" SubStr(part, 5, 2))) <= 100
                    this.power[Integer(SubStr(part, 1, 2))] := level
        }
        if first || this.trying
            this.lid := false
        else if this.lid
            this.Follow()
        if !first && this.linked && this.mode != was
            this.flash := A_TickCount + 1800, this.Follow()
    }

    static Item() {
        item := Cell("", Nord.soft, (*) => this.linked ? this.Toggle() : this.Connect()), lit := this.lid, item.back := lit ? Nord.frost : "", item.other := (*) => this.linked && this.Do("connection.on")
        live := this.linked || this.lid && this.told, item.parts := []
        if this.trying
            item.parts.Push(["  connecting", Nord.frost])
        else if A_TickCount < this.flash
            item.parts.Push(["  " this.modes[this.mode], Nord.frost])
        for part in [["  l ", 4], ["  r ", 2], ["  c ", 8]]
            if (level := this.Level(part[2])) != ""
                item.parts.Push([part[1], live ? Nord.soft : Nord.faint], [String(level), !live ? Nord.soft : level <= 20 ? Nord.red : Nord.text])
        if !item.parts.Length
            item.parts.Push(["  l -  r -  c -", Nord.faint])
        item.parts[1][1] := LTrim(item.parts[1][1]), item.text := ""
        for part in item.parts {
            item.text .= part[1]
            if lit
                part[2] := part[1] ~= "\d" ? Nord.bg : Nord.edge
        }
        return item
    }

    static Toggle() {
        next := this.mode = 2 ? 3 : 2
        if this.Do("noise." this.kinds[next])
            this.mode := next, this.flash := A_TickCount + 1800, Bar.Refresh()
    }

    static Do(action) {
        if !this.host || !this.ids.Has(action)
            return false
        this.Follow()
        return DllCall("PostMessage", "ptr", this.host, "uint", 0x312, "ptr", this.ids[action], "ptr", 0)
    }

    static Connect() {
        if this.trying
            return
        this.lid := false, this.trying := A_TickCount + 15000, this.send := A_TickCount
        if !DllCall("IsWindow", "ptr", this.host) {
            this.host := 0, this.trying += 5000, this.send += 2500
            try Run('"' this.exe '" --startup')
            catch
                return this.trying := 0
        }
        this.Watch(), SetTimer(this.tick, 60), Bar.Refresh()
    }

    static Follow(time := 4000) => (this.until := Max(this.until, A_TickCount + time), SetTimer(this.tick, 60))

    static Watch() {
        if this.lid && A_TickCount > this.asked
            this.lid := false, Bar.Refresh()
        if this.Check()
            Bar.Refresh()
        if this.trying && this.send && this.host && A_TickCount >= this.send
            this.send := 0, this.Do("connection.on")
        if this.trying && A_TickCount > this.trying
            this.trying := 0, Bar.Refresh()
        if this.flash && A_TickCount > this.flash
            this.flash := 0, Bar.Refresh()
        if !this.flash && !this.trying && !this.lid && A_TickCount > this.until
            SetTimer(this.tick, 0)
    }

    static Moved(hwnd) {
        this.Follow()
        if hwnd != this.main && DllCall("GetWindowLong", "ptr", hwnd, "int", -20) & 0x40000
            this.main := hwnd
        if hwnd = this.main
            this.Edges(), SetTimer(ObjBindMethod(this, "Edges"), -60)
    }

    static Edges() {
        if !DllCall("IsWindowVisible", "ptr", this.main)
            return
        DllCall("GetClientRect", "ptr", this.main, "ptr", area := Buffer(16)), wide := NumGet(area, 8, "int"), high := NumGet(area, 12, "int")
        size := Round(DllCall("GetDpiForWindow", "ptr", this.main) / 24), screen := DllCall("GetDC", "ptr", this.main, "ptr"), brush := DllCall("CreateSolidBrush", "uint", 0x40342e, "ptr")
        for top in [0, high - size]
            NumPut("int", 0, "int", top, "int", wide, "int", top + size, area), DllCall("FillRect", "ptr", screen, "ptr", area, "ptr", brush)
        DllCall("DeleteObject", "ptr", brush), DllCall("ReleaseDC", "ptr", this.main, "ptr", screen)
    }
}
