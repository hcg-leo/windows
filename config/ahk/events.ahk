class Event {
    static acts := Map(), kept := []

    static __New() {
        this.code := Buffer(64, 0), post := DllCall("GetProcAddress", "ptr", DllCall("GetModuleHandle", "str", "user32", "ptr"), "astr", "PostMessageW", "ptr"), at := 0
        for part in [[3, 0xC88949], [2, 0xB948], [8, A_ScriptHwnd], [1, 0xBA], [4, 0x8003], [3, 0xC93145], [2, 0xB848], [8, post], [2, 0xE0FF]]
            NumPut("int64", part[2], this.code, at), at += part[1]
        DllCall("VirtualProtect", "ptr", this.code, "ptr", 64, "uint", 0x40, "uint*", 0)
        OnMessage(0x8003, (id, *) => (act := this.acts[id], act()), 5)
    }

    static Wait(handle, act) {
        this.acts[handle] := act
        DllCall("RegisterWaitForSingleObject", "ptr*", 0, "ptr", handle, "ptr", this.code, "ptr", handle, "uint", 0xFFFFFFFF, "uint", 0)
    }

    static Key(path, act) {
        DllCall("advapi32\RegOpenKeyEx", "ptr", 0x80000001, "str", path, "uint", 0, "uint", 0x10, "ptr*", &key := 0)
        handle := DllCall("CreateEvent", "ptr", 0, "int", false, "int", false, "ptr", 0, "ptr")
        arm := () => DllCall("advapi32\RegNotifyChangeKeyValue", "ptr", key, "int", false, "uint", 0x10000004, "ptr", handle, "int", true)
        this.Wait(handle, () => (arm(), act())), arm()
    }

    static Folder(path, act) {
        DirCreate(path), handle := DllCall("FindFirstChangeNotification", "str", path, "int", false, "uint", 0x11, "ptr")
        this.Wait(handle, () => (DllCall("FindNextChangeNotification", "ptr", handle), act()))
    }

    static Sink(kind, act) {
        DllCall("ole32\CLSIDFromString", "wstr", kind, "ptr", id := Buffer(16)), self := Buffer(40), one := CallbackCreate((*) => 1, "F", 1)
        NumPut("ptr", self.Ptr + 8, "ptr", CallbackCreate(Ask, "F", 3), "ptr", one, "ptr", one, "ptr", CallbackCreate((*) => (SetTimer(act, -1), 0), "F", 3), self)
        this.kept.Push(self)
        return self

        Ask(me, want, out) {
            same := DllCall("ntdll\RtlCompareMemory", "ptr", want, "ptr", id, "uptr", 16, "uptr") = 16 || !NumGet(want, "int64") && NumGet(want, 8, "int64") = 0x46000000000000C0
            NumPut("ptr", same ? me : 0, out)
            return same ? 0 : 0x80004002
        }
    }

    static Network(act) {
        static list := 0, point := 0
        list := ComObject("{DCB00C01-570F-4A9B-8D69-199FDBA5723B}", "{00000000-0000-0000-C000-000000000046}")
        DllCall("ole32\CLSIDFromString", "wstr", id := "{DCB00001-570F-4A9B-8D69-199FDBA5723B}", "ptr", kind := Buffer(16))
        ComCall(4, ComObjQuery(list, "{B196B284-BAB4-101A-B69C-00AA00341D07}"), "ptr", kind, "ptr*", point := ComValue(13, 0))
        ComCall(5, point, "ptr", this.Sink(id, act), "uint*", 0)
    }
}
