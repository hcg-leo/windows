class Media {
    static manager := 0, session := 0, task := 0, tries := 0, name := "", artist := "", heard := "", show := "", on := false
    static looks := ObjBindMethod(this, "Look"), asks := ObjBindMethod(this, "Ask"), takes := ObjBindMethod(this, "Take")

    static Start() {
        DllCall("combase\WindowsCreateString", "wstr", kind := "Windows.Media.Control.GlobalSystemMediaTransportControlsSessionManager", "uint", StrLen(kind), "ptr*", &name := 0)
        DllCall("ole32\CLSIDFromString", "wstr", "{2050C4EE-11A0-57DE-AED7-C97C70338245}", "ptr", id := Buffer(16))
        try {
            DllCall("combase\RoGetActivationFactory", "ptr", name, "ptr", id, "ptr*", factory := ComValue(13, 0), "hresult")
            ComCall(6, factory, "ptr*", task := ComValue(13, 0))
            while !this.Ready(task) && A_Index < 100
                Sleep(10)
            ComCall(8, task, "ptr*", manager := ComValue(13, 0)), this.manager := manager
            this.played := Event.Sink("{2BDF1426-D41F-5896-897F-EFC0B0FA7392}", this.looks), this.changed := Event.Sink("{0F2CE2B7-AFA7-5ED0-8CB6-8C40CF9B3A5F}", this.asks)
            ComCall(8, manager, "ptr", Event.Sink("{228BD0ED-1FA2-5E9B-A6EC-42566173103B}", ObjBindMethod(this, "Swap")), "int64*", 0), this.Swap()
        }
        DllCall("combase\WindowsDeleteString", "ptr", name)
    }

    static Swap() {
        ComCall(6, this.manager, "ptr*", session := ComValue(13, 0)), this.session := session.Ptr ? session : 0
        if this.session
            try ComCall(27, session, "ptr", this.played, "int64*", 0), ComCall(29, session, "ptr", this.changed, "int64*", 0)
        this.Look(), this.Ask()
    }

    static Look() {
        state := 0
        if this.session
            try ComCall(9, this.session, "ptr*", info := ComValue(13, 0)), ComCall(7, info, "int*", &state)
        this.on := state = 4
        if !state
            this.name := this.artist := this.show := ""
        Bar.Refresh()
    }

    static Ask() {
        if !this.session
            return
        try ComCall(7, this.session, "ptr*", task := ComValue(13, 0)), this.task := task, this.tries := 100, this.Take()
    }

    static Take() {
        if !this.task
            return
        try {
            if !this.Ready(this.task)
                return this.tries-- && SetTimer(this.takes, -20)
            ComCall(8, this.task, "ptr*", facts := ComValue(13, 0)), this.task := 0
            title := this.Fact(facts, 6), artist := this.Fact(facts, 9)
        } catch
            return
        if title != this.heard
            this.heard := title, this.show := "", SetTimer(this.asks, -2000)
        if film := this.Film()
            this.show := film
        if this.show != ""
            title := this.show, artist := ""
        this.name := StrLower(title), this.artist := artist = "" || InStr(title, artist) ? "" : StrLower(artist), Bar.Refresh()
    }

    static Film() {
        was := DetectHiddenWindows(true), page := WinExist(" " Chr(0x2014) " LibreWolf ahk_class MozillaWindowClass") ? WinGetTitle() : "", DetectHiddenWindows(was)
        return RegExMatch(page, "^(.+) \(\d{4}\) \W LibreWolf$", &film) ? film[1] : ""
    }

    static Press(skip) {
        try ComCall(skip ? 16 : 20, this.session, "ptr*", ComValue(13, 0))
    }

    static Ready(task) => (ComCall(7, ComObjQuery(task, "{00000036-0000-0000-C000-000000000046}"), "int*", &state := 0), state = 1)

    static Fact(facts, number) {
        ComCall(number, facts, "ptr*", &text := 0)
        value := StrGet(DllCall("combase\WindowsGetStringRawBuffer", "ptr", text, "ptr", 0, "ptr"), "UTF-16"), DllCall("combase\WindowsDeleteString", "ptr", text)
        return Trim(value)
    }
}
