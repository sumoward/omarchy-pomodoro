#!/bin/bash
# shellcheck disable=SC2016
set -euo pipefail

root=$(realpath "$(dirname "$0")/..")
scratch=$(mktemp -d)
trap 'rm -rf -- "$scratch"' EXIT
export HOME="$scratch/home with space" XDG_CONFIG_HOME="$scratch/config" XDG_STATE_HOME="$scratch/state"
export POMODORO_TEST_LOG="$scratch/desktop"
export PATH="$scratch:$PATH"
mkdir -p "$XDG_CONFIG_HOME"/{waybar,hypr}

printf '%s\n' '#!/bin/bash' 'printf "%s\n" "$*" >> "$POMODORO_TEST_LOG"' > "$scratch/omarchy"
chmod +x "$scratch/omarchy"

printf '%s\n' '{' '  // comment retained' '  "modules-left": ["custom/omarchy"],' \
  '  "modules-right": [ /* right start */ "network", ],' '  "network": {"tooltip": false},' '}' \
  > "$XDG_CONFIG_HOME/waybar/config.jsonc"
printf '%s\n' '@import "../omarchy/current/theme/waybar.css";' > "$XDG_CONFIG_HOME/waybar/style.css"
printf '%s\n' 'bindd = SUPER, RETURN, Terminal, exec, xdg-terminal-exec' > "$XDG_CONFIG_HOME/hypr/bindings.conf"
cp "$XDG_CONFIG_HOME/waybar/config.jsonc" "$scratch/original-config"
cp "$XDG_CONFIG_HOME/waybar/style.css" "$scratch/original-style"
cp "$XDG_CONFIG_HOME/hypr/bindings.conf" "$scratch/original-bindings"

"$root/install.sh" > "$scratch/waybar-output"
grep -F 'Manual integration:' "$scratch/waybar-output" >/dev/null
"$HOME/.local/bin/omarchy-pomodoro" status --json | jq -e '.mode == "ready"' >/dev/null
"$root/install.sh" >/dev/null
cmp "$XDG_CONFIG_HOME/waybar/config.jsonc" "$scratch/original-config"
cmp "$XDG_CONFIG_HOME/waybar/style.css" "$scratch/original-style"
cmp "$XDG_CONFIG_HOME/hypr/bindings.conf" "$scratch/original-bindings"
[[ ! -e $XDG_STATE_HOME/omarchy-pomodoro/waybar-signal ]]

touch "$XDG_STATE_HOME/omarchy-pomodoro/waybar-signal"
"$root/uninstall.sh" >/dev/null
"$root/uninstall.sh" >/dev/null
cmp "$XDG_CONFIG_HOME/waybar/config.jsonc" "$scratch/original-config"
cmp "$XDG_CONFIG_HOME/waybar/style.css" "$scratch/original-style"
cmp "$XDG_CONFIG_HOME/hypr/bindings.conf" "$scratch/original-bindings"
[[ ! -L $HOME/.local/bin/omarchy-pomodoro ]]
[[ ! -e $XDG_STATE_HOME/omarchy-pomodoro/waybar-signal ]]
printf 'PASS: Waybar install, idempotence and removal leave desktop configs untouched\n'

printf '%s\n' '#!/bin/bash' 'exit 1' > "$scratch/install"
chmod +x "$scratch/install"
if "$root/install.sh" waybar >/dev/null 2>&1; then
  echo 'Expected CLI installation to fail' >&2
  exit 1
fi
rm "$scratch/install"
cmp "$XDG_CONFIG_HOME/waybar/config.jsonc" "$scratch/original-config"
cmp "$XDG_CONFIG_HOME/waybar/style.css" "$scratch/original-style"
cmp "$XDG_CONFIG_HOME/hypr/bindings.conf" "$scratch/original-bindings"
[[ ! -e $HOME/.local/bin/omarchy-pomodoro ]]
printf 'PASS: failed CLI installation leaves desktop configs and bin path untouched\n'

mkdir -p "$HOME/.local/bin"
printf '%s\n' '#!/bin/bash' > "$HOME/.local/bin/omarchy-pomodoro"
if "$root/install.sh" cli >/dev/null 2>&1; then
  echo 'Expected installer to refuse overwriting unmanaged binary' >&2
  exit 1
fi
rm "$HOME/.local/bin/omarchy-pomodoro"
"$root/install.sh" cli >/dev/null
"$HOME/.local/bin/omarchy-pomodoro" status --json | jq -e '.mode == "ready"' >/dev/null
[[ ! -e $POMODORO_TEST_LOG ]]
"$root/uninstall.sh" >/dev/null
[[ ! -L $HOME/.local/bin/omarchy-pomodoro ]]
printf 'PASS: CLI mode refuses unmanaged overwrite and installs/uninstalls cleanly\n'

touch "$scratch/omarchy-plugin-add"
chmod +x "$scratch/omarchy-plugin-add"
printf '%s\n' '-- Existing Lua binding' > "$XDG_CONFIG_HOME/hypr/bindings.lua"
mkdir -p "$HOME/.config/omarchy/plugins"
"$root/install.sh" > "$scratch/native-output"
grep -Fx "plugin add $root --enable --yes" "$POMODORO_TEST_LOG" >/dev/null
grep -F 'Optional shortcuts:' "$scratch/native-output" >/dev/null
mkdir "$HOME/.config/omarchy/plugins/sumoward.pomodoro"
"$root/install.sh" >/dev/null
grep -Fx 'plugin enable sumoward.pomodoro' "$POMODORO_TEST_LOG" >/dev/null
[[ $(< "$XDG_CONFIG_HOME/hypr/bindings.lua") == '-- Existing Lua binding' ]]
"$root/uninstall.sh" >/dev/null
grep -Fx 'plugin remove sumoward.pomodoro --yes' "$POMODORO_TEST_LOG" >/dev/null
[[ $(< "$XDG_CONFIG_HOME/hypr/bindings.lua") == '-- Existing Lua binding' ]]
[[ ! -L $HOME/.local/bin/omarchy-pomodoro ]]
printf 'PASS: native installer delegates plugin management and leaves Lua bindings untouched\n'
