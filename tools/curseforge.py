#!/usr/bin/env python3
"""Sends the built download to CurseForge. Needs the secret CF_API_KEY, and the
project's number in the .toc (X-Curse-Project-ID). Without them it does nothing."""
import json, os, pathlib, re, sys, urllib.error, urllib.request, uuid

root = pathlib.Path(__file__).resolve().parent.parent
toc = (root / "TrinketHelper" / "TrinketHelper.toc").read_text(encoding="utf-8")
key = os.environ.get("CF_API_KEY", "").strip()
project = re.search(r"^## X-Curse-Project-ID:\s*(\d+)\s*$", toc, re.M)
if not key or not project:
    print("::notice::Not sent to CurseForge: " + ("the secret CF_API_KEY isn't set" if not key else "no X-Curse-Project-ID in the .toc"))
    sys.exit(0)
version = re.search(r"^## Version:\s*(\S+)", toc, re.M)[1]
numbers = [int(n) for n in re.search(r"^## Interface:\s*([\d, ]+)$", toc, re.M)[1].split(",")]
names = {f"{n // 10000}.{n // 100 % 100}.{n % 100}" for n in numbers} # 16001 is 1.60.1

def call(path, body=None, kind=None):
    headers = {"X-Api-Token": key, "User-Agent": "TrinketHelper-Release"}
    if kind:
        headers["Content-Type"] = kind
    try:
        with urllib.request.urlopen(urllib.request.Request("https://wow.curseforge.com/api/" + path, body, headers), timeout=120) as answer:
            return json.load(answer)
    except urllib.error.HTTPError as error:
        sys.exit(f"CurseForge said {error.code}: {error.read().decode(errors='replace')[:500]}")

FOREVER = 88568 # CurseForge's number for the WoW Forever flavor
games = [v["id"] for v in call("game/versions") if v["name"] in names and v["gameVersionTypeID"] == FOREVER]
if not games:
    sys.exit(f"CurseForge doesn't list WoW Forever {', '.join(sorted(names))} yet")
about = {"changelog": (root / "dist" / "changelog.md").read_text(encoding="utf-8"), "changelogType": "markdown",
    "displayName": version, "gameVersions": games, "releaseType": "release"}
line = uuid.uuid4().hex
name = f"TrinketHelper-{version}.zip"
data = (root / "dist" / f"TrinketHelper-{version}-curseforge.zip").read_bytes()
body = (f'--{line}\r\nContent-Disposition: form-data; name="metadata"\r\n\r\n{json.dumps(about)}\r\n'
    f'--{line}\r\nContent-Disposition: form-data; name="file"; filename="{name}"\r\nContent-Type: application/zip\r\n\r\n').encode() + data + f"\r\n--{line}--\r\n".encode()
print(f"Sent {name} to CurseForge as file", call(f"projects/{project[1]}/upload-file", body, f"multipart/form-data; boundary={line}")["id"])
