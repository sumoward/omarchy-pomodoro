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
printf '%s\n' '#!/bin/bash' 'printf "%s\n" "restart Waybar" >> "$POMODORO_TEST_LOG"' > "$scratch/omarchy-restart-waybar"
printf '%s\n' '#!/bin/bash' 'printf "%s\n" "reload Hyprland" >> "$POMODORO_TEST_LOG"' > "$scratch/hyprctl"
chmod +x "$scratch"/{omarchy,omarchy-restart-waybar,hyprctl}

check() {
  local waybar="$XDG_CONFIG_HOME/waybar/config.jsonc"
  local style="$XDG_CONFIG_HOME/waybar/style.css"
  local bindings="$XDG_CONFIG_HOME/hypr/$1"
  cp "$waybar" "$scratch/original-config"
  cp "$style" "$scratch/original-style"
  cp "$bindings" "$scratch/original-bindings"
  "$root/install.sh" >/dev/null
  grep -F 'custom/pomodoro' "$waybar" >/dev/null
  grep -F '#custom-pomodoro' "$style" >/dev/null
  grep -F 'Toggle Pomodoro' "$bindings" >/dev/null
  cp "$waybar" "$scratch/installed-config"
  cp "$style" "$scratch/installed-style"
  cp "$bindings" "$scratch/installed-bindings"
  "$root/install.sh" >/dev/null
  cmp "$waybar" "$scratch/installed-config"
  cmp "$style" "$scratch/installed-style"
  cmp "$bindings" "$scratch/installed-bindings"
  "$HOME/.local/bin/omarchy-pomodoro" status --json | jq -e '.mode == "ready"' >/dev/null
  printf '\n/* User style added after install */\n' >> "$style"
  printf '\n/* User style added after install */\n' >> "$scratch/original-style"
  "$root/uninstall.sh" >/dev/null
  "$root/uninstall.sh" >/dev/null
  cmp "$waybar" "$scratch/original-config"
  cmp "$style" "$scratch/original-style"
  cmp "$bindings" "$scratch/original-bindings"
  [[ ! -L $HOME/.local/bin/omarchy-pomodoro ]]
}

printf '%s\n' '{' '  // comment retained' '  "modules-left": ["custom/omarchy"],' \
  '  "modules-right": [ /* right start */ "network", ],' '  "network": {"tooltip": false},' '}' \
  > "$XDG_CONFIG_HOME/waybar/config.jsonc"
printf '%s\n' '@import "../omarchy/current/theme/waybar.css";' > "$XDG_CONFIG_HOME/waybar/style.css"
printf '%s\n' 'bindd = SUPER, RETURN, Terminal, exec, xdg-terminal-exec' > "$XDG_CONFIG_HOME/hypr/bindings.conf"
check bindings.conf
printf 'PASS: Waybar install, idempotence and removal preserve JSONC and user styles\n'

if [[ -v OMARCHY_REFERENCE ]]; then
  for branch in origin/master origin/dev; do
    if [[ $branch == origin/master ]]; then kind=conf; else kind=lua; fi
    for file in waybar/config.jsonc waybar/style.css "hypr/bindings.$kind" "hypr/hyprland.$kind"; do
      git -C "$OMARCHY_REFERENCE" show "$branch:config/$file" > "$XDG_CONFIG_HOME/$file"
    done
    check "bindings.$kind"
    printf 'PASS: install and uninstall against unmodified Omarchy %s (%s bindings)\n' "$branch" "$kind"
  done
fi

touch "$scratch/omarchy-plugin-add"
chmod +x "$scratch/omarchy-plugin-add"
printf '%s\n' '-- Existing Lua binding' > "$XDG_CONFIG_HOME/hypr/bindings.lua"
mkdir -p "$HOME/.config/omarchy/plugins"
"$root/install.sh" >/dev/null
grep -Fx "plugin add $root --enable --yes" "$POMODORO_TEST_LOG" >/dev/null
mkdir "$HOME/.config/omarchy/plugins/sumoward.pomodoro"
"$root/install.sh" >/dev/null
grep -Fx 'plugin enable sumoward.pomodoro' "$POMODORO_TEST_LOG" >/dev/null
[[ $(grep -Fc 'Toggle Pomodoro' "$XDG_CONFIG_HOME/hypr/bindings.lua") == 1 ]]
"$root/uninstall.sh" >/dev/null
grep -Fx 'plugin remove sumoward.pomodoro --yes' "$POMODORO_TEST_LOG" >/dev/null
[[ $(< "$XDG_CONFIG_HOME/hypr/bindings.lua") == '-- Existing Lua binding' ]]
printf 'PASS: native installer delegates plugin management and removes only its Lua bindings\n'
