class Spare {
    static all := [], loading := 0, front := 0, calm := 0, hooks := [], until := 0, quiet := ObjBindMethod(this, "Settle"), fill := ObjBindMethod(this, "Look"), guard := ObjBindMethod(this, "Hold")
    static spy := CallbackCreate((hook, event, hwnd, object, *) => object || (was := DetectHiddenWindows(true), Spare.Seen(event, hwnd), DetectHiddenWindows(was)), "F", 7)

    static Start() {
        was := DetectHiddenWindows(true)
        for hwnd in WinGetList()
            if DllCall("GetProp", "ptr", hwnd, "str", "spare", "ptr")
                DllCall("PostMessage", "ptr", hwnd, "uint", 0x10, "ptr", 0, "ptr", 0)
        DetectHiddenWindows(was)
        for name in Spares()
            this.all.Push(Map(
                "librewolf", {exe: "librewolf.exe", kind: "MozillaWindowClass", many: true, run: '"' A_ProgramFiles '\LibreWolf\librewolf.exe"', title: "LibreWolf"},
                "obsidian", {exe: "Obsidian.exe", kind: "Chrome_WidgetWin_1", many: false, run: A_Programs "\Obsidian.lnk"})[name])
        for app in this.all
            app.hwnd := app.after := app.first := 0, app.want := app.used := false, app.hooks := []
        OnExit((*) => this.Clear())
        this.Wake()
    }

    static Wake() => (this.until := A_TickCount + 10000, SetTimer(this.fill, 500))

    static Look() {
        for app in this.all
            if !app.used && WinExist("ahk_class " app.kind " ahk_exe " app.exe)
                app.used := true
        busy := this.loading || A_TimeIdle < 1500, left := A_TickCount < this.until
        for app in this.all {
            if !app.used || DllCall("IsWindow", "ptr", app.hwnd)
                continue
            if app.hwnd
                this.Forget(app)
            if !app.many && ProcessExist(app.exe)
                continue
            left := true
            if !busy && A_TickCount >= app.after && ((state := Mood()) < 2 || state > 4)
                return this.Load(app)
        }
        if !left
            SetTimer(this.fill, 0)
    }

    static Load(app) {
        this.loading := app, this.front := DllCall("GetForegroundWindow", "ptr"), app.want := false, app.first := 0, app.after := A_TickCount + 1500
        this.hooks := this.Hook([3, 0x8000, 0x8002, 0x800C]), SetTimer(this.quiet, -30000), this.calm := A_TickCount + 30000, SetTimer(this.guard, 20)
        try Run(app.run, A_Desktop, "Hide")
        catch
            this.Settle()
    }

    static Hook(events, hwnd := 0) {
        list := [], id := 0, thread := hwnd ? DllCall("GetWindowThreadProcessId", "ptr", hwnd, "uint*", &id, "uint") : 0
        for event in events
            list.Push(DllCall("SetWinEventHook", "uint", event, "uint", event, "ptr", 0, "ptr", this.spy, "uint", id, "uint", thread, "uint", 2, "ptr"))
        return list
    }

    static Unhook(list) {
        for hook in list
            DllCall("UnhookWinEvent", "ptr", hook)
        return []
    }

    static Seen(event, hwnd) {
        if app := this.loading {
            try if !app.hwnd && (event = 0x8000 || event = 0x8002) && WinGetClass(hwnd) = app.kind && WinGetProcessName(hwnd) = app.exe && WinGetStyle(hwnd) & 0xC00000 && !DllCall("GetWindow", "ptr", hwnd, "uint", 4, "ptr") && (event = 0x8000 || !app.many) {
                app.hwnd := hwnd, DllCall("SetProp", "ptr", hwnd, "str", "spare", "ptr", 1), WinSetTransparent(0, hwnd)
            }
            if hwnd = app.hwnd {
                SetTimer(this.quiet, app.want ? -200 : -2500)
                if event = 0x8002
                    DllCall("ShowWindowAsync", "ptr", hwnd, "int", 0)
                else if event = 3
                    this.Back()
                return
            }
            if event = 0x8000 && this.Again(app, hwnd)
                app.want := true, app.hwnd && SetTimer(this.quiet, -200)
        }
        if event = 3 {
            for app in this.all
                if hwnd = app.hwnd
                    return app.many ? SetTimer(ObjBindMethod(this, "Show", app), -1) : this.Back()
            return DllCall("IsWindowVisible", "ptr", hwnd) ? this.front := hwnd : this.loading && this.Back()
        }
        for app in this.all
            if app != this.loading && (hwnd = app.hwnd ? event != 0x800C || this.Used(app) : event = 0x8000 && this.Again(app, hwnd))
                return SetTimer(ObjBindMethod(this, "Show", app), -1)
    }

    static Again(app, hwnd) {
        try if !app.many && WinGetClass(hwnd) = "Chrome_MessageWindow" && WinGetProcessName(hwnd) = app.exe {
            id := WinGetPID(hwnd), app.first := app.hwnd ? WinGetPID(app.hwnd) : app.first || id
            return id != app.first && ProcessGetParent(id) != app.first
        }
        return false
    }

    static Hold() {
        if !this.loading && A_TickCount > this.calm
            return SetTimer(this.guard, 0)
        now := DllCall("GetForegroundWindow", "ptr")
        for app in this.all
            if now && now = app.hwnd && (app = this.loading || !app.many)
                return this.Back()
    }

    static Back() => DllCall("IsWindowVisible", "ptr", Launcher.canvas.hwnd) ? Launcher.Front() : DllCall("IsWindowVisible", "ptr", this.front) && Focus(this.front) || FocusTop()

    static Used(app) {
        DetectHiddenWindows true
        try return app.HasProp("title") && WinGetTitle(app.hwnd) != app.title
        return false
    }

    static Settle() {
        DetectHiddenWindows true
        SetTimer(this.quiet, 0), this.hooks := this.Unhook(this.hooks)
        if !app := this.loading
            return
        this.loading := 0
        if !DllCall("IsWindow", "ptr", app.hwnd)
            return (this.Forget(app), app.after := A_TickCount + 60000)
        if app.want || this.Used(app) || DllCall("IsWindowVisible", "ptr", app.hwnd)
            return this.Show(app)
        app.hooks := this.Hook(app.many ? [3, 0x8002, 0x800C] : [0x8002], app.hwnd)
        if !app.many
            app.hooks.Push(this.Hook([3, 0x8000])*)
    }

    static Give(number) {
        app := this.all[number]
        if this.loading = app && !app.hwnd
            return app.want := true
        if !DllCall("IsWindow", "ptr", app.hwnd)
            return false
        SetTimer(ObjBindMethod(this, "Show", app), -1)
        return true
    }

    static Show(app) {
        DetectHiddenWindows true
        if !hwnd := app.hwnd
            return
        early := this.loading = app, this.Forget(app), app.after := A_TickCount + 1000
        if early
            this.Settle()
        DllCall("RemoveProp", "ptr", hwnd, "str", "spare")
        try WinSetTransparent("Off", hwnd)
        DllCall("ShowWindow", "ptr", hwnd, "int", 5)
        try Focus(hwnd)
        for wait in [1, 40, 150, 400]
            SetTimer(ObjBindMethod(this, "Type", hwnd), -wait)
        if early
            SetTimer(() => DllCall("IsWindowVisible", "ptr", hwnd) || DllCall("ShowWindow", "ptr", hwnd, "int", 5), -300)
    }

    static Type(hwnd) {
        if DllCall("GetForegroundWindow", "ptr") != hwnd
            return
        thread := DllCall("GetWindowThreadProcessId", "ptr", hwnd, "ptr", 0, "uint"), mine := DllCall("GetCurrentThreadId", "uint")
        NumPut("uint", 72, info := Buffer(72, 0))
        if !DllCall("GetGUIThreadInfo", "uint", thread, "ptr", info) || NumGet(info, 16, "ptr")
            return
        DllCall("AttachThreadInput", "uint", mine, "uint", thread, "int", 1)
        DllCall("SetFocus", "ptr", hwnd)
        DllCall("AttachThreadInput", "uint", mine, "uint", thread, "int", 0)
    }

    static Forget(app) => (app.hwnd := 0, app.want := false, app.hooks := this.Unhook(app.hooks), this.Wake())

    static Drop(app) {
        if this.loading = app
            return
        if app.hwnd
            DllCall("PostMessage", "ptr", app.hwnd, "uint", 0x10, "ptr", 0, "ptr", 0)
        this.Forget(app)
    }

    static Clear() {
        this.loading := 0
        for app in this.all
            this.Drop(app)
    }
}
