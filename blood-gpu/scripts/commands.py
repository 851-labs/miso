#!/usr/bin/env python3
"""What ./b can do. Without an argument this prints ./b help, and with the name of an app the name of its package.

An app is a folder in apps/ with a main.blood and with pkg/replay, which reads the options that all of them have. So a
new one needs no entry anywhere. The rule `docs` of ./b style compares this list with `b` and docs/TOOLS.md."""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
# The part of each line that starts at ./b, and what it does. What isn't in `b` goes to the compiler.
COMMANDS = {
    "The code": [
        ("check", "type-check everything, with the tests and as an app is built"),
        ("test [PATH ...]", "run the tests of a package, a folder or a file, or all of them"),
        ("style [--shrink] [--reach]", "the rules for our code and docs, see scripts/style.py"),
        ("tree [APP]", "what each package of an app is, or of all apps"),
        ("sanitize [asan|ubsan|tsan] [PATH ...]", "memory errors, undefined behavior and data races in our C"),
        ("crash-trials [--lists N] [--kinds ...]", "end file jobs in the middle and look for losses, on throwaway disks"),
        ("pack APP", "build an app into build/APP.miso-app, a file that multiplexer install takes"),
        ("preview APP [--says TEXT] [-- WORDS]", "show your version of an app in the Miso Multiplexer that is open, for review"),
        ("install APP", "put an app into Miso Multiplexer, in place of the version that is there"),
        ("app [APP] [--install]", "make Miso Code.app and Miso Multiplexer.app, and put them into Applications"),
        ("signing", "once for each Mac: a certificate for our apps, so macOS remembers what it may open"),
        ("headers", "write the headers that C and Metal share with Blood"),
        ("lint, map, show, build", "the compiler's own; the rest is in ./b --help"),
    ],
    "The looks": [
        ("drive start APP [...]", "run an app without a window and use it from here, see ./b drive help"),
        ("pictures [NAME ...]", "compare sections and Miso Text with the approved pictures"),
        ("review [SECTION ...]", "capture sections of Pixelbook in every look"),
        ("hot [APP]", "open a gallery and load every saved change into it"),
    ],
}


def apps(root=ROOT):
    """The apps, as the name in ./b NAME and what the package says of itself."""
    found = {}
    for main in sorted((root / "apps").glob("*/main.blood")):
        manifest = main.parent / "package.blood"
        text = manifest.read_text() if manifest.exists() else ""
        if re.search(r'name: "replay"', text):
            # The first word is the kind of the package, for scripts/shape.py.
            says = re.sub(r"^/// \w+: ", "", text.split("\n")[0]) if text.startswith("///") else ""
            found[main.parent.name] = says[:1].upper() + says[1:]
    return found


def package(app, root=ROOT):
    """As the package calls itself: a name can't have a dash, and `terminal` is the one that Miso Terminal draws with."""
    return re.search(r'^    name: "(\w+)"', (root / "apps" / app / "package.blood").read_text(), re.M)[1]


def help_text():
    parts = {"The apps, with [--help] and more": list(apps().items()), **COMMANDS}
    lines = []
    for title, rows in parts.items():
        lines.append(f"{title}:")
        lines += [f"  ./b {what:<40}{says}" for what, says in rows]
        lines.append("")
    return "\n".join([*lines, "docs/TOOLS.md has the rest."])


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(help_text())
    elif sys.argv[1] in apps():
        print(package(sys.argv[1]))
