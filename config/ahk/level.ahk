class Level {
    static wide := Px(280), tall := Px(36), flyout := 0, name := "vol", was := "", light := "", until := 0, tick := ObjBindMethod(this, "Watch")

    static Start() {
        this.canvas := Canvas(this.wide, this.tall, "+E0x08000000"), this.canvas.edge := Nord.edge
        this.was := this.Sound(), this.Hook()
        DllCall("ole32\CLSIDFromString", "wstr", "{ADED5E82-B909-4619-9949-F5D71DAC0BCB}", "ptr", kind := Buffer(16))
        DllCall("RegisterPowerSettingNotification", "ptr", A_ScriptHwnd, "ptr", kind, "uint", 0, "ptr")
        OnMessage(DllCall("RegisterWindowMessage", "str", "TaskbarCreated"), (*) => SetTimer(ObjBindMethod(this, "Hook"), -2000))
    }

    static Hook() {
        static hook := 0, seen := CallbackCreate((hook, event, hwnd, object, *) => object = 0 && Level.Seen(hwnd), "F", 7)
        DllCall("UnhookWinEvent", "ptr", hook)
        DllCall("GetWindowThreadProcessId", "ptr", Tray(), "uint*", &id := 0)
        hook := id ? DllCall("SetWinEventHook", "uint", 0x8002, "uint", 0x8002, "ptr", 0, "ptr", seen, "uint", id, "uint", 0, "uint", 0, "ptr") : 0
    }

    static Seen(hwnd) {
        try if WinGetClass(hwnd) = "XamlExplorerHostIslandWindow" && WinGetExStyle(hwnd) & 0x8000000
            this.flyout := hwnd, Bar.Mute(), SetTimer(this.tick, 30)
    }

    static Key(command) => command >= 8 && command <= 10 && (this.Open("vol"), SetTimer(this.tick, 30))

    static Open(name) => (this.name := name, this.until := A_TickCount + 1800)

    static Settle() => this.until || DllCall("IsWindowVisible", "ptr", this.flyout) || this.was := this.Sound()

    static Watch() {
        if (now := this.Sound()) != this.was
            this.was := now, this.Open("vol")
        if A_TickCount < this.until
            return this.Fill()
        if this.until
            this.until := 0, this.canvas.gui.Hide()
        if !DllCall("IsWindowVisible", "ptr", this.flyout)
            SetTimer(this.tick, 0)
    }

    static Sound() {
        try return SoundGetMute() ? "mute" : Round(SoundGetVolume())
        return "none"
    }

    static Power(kind, data) {
        if kind != 0x8013 || NumGet(data, "uint") != 0xADED5E82
            return
        was := this.light, this.light := NumGet(data, 20, "uint")
        if was != "" && was != this.light
            this.Open("light"), SetTimer(this.tick, 30)
    }

    static Fill() {
        value := this.name = "vol" ? this.was : this.light, pad := Px(12), label := this.canvas.Width("light") + pad, number := this.canvas.Width("mute") + pad
        track := this.wide - 2 * pad - label - number, full := IsNumber(value) ? Round(track * value / 100) : 0, row := []
        Put(item, x, w, h, align := 0) => (item.x := x, item.y := (this.tall - h) // 2, item.w := w, item.h := h, item.align := align, w > 0 && row.Push(item))
        Put(Cell(this.name, Nord.faint), pad, label, this.tall - 2)
        Put(Cell("", Nord.text,, Nord.edge), pad + label, track, Px(4))
        Put(Cell("", Nord.text,, Nord.frost), pad + label, full, Px(4))
        Put(Cell(value, IsNumber(value) ? Nord.bright : Nord.faint), this.wide - pad - number, number, this.tall - 2, 2)
        this.canvas.Set(row)
        if !DllCall("IsWindowVisible", "ptr", this.canvas.hwnd)
            this.canvas.gui.Show(Format("NA x{} y{} w{} h{}", (A_ScreenWidth - this.wide) // 2, A_ScreenHeight - this.tall - Px(60), this.wide, this.tall))
    }
}
