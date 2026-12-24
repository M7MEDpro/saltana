# little helpers for driving the emulator
[ "$("$LOCALAPPDATA/Android/Sdk/platform-tools/adb" get-state 2>/dev/null)" = device ] || { echo "no phone"; exit 1; }
A="$LOCALAPPDATA/Android/Sdk/platform-tools/adb"; export MSYS_NO_PATHCONV=1
pic(){ "$A" exec-out screencap -p > film/out/$1.png; }
tap(){ "$A" shell input tap $1 $2; }
