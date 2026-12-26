Pages() {
    list := "
    (
mouse settings|ms-settings:mousetouchpad|cursor speed pointer sensitivity scroll wheel acceleration
mouse pointer settings|ms-settings:easeofaccess-mousepointer|cursor size colour color
mouse properties|main.cpl|cursor pointer scheme precision acceleration
touchpad settings|ms-settings:devices-touchpad|trackpad gestures tap scroll
keyboard settings|ms-settings:easeofaccess-keyboard|sticky keys filter
keyboard repeat|control.exe keyboard|speed delay rate
typing settings|ms-settings:typing|autocorrect spelling suggestions keyboard
pen settings|ms-settings:pen|stylus ink
bluetooth settings|ms-settings:bluetooth|devices pair headphones airpods
printer settings|ms-settings:printers|scanner printing
usb settings|ms-settings:usb|devices
camera settings|ms-settings:camera|webcam
autoplay settings|ms-settings:autoplay|usb drive
display settings|ms-settings:display|screen monitor resolution scale brightness orientation
refresh rate settings|ms-settings:display-advanced|advanced display hz monitor screen
night light settings|ms-settings:nightlight|blue warm screen
hdr settings|ms-settings:display-hdr|colour color display
graphics settings|ms-settings:display-advancedgraphics|gpu performance vrr
sound settings|ms-settings:sound|audio volume speakers microphone output input headphones
volume mixer|ms-settings:apps-volume|sound audio app
sound devices|mmsys.cpl|audio playback recording properties microphone speakers
notification settings|ms-settings:notifications|alerts banners
focus settings|ms-settings:quiethours|do not disturb quiet
power settings|ms-settings:powersleep|battery sleep screen timeout lid energy
power plans|powercfg.cpl|battery options performance lid button
storage settings|ms-settings:storagesense|disk space drive cleanup temporary files
multitasking settings|ms-settings:multitasking|snap windows desktops alt tab
clipboard settings|ms-settings:clipboard|history copy paste
projecting settings|ms-settings:project|cast wireless display screen
troubleshoot settings|ms-settings:troubleshoot|fix problems
recovery settings|ms-settings:recovery|reset pc advanced startup bios
activation settings|ms-settings:activation|product key licence license
about this pc|ms-settings:about|rename specs system info version ram
wifi settings|ms-settings:network-wifi|wi-fi wireless internet network
ethernet settings|ms-settings:network-ethernet|ip dns wired internet
network settings|ms-settings:network-status|internet connection
vpn settings|ms-settings:network-vpn|network
hotspot settings|ms-settings:network-mobilehotspot|mobile share internet
airplane mode settings|ms-settings:network-airplanemode|flight
proxy settings|ms-settings:network-proxy|network
network adapters|ncpa.cpl|connections ethernet wifi ip dns
firewall settings|firewall.cpl|network block allow
background settings|ms-settings:personalization-background|wallpaper desktop picture
colour settings|ms-settings:personalization-colors|color accent dark light mode transparency
theme settings|ms-settings:themes|cursor icons desktop
lock screen settings|ms-settings:lockscreen|wallpaper picture
start menu settings|ms-settings:personalization-start|pinned recent
taskbar settings|ms-settings:taskbar|tray icons
font settings|ms-settings:fonts|install typeface
installed apps|ms-settings:installed-apps|uninstall remove programs features
default apps|ms-settings:defaultapps|browser file types open with
startup apps|ms-settings:startupapps|login boot
optional features|ms-settings:optionalfeatures|add install
windows features|optionalfeatures.exe|turn on off hyper-v wsl sandbox
account settings|ms-settings:yourinfo|user profile picture microsoft
sign in settings|ms-settings:signinoptions|password pin fingerprint face hello passkey
user settings|ms-settings:otherusers|accounts add family
date and time settings|ms-settings:dateandtime|clock timezone zone
language settings|ms-settings:regionlanguage|keyboard layout input
region settings|ms-settings:regionformatting|format country date
game mode settings|ms-settings:gaming-gamemode|gaming performance
game bar settings|ms-settings:gaming-gamebar|gaming controller xbox
capture settings|ms-settings:gaming-gamedvr|recording clips game
text size settings|ms-settings:easeofaccess-display|font bigger accessibility
visual effects settings|ms-settings:easeofaccess-visualeffects|animations transparency scrollbars accessibility
contrast settings|ms-settings:easeofaccess-highcontrast|accessibility theme
caption settings|ms-settings:easeofaccess-closedcaptioning|subtitles accessibility
privacy settings|ms-settings:privacy|permissions
location settings|ms-settings:privacy-location|privacy gps
microphone privacy|ms-settings:privacy-microphone|permissions access
camera privacy|ms-settings:privacy-webcam|permissions access webcam
search settings|ms-settings:search|indexing history
windows update|ms-settings:windowsupdate|check updates
windows update history|ms-settings:windowsupdate-history|installed uninstall
security settings|ms-settings:windowsdefender|virus antivirus defender protection
developer settings|ms-settings:developers|mode sudo
device manager|devmgmt.msc|drivers hardware
disk management|diskmgmt.msc|partition drive format volume
environment variables|rundll32.exe sysdm.cpl,EditEnvironmentVariables|path
system properties|sysdm.cpl|advanced performance restore remote
    )"
    pages := []
    Loop Parse list, "`n", "`r" {
        part := StrSplit(A_LoopField, "|", " `t")
        pages.Push({name: part[1], run: part[2], words: " " part[1] " " part[3], uses: RegRead(Launcher.uses, part[1], 0), page: true})
    }
    return pages
}
