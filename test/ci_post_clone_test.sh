#!/bin/bash
# يجرّب ios/ci_scripts/ci_post_clone.sh بأوامر وهمية (بدون شبكة ولا أبل): نجاح، تعليق ثم نجاح، فشل ثم نجاح، تعليق دائم.
# التشغيل: bash test/ci_post_clone_test.sh
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/ios/ci_scripts/ci_post_clone.sh"
T=$(mktemp -d)
mkdir -p "$T/bin"
cat > "$T/bin/fake" <<'F'
#!/bin/sh
# $FAKE = "<جزء من الأمر>:<hang|fail>:<كم مرة>"
line="$(basename "$0") $*"; echo "$line" >> "$LOG"
want=${FAKE%%:*}; rest=${FAKE#*:}; how=${rest%%:*}; times=${rest##*:}
case "$line" in *"$want"*)
  n=$(cat "$LOG.n" 2>/dev/null || echo 0)
  if [ "$n" -lt "$times" ]; then echo $((n + 1)) > "$LOG.n"
    [ "$how" = fail ] && exit 7
    [ "$how" = hang ] && { sleep 987 & echo $! >> "$LOG.kids"; wait; }
  fi;;
esac
case "$line" in
  "git clone"*) for d; do :; done; [ -e "$d" ] && exit 9; mkdir -p "$d/bin"; cp "$0" "$d/bin/flutter";;
  *config-only*) mkdir -p ios/Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage;;
esac
exit 0
F
chmod +x "$T/bin/fake"; cp "$T/bin/fake" "$T/bin/git"
check() { # الاسم، FAKE، كود الخروج، نص لازم يظهر، عدد أوامر
  d=$(mktemp -d "$T/XXXXXX"); mkdir -p "$d/home" "$d/repo"
  code=0
  HOME="$d/home" CI_PRIMARY_REPOSITORY_PATH="$d/repo" CI_STEP_UNIT=1 LOG="$d/log" FAKE="$2" PATH="$T/bin:$PATH" "$SCRIPT" > "$d/out" 2>&1 || code=$?
  left=0; for k in $(cat "$d/log.kids" 2>/dev/null); do kill -0 "$k" 2>/dev/null && left=$((left + 1)); done
  if [ "$code" = "$3" ] && grep -q "$4" "$d/out" && [ "$(wc -l < "$d/log" | tr -d ' ')" = "$5" ] && [ "$left" = 0 ]; then echo "ok   $1"
  else echo "FAIL $1 (exit $code, commands $(wc -l < "$d/log"), left $left)"; cat "$d/out"; touch "$T/bad"; fi
}
check success "none:fail:0" 0 "READY" 5 &
check clone_hangs_once "git clone:hang:1" 0 "TIMEOUT 1 download Flutter" 6 &
check precache_fails_twice "precache:fail:2" 0 "FAILED 3 download iOS files (exit 7)" 7 &
check config_hangs_once "config-only:hang:1" 0 "TIMEOUT 5 configure" 6 &
check pub_hangs_always "pub get:hang:9" 1 "GIVE UP: 4 download packages failed 3 times" 6 &
wait
[ ! -e "$T/bad" ]; code=$?
rm -rf "$T"
exit $code
