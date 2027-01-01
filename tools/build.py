#!/usr/bin/env python3
"""Builds the download: dist/TrinketHelper-<version>.zip, release.json (which
tells add-on managers such as WowUp what game it's for) and the release notes."""
import json, pathlib, re, sys, zipfile

root = pathlib.Path(__file__).resolve().parent.parent
addon = root / "TrinketHelper"
toc = (addon / "TrinketHelper.toc").read_text(encoding="utf-8")
version = re.search(r"^## Version:\s*(\d+\.\d+\.\d+)\s*$", toc, re.M).group(1)
interface = [int(n) for n in re.search(r"^## Interface:\s*([\d, ]+)$", toc, re.M).group(1).split(",")]

# CHANGELOG.md is the one place where changes are written down. Every version needs
# its own entry there: it becomes the release text and the "What's new" window.
GROUPS = ("New", "Changed", "Fixed")
log = (root / "CHANGELOG.md").read_text(encoding="utf-8")
entries = []
for head, body in re.findall(r"^## ([^\n]+)\n(.*?)(?=^## |\Z)", log, re.M | re.S):
    m = re.fullmatch(r"(\d+\.\d+\.\d+(?: to \d+\.\d+\.\d+)?) - (\d{1,2} [A-Z][a-z]+ \d{4})", head.strip())
    if not m:
        sys.exit(f'CHANGELOG.md: "{head}" should look like "1.2.3 - 5 January 2027"')
    groups = [(g, re.findall(r"^- (.+)$", lines, re.M)) for g, lines in re.findall(r"^### ([^\n]+)\n(.*?)(?=^### |\Z)", body, re.M | re.S)]
    for group, lines in groups:
        if group not in GROUPS or not lines:
            sys.exit(f"CHANGELOG.md, {m[1]}: use the headings {', '.join(GROUPS)}, each with at least one line")
        for line in lines:
            if len(line) > 170:
                sys.exit(f"CHANGELOG.md, {m[1]}: this line is too long for the window: {line}")
    if not groups or sum(len(lines) for _, lines in groups) > 10:
        sys.exit(f"CHANGELOG.md, {m[1]}: between 1 and 10 lines fit in the window")
    entries.append((m[1], m[2], groups, body.strip()))
if not entries or entries[0][0] != version:
    sys.exit(f"CHANGELOG.md has no entry for {version} at the top")

def lua(text):
    text = re.sub(r"\*\*(.+?)\*\*|`(.+?)`", lambda m: m[1] or m[2], text)
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'
notes = ["-- Made from CHANGELOG.md by tools/build.py. Change that file, not this one.", "TrinketHelperNotes = {"]
for number, date, groups, _ in entries:
    notes.append(f"    {{ {lua(number)}, {lua(date)},")
    for group, lines in groups:
        notes.append(f"        {{ {lua(group)}, " + ", ".join(lua(line) for line in lines) + " },")
    notes.append("    },")
notes.append("}")
(addon / "Changelog.lua").write_text("\n".join(notes) + "\n", encoding="utf-8", newline="\n")

dist = root / "dist"
dist.mkdir(exist_ok=True)
for old in dist.iterdir():
    old.unlink()
name = f"TrinketHelper-{version}.zip"
with zipfile.ZipFile(dist / name, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as out:
    for path in sorted(addon.rglob("*")):
        if path.is_file():
            out.write(path, path.relative_to(root).as_posix())
# CurseForge takes no runnable files, and its own app does the updating, so its
# download leaves out the updater.
with zipfile.ZipFile(dist / f"TrinketHelper-{version}-curseforge.zip", "w", zipfile.ZIP_DEFLATED, compresslevel=9) as out:
    for path in sorted(addon.rglob("*")):
        if path.is_file() and path.suffix not in (".cmd", ".ps1"):
            out.write(path, path.relative_to(root).as_posix())
(dist / "release.json").write_text(json.dumps({"releases": [{
    "name": "TrinketHelper", "version": version, "filename": name, "nolib": False,
    "metadata": [{"flavor": "forever", "interface": n} for n in interface],
}]}, indent=2) + "\n", encoding="utf-8")
(dist / "changelog.md").write_text(entries[0][3] + "\n", encoding="utf-8")
(dist / "notes.md").write_text(entries[0][3] + "\n\n---\n**Installing:** unzip into `World of Warcraft\\_forever_\\Interface\\AddOns`, then start the game. "
    "**Already have it?** Close the game and double-click `Update Trinket Helper.cmd` in the add-on's folder.\n", encoding="utf-8")
print(version)
