#!/bin/bash
# shellcheck disable=SC2016
set -euo pipefail

root=$(realpath "$(dirname "$0")/..")
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
export HOME="$scratch/home" XDG_STATE_HOME="$scratch/state" XDG_CONFIG_HOME="$scratch/config"
export POMODORO_TEST_LOG="$scratch/events"
export PATH="$scratch:$PATH"
mkdir -p "$XDG_CONFIG_HOME/omarchy-pomodoro"

printf '%s\n' '#!/bin/bash' 'printf "schedule %s\n" "$*" >> "$POMODORO_TEST_LOG"' \
  '[[ ! -v POMODORO_FAIL_SCHEDULE ]]' > "$scratch/systemd-run"
printf '%s\n' '#!/bin/bash' 'printf "cancel %s\n" "$*" >> "$POMODORO_TEST_LOG"' > "$scratch/systemctl"
printf '%s\n' '#!/bin/bash' 'printf "notice %s\n" "$*" >> "$POMODORO_TEST_LOG"' > "$scratch/notify-send"
printf '%s\n' '#!/bin/bash' 'printf "sound %s\n" "$*" >> "$POMODORO_TEST_LOG"' > "$scratch/canberra-gtk-play"
chmod +x "$scratch"/{systemd-run,systemctl,notify-send,canberra-gtk-play}

timer() {
  local now=$1
  shift
  OMARCHY_POMODORO_NOW=$now "$root/omarchy-pomodoro" "$@"
}
expect() { timer "$1" status --json | jq -e "$2" >/dev/null; }
token() { awk '{print $7}' "$XDG_STATE_HOME/omarchy-pomodoro/state"; }
assert_log() { grep -F -- "$1" "$POMODORO_TEST_LOG" >/dev/null; }
count() { awk -v entry="$1" '$1 == entry { count++ } END { print count+0 }' "$POMODORO_TEST_LOG"; }

expect 100 '.text == "Focus 25:00" and .class == ["work", "ready"] and .percentage == 0'
[[ -f $XDG_STATE_HOME/omarchy-pomodoro/state ]]
[[ $(timer 100 status) == 'Focus 25:00 (Ready)' ]]
if POMODORO_FAIL_SCHEDULE=1 timer 100 start 2>"$scratch/error"; then
  echo 'expected scheduling failure' >&2
  exit 1
fi
expect 100 '.mode == "ready"'
timer 100 start
original=$(token)
assert_log "--unit=omarchy-pomodoro-$original --on-calendar=@1600 --timer-property=AccuracySec=1s --timer-property=RemainAfterElapse=no"
timer 102 start
[[ $(token) == "$original" ]]
expect 130 '.mode == "running" and .remaining == 1470 and .percentage == 2'
timer 135 expire "$original"
[[ $(count notice) == 0 ]]
timer 137 toggle
assert_log "cancel --user stop omarchy-pomodoro-$original.timer"
expect 2000 '.mode == "paused" and .remaining == 1463'
timer 2000 expire "$original"
timer 2000 resume
resumed=$(token)
[[ $resumed != "$original" ]]
assert_log "--unit=omarchy-pomodoro-$resumed --on-calendar=@3463"
timer 3600 expire "$original"
[[ $(count notice) == 0 ]]
timer 3463 expire "$resumed" &
first=$!
timer 3463 expire "$resumed" &
second=$!
wait "$first" "$second"
[[ $(count notice) == 1 ]]
assert_log 'Focus complete Next up: Short break.'
expect 3463 '.mode == "ready" and .phase == "short" and .remaining == 300 and .completed == 1'
timer 3463 toggle
break_token=$(token)
timer 3464 reset
timer 4000 expire "$break_token"
assert_log "cancel --user stop omarchy-pomodoro-$break_token.timer"
expect 4000 '.phase == "work" and .completed == 0 and .mode == "ready"'
[[ $(count notice) == 1 ]]

timer 4000 start
skipped=$(token)
timer 4001 skip
assert_log "cancel --user stop omarchy-pomodoro-$skipped.timer"
expect 4001 '.phase == "short" and .completed == 0'
timer 4001 skip
for (( now = 6000; now < 12000; now += 1500 )); do
  timer "$now" start
  timer "$((now + 1500))" expire "$(token)"
  if (( now < 10500 )); then
    expect "$((now + 1500))" '.phase == "short"'
    timer "$((now + 1500))" skip
  fi
done
expect 12000 '.phase == "long" and .remaining == 900 and .completed == 4'
timer 12000 reset

printf '%s\n' 'work_minutes=1' 'short_minutes=2' 'long_minutes=3' \
  'sessions_per_long_break=1' 'sound=on' > "$XDG_CONFIG_HOME/omarchy-pomodoro/config"
timer 12001 start
expect 12061 '.phase == "long" and .mode == "ready" and .remaining == 180'
[[ $(count sound) == 1 ]]
timer 12061 start
discarded=$(token)
printf '%s\n' 'not a setting' > "$XDG_CONFIG_HOME/omarchy-pomodoro/config"
timer 12062 discard
assert_log "cancel --user stop omarchy-pomodoro-$discarded.timer"
if timer 12062 status 2>"$scratch/error"; then
  echo 'expected malformed configuration to fail' >&2
  exit 1
fi

rm "$XDG_CONFIG_HOME/omarchy-pomodoro/config"
mkdir "$scratch/fallback"
for tool in flock mkdir mktemp mv; do
  ln -s "$(command -v "$tool")" "$scratch/fallback/$tool"
done
cp "$scratch/notify-send" "$scratch/fallback/omarchy-notification-send"
touch "$scratch/fallback/omarchy-plugin-add"
chmod +x "$scratch/fallback/omarchy-plugin-add"
timer 13000 start
fallback_token=$(token)
PATH="$scratch/fallback" timer 14500 expire "$fallback_token"
assert_log 'notice --app-name Pomodoro -u normal Focus complete'
printf 'PASS: timer transitions, scheduling, stale callbacks, notifications and configuration\n'
