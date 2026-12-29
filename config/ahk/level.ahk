class Level {
    static flyout := 0, name := "", was := "", light := "", said := "", until := 0, tick := ObjBindMethod(this, "Watch")

    static Start() {
        this.was := this.Sound(), this.Hook()
        DllCall("ole32\CLSIDFromString", "wstr", "{ADED5E82-B909-4619-9949-F5D71DAC0BCB}", "ptr", kind := Buffer(16))
        DllCall("RegisterPowerSettingNotification", "ptr", A_ScriptHwnd, "ptr", kind, "uint", 0, "ptr")
        OnMessage(DllCall("RegisterWindowMessage", "str", "osd"), ObjBindMethod(this, "Samsung"))
        OnMessage(DllCall("RegisterWindowMessage", "str", "TaskbarCreated"), (*) => SetTimer(ObjBindMethod(this, "Hook"), -2000))
    }

    static Hook() {
        static hook := 0, seen := CallbackCreate((hook, event, hwnd, object, *) => object = 0 && Level.Seen(hwnd), "F", 7)
        DllCall("UnhookWinEvent", "ptr", hook)
        DllCall("GetWindowThreadProcessId", "ptr", Tray(), "uint*", &id := 0)
        hook := id ? DllCall("SetWinEventHook", "uint", 0x8002, "uint", 0x8002, "ptr", 0, "ptr", seen, "uint", id, "uint", 0, "uint", 0, "ptr") : 0
        this.Mute()
    }

    static Seen(hwnd) {
        try if WinGetClass(hwnd) = "XamlExplorerHostIslandWindow" && WinGetExStyle(hwnd) & 0x8000000
            this.flyout := hwnd, this.Mute(), SetTimer(this.tick, 30)
    }

    static Mute() {
        popup := 0
        while popup := DllCall("FindWindowEx", "ptr", 0, "ptr", popup, "str", "XamlExplorerHostIslandWindow", "ptr", 0, "ptr")
            if WinGetExStyle(popup) & 0x8000000
                try WinSetTransparent(0, popup)
    }

    static Key(command) => command >= 8 && command <= 10 && (this.was := this.Sound(), this.Open("vol"))

    static Open(name) => (this.name := name, this.until := A_TickCount + 1800, Bar.Lift(true), Bar.Refresh(), SetTimer(this.tick, 30))

    static Watch() {
        if (now := this.Sound()) != this.was
            this.was := now, this.Open("vol")
        if this.until && A_TickCount > this.until
            this.until := 0, Bar.Lift(false), Bar.Refresh()
        if !this.until && !DllCall("IsWindowVisible", "ptr", this.flyout)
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
            this.Open("light")
    }

    static Samsung(atom, *) {
        static names := Map("KEYBOARDBACKLIGHT", "keys", "PERF_MODE", "mode", "FNLOCK", "fn lock", "TOUCHPAD", "touchpad", "BLOCK_CAM", "camera", "BLOCK_MIC", "mic", "BLOCK_RECORDING", "camera and mic")
        size := DllCall("GlobalGetAtomName", "ushort", atom, "ptr", text := Buffer(200), "int", 100), DllCall("GlobalDeleteAtom", "ushort", atom)
        if !size || !RegExMatch(StrGet(text), "^OSD_(\w+?)_?(\d|ON|OFF)$", &part) || !names.Has(part[1])
            return
        name := names[part[1]], value := part[2]
        this.Say(name, name = "keys" ? [0, 30, 60, 100][value + 1] : name = "mode" ? ["silent", "quiet", "optimised", "fast"][value + 1] : InStr(part[1], "BLOCK") ? (value = "ON" ? "blocked" : "allowed") : StrLower(value))
    }

    static Say(name, said) => (this.said := said, this.Open(name))

    static Value() => this.name = "vol" ? this.was : this.name = "light" ? this.light : this.said

    static Alone() => this.until && this.name ~= "^(vol|light|keys|battery)$"

    static Share() => this.Alone() && RegExMatch(this.Value(), "^\d+", &part) ? Min(part[], 100) / 100 : 0

    static Item() => Stats.Pair(this.name, RegExMatch(value := this.Value(), "^\d+$") ? Format("{:3}", value) : value)
}
