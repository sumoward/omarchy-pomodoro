"""Apply or remove only the Pomodoro-owned edits in Omarchy user config."""

import json
import os
from pathlib import Path
import re
import shlex
import stat
import subprocess
import tempfile
import sys


MODULE = "custom/pomodoro"
TOKEN = re.compile(r'"(?:\\[\s\S]|[^"\\])*"|//[^\r\n]*|/\*[\s\S]*?\*/|\s+|[{}\[\]:,]|[^{}\[\]:,/"\s]+')


def fail(message):
    raise ValueError(message)


def tokens(text):
    result = []
    offset = 0
    for match in TOKEN.finditer(text):
        if match.start() != offset:
            fail("invalid JSONC")
        offset = match.end()
        value = match[0]
        if not (value.isspace() or value.startswith(("//", "/*"))):
            result.append((value, match.start()))
    if offset != len(text):
        fail("invalid JSONC")
    return result


def unique_object(pairs):
    result = {}
    for key, value in pairs:
        if key in result:
            fail(f"duplicate Waybar key: {key}")
        result[key] = value
    return result


def parse(parts):
    return json.loads(" ".join(
        value for index, (value, _) in enumerate(parts)
        if not (value == "," and index + 1 < len(parts) and parts[index + 1][0] in ("]", "}"))
    ), object_pairs_hook=unique_object)


def marked(kind, name, body):
    start, end = markers(kind, name)
    return f"\n{start}\n{body}\n{end}\n"


def markers(kind, name):
    left, right = {"jsonc": ("// ", ""), "css": ("/* ", " */"),
                   "lua": ("-- ", ""), "conf": ("# ", "")}[kind]
    stem = f"{left}omarchy-pomodoro:{name}:"
    return stem + "begin" + right, stem + "end" + right


def strip_block(text, kind, name):
    start, end = markers(kind, name)
    pattern = rf"\n{re.escape(start)}\n[\s\S]*?\n{re.escape(end)}\n"
    starts = re.findall(rf"^{re.escape(start)}$", text, re.M)
    ends = re.findall(rf"^{re.escape(end)}$", text, re.M)
    if not starts and not ends:
        return text
    if len(starts) != 1 or len(ends) != 1 or not re.search(pattern, text):
        fail(f"incomplete or duplicate Pomodoro markers ({name}); edit them manually")
    return re.sub(pattern, "", text, count=1)


def snapshot(path, optional=False):
    if optional and not path.exists() and not path.is_symlink():
        return None, None
    target = path.resolve(strict=True)
    return target, target.read_bytes().decode("utf-8")


def write(path, target, original, updated):
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as stream:
        temp = Path(stream.name)
        try:
            stream.write(updated.encode("utf-8"))
            stream.close()
            temp.chmod(stat.S_IMODE(target.stat().st_mode))
            if path.resolve(strict=True) != target or target.read_bytes() != original.encode("utf-8"):
                fail(f"{path} changed during Pomodoro setup; retry with the latest config")
            os.replace(temp, target)
        finally:
            temp.unlink(missing_ok=True)


def waybar(text, command, installing):
    clean = strip_block(strip_block(text, "jsonc", "module"), "jsonc", "placement")
    if not installing:
        if clean != text:
            parse(tokens(clean))
        return clean
    parts = tokens(clean)
    bar = parse(parts)
    if not isinstance(bar, dict) or not isinstance(bar.get("modules-right"), list):
        fail("expected one Waybar config with a modules-right array; see README for manual integration")
    if MODULE in bar or any(MODULE in bar.get(key, []) for key in ("modules-left", "modules-center", "modules-right")):
        fail("Waybar already has an unmanaged Pomodoro module")
    if any(isinstance(value, dict) and value.get("signal") == 11 for value in bar.values()):
        fail("Waybar signal 11 is already in use; see README for manual integration")

    depth = 0
    for index, (value, _) in enumerate(parts):
        if value in ("[", "{"):
            depth += 1
        elif value in ("]", "}"):
            depth -= 1
        elif depth == 1 and value.startswith('"') and parts[index + 1][0] == ":" and json.loads(value) == "modules-right":
            placement = parts[index + 2][1] + 1
            break
    comma = "," if bar["modules-right"] else ""
    clean = clean[:placement] + marked("jsonc", "placement", f'  "{MODULE}"{comma}') + clean[placement:]
    entry = {
        "exec": f"{command} status --json",
        "return-type": "json",
        "interval": 1,
        "signal": 11,
        "on-click": f"{command} toggle",
        "on-click-right": f"{command} reset",
        "on-click-middle": f"{command} skip",
    }
    module = "\n".join("  " + line for line in json.dumps({MODULE: entry}, indent=2)[2:-2].splitlines()) + ","
    opening = parts[0][1] + 1
    result = clean[:opening] + marked("jsonc", "module", module) + clean[opening:]
    parse(tokens(result))
    return result


def config_edits(installing, mode, config, executable):
    command = shlex.quote(str(executable))
    style = config / "waybar/style.css"
    waybar_config = config / "waybar/config.jsonc"
    if installing and mode == "waybar" and (config / "waybar/config").exists():
        fail("found a Waybar config without the .jsonc suffix; see README for manual integration")
    if mode == "waybar" or not installing:
        target, config_text = snapshot(waybar_config, not installing)
        if config_text is not None:
            yield waybar_config, target, config_text, waybar(config_text, command, installing)
        target, style_text = snapshot(style, not installing)
        if style_text is not None:
            updated = strip_block(style_text, "css", "style")
            if installing:
                updated += marked("css", "style", """#custom-pomodoro {
  color: @foreground;
  padding: 0 8px;
}
#custom-pomodoro.paused { opacity: 0.6; }
#custom-pomodoro.short.running, #custom-pomodoro.long.running { font-style: italic; }""")
            yield style, target, style_text, updated

    lua = config / "hypr/bindings.lua"
    conf = config / "hypr/bindings.conf"
    selected = lua if mode == "native" or (config / "hypr/hyprland.lua").is_file() else conf
    for path in (conf, lua):
        target, existing = snapshot(path, not installing or path != selected)
        if existing is None:
            continue
        kind = path.suffix[1:]
        updated = strip_block(existing, kind, "bindings")
        if installing and path == selected:
            if kind == "lua":
                toggle = json.dumps(command + " toggle", ensure_ascii=False)
                reset = json.dumps(command + " reset", ensure_ascii=False)
                body = (f'o.bind("SUPER + CTRL + SHIFT + P", "Toggle Pomodoro", {toggle})\n'
                        f'o.bind("SUPER + CTRL + SHIFT + ALT + P", "Reset Pomodoro", {reset})')
            else:
                body = (f"bindd = SUPER CTRL SHIFT, P, Toggle Pomodoro, exec, {command} toggle\n"
                        f"bindd = SUPER CTRL SHIFT ALT, P, Reset Pomodoro, exec, {command} reset")
            updated += marked(kind, "bindings", body)
        yield path, target, existing, updated


def apply_edits(edits, signal, after):
    applied = []
    try:
        for path, target, original, updated in edits:
            if original != updated:
                write(path, target, original, updated)
                applied.append((path, target, original, updated))
        if after:
            subprocess.run(after, check=True)
        if signal:
            Path(signal).touch()
    except (ValueError, OSError, subprocess.CalledProcessError, KeyboardInterrupt):
        for path, target, original, updated in reversed(applied):
            try:
                write(path, target, updated, original)
            except (ValueError, OSError) as exc:
                print(f"omarchy-pomodoro: could not roll back {path}: {exc}", file=sys.stderr)
        raise


def main():
    action, mode, config, executable, *waybar_setup = sys.argv[1:]
    edits = list(config_edits(action == "install", mode, Path(config), Path(executable)))
    signal, *after = waybar_setup or [None]
    apply_edits(edits, signal, after)


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as exc:
        sys.exit(f"omarchy-pomodoro: {exc}")
