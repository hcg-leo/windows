using System;
using System.Runtime.InteropServices;

static class Osd {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int RegisterWindowMessage(string name);
    [DllImport("user32.dll")] static extern bool PostMessage(IntPtr window, int message, IntPtr wide, IntPtr data);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern ushort GlobalAddAtom(string text);

    static void Main(string[] args) {
        if (args.Length > 1) PostMessage((IntPtr)0xffff, RegisterWindowMessage("osd"), (IntPtr)GlobalAddAtom(args[1]), IntPtr.Zero);
    }
}
