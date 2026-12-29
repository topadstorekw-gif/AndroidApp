#!/bin/bash
# Xcode Cloud يشغّله لحاله بعد تنزيل الكود: يحمّل Flutter ويجهّز المشروع قبل البناء.
# المكتبات بـ Swift Package Manager (لا Podfile). نسخة Flutter نفس .github/workflows/testflight.yml
# كل خطوة لها وقت محدد وتنعاد لحالها إذا علّقت أو فشلت (بناء 8 و9 علّقا هنا 15 دقيقة بصمت فألغتهما أبل).
# الاختبار بدون أبل: bash test/ci_post_clone_test.sh
set -eu
export GIT_TERMINAL_PROMPT=0 FLUTTER_SUPPRESS_ANALYTICS=true
FLUTTER="$HOME/flutter"
TRIES=3
UNIT="${CI_STEP_UNIT:-60}"   # ثواني الدقيقة (الاختبار يصغّرها)
START=$(date +%s)

say() { echo "[$(( $(date +%s) - START ))s] $*"; }

# step <الدقائق> <الاسم> <الأمر…>
step() {
  mins=$1; name=$2; shift 2
  try=1
  while [ "$try" -le "$TRIES" ]; do
    say "START $name (try $try/$TRIES, limit ${mins}m)"
    # مجموعة عمليات مستقلة حتى يتوقف الأمر وكل ما شغّله (set -m يحتاج bash، فلا ترجع الملف إلى sh)
    set -m
    "$@" </dev/null &
    pid=$!
    set +m
    began=$(date +%s); beat=$began; late=0
    while kill -0 "$pid" 2>/dev/null; do
      sleep 1
      now=$(date +%s)
      if [ $((now - began)) -ge $((mins * UNIT)) ]; then
        late=1
        say "STUCK $name: running processes:"
        ps -A -o pgid=,etime=,command= | awk -v g="$pid" '$1 == g' | cut -c1-200 || true
        kill -TERM -- "-$pid" 2>/dev/null || true
        sleep 2
        kill -KILL -- "-$pid" "$pid" 2>/dev/null || true
        break
      fi
      # سطر كل نصف دقيقة: أبل تلغي البناء إذا سكت السجل
      if [ $((now - beat)) -ge $((UNIT / 2)) ]; then beat=$now; say "... $name still running"; fi
    done
    code=0
    wait "$pid" 2>/dev/null || code=$?
    if [ "$late" = 0 ] && [ "$code" = 0 ]; then say "DONE $name"; return 0; fi
    [ "$late" = 1 ] && say "TIMEOUT $name" || say "FAILED $name (exit $code)"
    rm -rf "$FLUTTER/bin/cache/.upgrade_lock" "$FLUTTER/bin/cache/lockfile"   # قفل بقي من أمر أوقفناه
    try=$((try + 1))
    [ "$try" -le "$TRIES" ] && sleep $((UNIT / 6))
  done
  say "GIVE UP: $name failed $TRIES times"
  exit 1
}

get_flutter() {
  rm -rf "$FLUTTER"   # تنزيل ناقص من محاولة سابقة
  git clone --depth 1 -b 3.50.1 https://github.com/flutter/flutter.git "$FLUTTER"
}

step 5 "1 download Flutter" get_flutter
export PATH="$FLUTTER/bin:$PATH"
cd "$CI_PRIMARY_REPOSITORY_PATH"
step 5 "2 prepare Flutter tool" flutter --version
step 6 "3 download iOS files" flutter precache --ios
step 5 "4 download packages" flutter pub get
step 8 "5 configure iOS project" flutter build ios --release --config-only
if [ ! -d ios/Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage ]; then
  say "GIVE UP: plugin package was not generated"
  exit 1
fi
say "READY"
