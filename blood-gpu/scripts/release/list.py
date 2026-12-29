"""Writes Releases.json, the list with the newest version of each app, which every release has. The apps read the one of
the last release: see pkg/updates/releases.blood.

Usage: scripts/release/list.py OLD NEW APP VERSION ZIP
OLD is the list of the release before, and may be missing for the very first one.
"""
import hashlib
import json
import os
import sys

old, new, app, version, path = sys.argv[1:]
listed = {}
if os.path.exists(old):
    with open(old, encoding="utf-8") as file:
        listed = {one["app"]: one for one in json.load(file)}
with open(path, "rb") as file:
    data = file.read()


def order(text):
    return [int(part) for part in text.split(".")]


# An older one would never be taken, and nobody would notice.
if app in listed and order(version) <= order(listed[app]["version"]):
    sys.exit(f"{app} {version} isn't after {listed[app]['version']}, which is out")
listed[app] = {"app": app, "version": version, "size": len(data), "sha256": hashlib.sha256(data).hexdigest()}
with open(new, "w", encoding="utf-8") as file:
    json.dump([listed[key] for key in sorted(listed)], file, indent=2)
    file.write("\n")
