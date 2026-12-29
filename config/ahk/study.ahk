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

    static Item() {
        part := StrSplit(this.text || "- 0 0 0", " ")
        min := part[1] = FormatTime(, "yyyy-MM-dd") ? Integer(part[2]) : 0, on := part[3] / 1000 > DateDiff(A_NowUTC, "19700101", "s")
        if !min && !on
            return 0
        return Cell(this.Time(min), !on ? Nord.soft : part[4] ? Nord.red : Nord.frost, this.ask)
    }
}
