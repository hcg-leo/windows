class Nord {
    static bg := 0x2e3440, line := 0x3b4252, press := 0x434c5e, faint := 0x7b88a1
    static edge := 0x4c566a, text := 0xd8dee9, bright := 0xeceff4, frost := 0x88c0d0, red := 0xbf616a
}

Px(size) => Round(size * A_ScreenDPI / 115.2)

Cell(text, ink, click := "", back := "") => {x: 0, y: 0, w: 0, h: 0, pad: 0, align: 1, text: String(text), ink: ink, click: click, back: back, roman: 0}

Label(name, value, click, ink := Nord.text) => (item := Cell(name " " value, ink, click), item.parts := [[name " ", Nord.faint], [String(value), ink]], item)

class Canvas {
    static all := Map()
    items := [], hover := 0, mouse := -1, shown := "", edge := 0, flat := false

    static __New() {
        for number, name in Map(0x0F, "Paint", 0x14, "Keep", 0x21, "Still", 0x200, "Move", 0x2A3, "Leave", 0x201, "Click", 0x203, "Click", 0x204, "Other", 0x206, "Other", 0x207, "Click", 0x209, "Click")
            OnMessage(number, ObjBindMethod(this, "Message", name), 5)
    }

    static Message(name, wide, long, number, hwnd) {
        if this.all.Has(hwnd)
            return this.all[hwnd].%name%(wide, long, number)
    }

    __New(w, h, options := "") {
        this.gui := Gui("-Caption +ToolWindow +AlwaysOnTop -DPIScale +0x02000000 " options)
        this.gui.BackColor := Format("{:06x}", Nord.bg)
        this.hwnd := this.gui.Hwnd, this.passive := InStr(options, "E0x08000000")
        font := this.plain := this.Font("Geist Mono", 13.2), this.roman := this.Font("Xanh Mono", 17, 700, true)
        this.page := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        DllCall("SelectObject", "ptr", this.page, "ptr", font), DllCall("SetBkMode", "ptr", this.page, "int", 1)
        this.brush := DllCall("GetStockObject", "int", 18, "ptr")
        DllCall("GetTextExtentPoint32", "ptr", this.page, "str", "0000000000", "int", 10, "ptr", size := Buffer(8))
        this.tall := NumGet(size, 4, "int")
        this.Size(w, h)
        Canvas.all[this.hwnd] := this
    }

    Font(name, size, weight := 400, slant := false) => DllCall("CreateFont", "int", -Px(size), "int", 0, "int", 0, "int", 0, "int", weight, "uint", slant, "uint", 0, "uint", 0, "uint", 1, "uint", 0, "uint", 0, "uint", 5, "uint", 0, "str", name, "ptr")

    Size(w, h) {
        screen := DllCall("GetDC", "ptr", 0, "ptr"), bitmap := DllCall("CreateCompatibleBitmap", "ptr", screen, "int", w, "int", h, "ptr")
        DllCall("ReleaseDC", "ptr", 0, "ptr", screen)
        DllCall("DeleteObject", "ptr", DllCall("SelectObject", "ptr", this.page, "ptr", bitmap, "ptr"))
        this.w := w, this.h := h, this.shown := "new"
    }

    Width(text, font := this.plain) => (DllCall("SelectObject", "ptr", this.page, "ptr", font), DllCall("GetTextExtentPoint32", "ptr", this.page, "str", text, "int", StrLen(text), "ptr", size := Buffer(8)), DllCall("SelectObject", "ptr", this.page, "ptr", this.plain), NumGet(size, "int"))

    Set(items) {
        look := ""
        for item in items
            look .= item.x "," item.y "," item.w "," item.text "," item.ink "," item.back "`n"
        this.items := items, hover := this.At(this.mouse)
        if look != this.shown || hover != this.hover
            this.shown := look, this.hover := hover, this.Draw()
    }

    Draw() {
        this.Fill(0, 0, this.w, this.h, this.edge || Nord.bg)
        if this.edge
            this.Fill(1, 1, this.w - 2, this.h - 2, Nord.bg)
        for index, item in this.items
            this.Put(index, item)
        this.Show(0, 0, this.w, this.h)
    }

    Put(index, item) {
        lit := index = this.hover && item.back = "", back := lit && !this.flat ? Nord.line : item.back, ink := lit && this.flat ? Nord.bright : ""
        if back != ""
            this.Fill(item.x, item.y, item.w, item.h, back)
        if item.HasOwnProp("parts")
            return this.Parts(item, ink)
        if item.roman
            DllCall("SelectObject", "ptr", this.page, "ptr", this.roman)
        DllCall("SetTextColor", "ptr", this.page, "uint", this.Ink(ink || item.ink))
        DllCall("DrawText", "ptr", this.page, "str", item.text, "int", -1, "ptr", this.Area(item.x + item.pad, item.y, item.w - 2 * item.pad, item.h), "uint", (item.roman ? 0x924 : 0x8824) | item.align)
        if item.roman
            DllCall("SelectObject", "ptr", this.page, "ptr", this.plain)
    }

    Parts(item, ink := "") {
        x := item.x + (item.w - this.Width(item.text)) / 2
        for part in item.parts {
            DllCall("SetTextColor", "ptr", this.page, "uint", this.Ink(ink || part[2]))
            DllCall("DrawText", "ptr", this.page, "str", part[1], "int", -1, "ptr", this.Area(Round(x), item.y, item.w, item.h), "uint", 0x824)
            x += this.Width(part[1])
        }
    }

    Show(x, y, w, h) {
        screen := DllCall("GetDC", "ptr", this.hwnd, "ptr"), this.Copy(screen, x, y, w, h), DllCall("ReleaseDC", "ptr", this.hwnd, "ptr", screen)
    }

    Copy(screen, x, y, w, h) => DllCall("BitBlt", "ptr", screen, "int", x, "int", y, "int", w, "int", h, "ptr", this.page, "int", x, "int", y, "uint", 0xCC0020)

    Fill(x, y, w, h, colour) => (DllCall("SetDCBrushColor", "ptr", this.page, "uint", this.Ink(colour)), DllCall("FillRect", "ptr", this.page, "ptr", this.Area(x, y, w, h), "ptr", this.brush))

    Area(x, y, w, h) => (NumPut("int", x, "int", y, "int", x + w, "int", y + h, area := Buffer(16)), area)

    Ink(colour) => (colour & 0xff) << 16 | colour & 0xff00 | colour >> 16

    At(mouse) {
        x := mouse << 48 >> 48, y := mouse << 32 >> 48
        for index, item in this.items
            if item.click && x >= item.x && x < item.x + item.w && y >= item.y && y < item.y + item.h
                return index
        return 0
    }

    Paint(*) {
        this.Copy(DllCall("BeginPaint", "ptr", this.hwnd, "ptr", paint := Buffer(72), "ptr"), 0, 0, this.w, this.h)
        DllCall("EndPaint", "ptr", this.hwnd, "ptr", paint)
        return 0
    }

    Keep(*) => 1

    Still(*) => this.passive ? 3 : ""

    Move(wide, long, *) {
        this.mouse := long
        if (hover := this.At(long)) = this.hover
            return
        this.hover := hover, this.Draw()
        NumPut("uint", 24, "uint", 2, "ptr", this.hwnd, "uint", 0, track := Buffer(24, 0))
        DllCall("TrackMouseEvent", "ptr", track)
    }

    Leave(*) => (this.mouse := -1, this.hover := 0, this.Draw())

    Click(wide, long, number) {
        if index := this.At(long)
            action := this.items[index].click, action(number > 0x206)
        return 0
    }

    Other(wide, long, *) {
        if (index := this.At(long)) && this.items[index].HasOwnProp("other")
            action := this.items[index].other, action()
        return 0
    }
}
