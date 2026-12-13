#!/bin/bash
set -euo pipefail

root=$(realpath -- "$(dirname -- "${BASH_SOURCE[0]}")")
config=${XDG_CONFIG_HOME:-$HOME/.config}
state=${XDG_STATE_HOME:-$HOME/.local/state}/omarchy-pomodoro
bin=$HOME/.local/bin/omarchy-pomodoro
program=$HOME/.local/share/omarchy-pomodoro/omarchy-pomodoro
plugin=sumoward.pomodoro
mode=${1:-auto}

if [[ $mode == auto ]]; then
  if command -v omarchy-plugin-add >/dev/null; then
    mode=native
  elif [[ -f $config/waybar/config.jsonc ]]; then
    mode=waybar
  fi
fi
if [[ $# -gt 1 || ( $mode != native && $mode != waybar && $mode != cli ) ]]; then
  echo 'Usage: ./install.sh [native|waybar|cli]' >&2
  echo 'Could not select an Omarchy bar automatically; see README for manual setup.' >&2
  exit 2
fi
if [[ ( -e $bin || -L $bin ) && $(readlink -- "$bin" || true) != "$program" ]]; then
  printf 'Refusing to overwrite %s\n' "$bin" >&2
  exit 1
fi
if [[ ( -e $program || -L $program ) && ! -L $bin ]]; then
  printf 'Refusing to overwrite %s\n' "$program" >&2
  exit 1
fi

mkdir -p -- "${bin%/*}" "${program%/*}" "$state"
staged_program=$(mktemp -- "${program%/*}/.omarchy-pomodoro.XXXXXX")
trap 'rm -f -- "$staged_program"' EXIT
install -m 0755 -- "$root/omarchy-pomodoro" "$staged_program"
mv -fT -- "$staged_program" "$program"
trap - EXIT
if [[ ! -L $bin ]]; then ln -s -- "$program" "$bin"; fi

if [[ $mode == native ]]; then
  if [[ -e $HOME/.config/omarchy/plugins/$plugin ]]; then
    omarchy plugin enable "$plugin"
  else
    omarchy plugin add "$root" --enable --yes
  fi
fi

printf 'Installed Pomodoro (%s). Run %s --help for commands.\n' "$mode" "$bin"
if [[ $mode == waybar ]]; then
  printf 'Manual integration: add the Waybar module and optional Hyprland shortcuts from %s/README.md to %s/waybar and %s/hypr, then restart Waybar.\n' "$root" "$config" "$config"
elif [[ $mode == native ]]; then
  printf 'Optional shortcuts: add the Hyprland bindings from %s/README.md to %s/hypr/bindings.lua, then run hyprctl reload.\n' "$root" "$config"
fi
