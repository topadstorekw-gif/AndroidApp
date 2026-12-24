#!/usr/bin/env bash
# يفتح التطبيق على أندرويد بدون خدمات قوقل (مثل أجهزة هواوي) ويصوّر الشاشات ويتأكد أنه لم يتوقف
set -u
PKG=com.topadstore.app; ACT=$PKG/com.topadstore.topad.MainActivity; OUT=check; mkdir -p "$OUT"
shot() { adb exec-out screencap -p > "$OUT/$1.png"; }
open() { adb shell am start -a android.intent.action.VIEW -d "$2" -n "$ACT" >/dev/null; sleep "${3:-14}"; shot "$1"; }
adb shell wm size 1080x1920; adb shell wm density 400
adb shell settings put global sysui_demo_allowed 1
for d in "enter" "clock -e hhmm 1000" "battery -e level 100 -e plugged false" "network -e wifi show -e level 4 -e fully true" "network -e mobile hide" "notifications -e visible false"; do
  adb shell am broadcast -a com.android.systemui.demo -e command $d >/dev/null; done
echo "google packages: $(adb shell pm list packages | grep -cE 'com.google.android.gms|com.android.vending')" | tee "$OUT/report.txt"
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -c
adb shell am start -W -n "$ACT" | tee -a "$OUT/report.txt"; sleep 40; shot 1-home
adb shell input swipe 540 1500 540 500 500; sleep 6; shot 2-home-more
open 3-product "https://topadstore.com/p/redmagic-12-pro" 16
open 4-category "https://topadstore.com/c/$CATEGORY" 14
open 5-deals "https://www.topadstore.com/deals" 14
{ echo "pid: $(adb shell pidof $PKG)"; echo "focus: $(adb shell dumpsys window | grep -m1 mCurrentFocus)"
  echo "crashes: $(adb logcat -d -b crash | grep -c "$PKG")"; } | tee -a "$OUT/report.txt"
adb logcat -d | grep -E "AndroidRuntime|FirebaseMessaging|GooglePlayServices|GoogleApi|flutter *:|ANR in" | tail -60 > "$OUT/log.txt"
[ -n "$(adb shell pidof $PKG)" ] && [ "$(adb logcat -d -b crash | grep -c "$PKG")" = 0 ]
