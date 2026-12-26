# little helpers for driving the emulator
[ "$("$LOCALAPPDATA/Android/Sdk/platform-tools/adb" get-state 2>/dev/null)" = device ] || { echo "no phone"; exit 1; }
A="$LOCALAPPDATA/Android/Sdk/platform-tools/adb"; export MSYS_NO_PATHCONV=1
pic(){ "$A" exec-out screencap -p > film/out/$1.png; }
tap(){ "$A" shell input tap $1 $2; }
playing(){ "$A" shell dumpsys audio | grep -a AudioPlaybackConfiguration | grep -ac state:started; }
see(){ "$A" shell uiautomator dump /sdcard/u.xml >/dev/null 2>&1; "$A" shell cat /sdcard/u.xml | grep -aoE '(content-desc|text)="[^"]{1,80}"[^>]*bounds="[^"]*"' | sed -E 's/(content-desc|text)="([^"]*)".*bounds=/\2 /'; }
# taps whatever is called $1
on(){ local b; b=$(see | grep -aF -m1 -- "$1" | grep -oE '\[[0-9]+,[0-9]+\]\[[0-9]+,[0-9]+\]$' | grep -oE '[0-9]+' | tr '\n' ' '); [ -z "$b" ] && { echo "no $1"; return 1; }; set -- $b; tap $(( ($1+$3)/2 )) $(( ($2+$4)/2 )); }
