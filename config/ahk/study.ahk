class Study {
    static home := EnvGet("LOCALAPPDATA") "\wm", text := "", ask := (*) => Run("obsidian://focus?vault=obsidian")

    static Start() => (Event.Folder(this.home, () => this.Read() && Bar.Refresh()), this.Read())

    static Read() {
        was := this.text
        try if (text := FileRead(this.home "\study.txt")) ~= "^\S+ \d+ \d+ \d( \d+)*$"
            this.text := text
        return this.text != was
    }

    static Time(min) => min < 60 ? min "m" : min // 60 "h" (Mod(min, 60) ? Format("{:02}m", Mod(min, 60)) : "")

    static More() {
        if RegExMatch(this.text, "^(\S+) \d+ \d+ \d \d+ (\d+)$", &part) && part[1] = FormatTime(, "yyyy-MM-dd") && part[2] > 0
            return [Stats.Pair("streak", part[2] "d")]
        return []
    }

    static Left() => RegExMatch(this.text, "^\S+ \d+ (\d+) \d+ (\d+)", &part) ? Max(0, part[1] // 1000 - Max(part[2] // 1000, DateDiff(A_NowUTC, "19700101", "s"))) : 0

    static Share() {
        part := StrSplit(this.text, " "), left := this.Left()
        return left && part.Length > 4 && part[3] > part[5] ? Max(0.001, 1 - left / (part[3] - part[5]) * 1000) : 0
    }

    static Item() {
        item := Stats.Pair("focus", this.Time(Ceil(this.Left() / 60))), item.click := this.ask
        if StrSplit(this.text, " ")[4]
            item.parts[2][2] := Nord.red
        return item
    }
}
