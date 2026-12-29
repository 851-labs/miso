#!/usr/bin/env python3
"""Checks what the compiler doesn't: ./b style. It fails when a package has more of these than
scripts/style-allowance.json lets it have:

  long     a line of code over 120 characters. Prose is left out: a line that fits once the words
           inside its strings are taken out (code in ${} counts), and the lines of a triple-quoted string.
  params   a function with more than 8 parameters
  lint     a warning of `blood lint`, or its advice about a `needs` or `fails` row that names too much. Its other
           advice doesn't count.
  uses     a package that names one in package.blood that it doesn't use, or a folder that uses one above it or that
           isn't there. The order is in docs/STRUCTURE.md, and tests don't count.
  layers   a model that uses anything but other models, a screen that
           names the live part, the live part that names a screen, or files, processes, the network, the clock, the
           environment, chance and tasks anywhere but in the live part, the apps and the replays. The compiler lets all of it pass. Tests don't count.
  layout   a package whose name isn't its path, a package outside apps/ and pkg/, a package in the folder of an app that something else uses, or one in pkg/
           that fewer than two apps need. SHOWN and ALONE have the exceptions.
  cases    a place that hides a new case of one of our enums: `!(x is .A | .B)`, a `_ =>` or `other =>` beside
           cases, and in a package a list of all the cases of an enum of three or more without values: derive
           `std.Variants` and use `values()`. Free are numbers, words, what the engine or the language names,
           the enums in PICKED, and a `match` on a pair, which isn't read yet. Names that both one of ours
           and one of the engine's have count as the engine's. Tests don't count.
  dropped  a failure that turns into nothing: `let _ = try`, `?? ()`, and a call of the system, of private_files or
           of the JSON reader whose failure becomes a value, `.None` or `continue`. `?`, `fail` and an outcome with a
           name, as in `?? return .Unreadable`, are fine. So is a comment that says why nothing is lost, on the line
           or one of the two above. Tests and samples don't count.
  asks     an alert or a dialog (`ui.Alert.new`, `kit.dialog(`) without a comment right above it that names the test
           of its answer, or names one that its app, or its package in pkg, doesn't have. While it is open, other
           things happen. So for each button that acts, a test changes the world between the question and the yes,
           and sees that nothing else is hit: `// Answered late: "the name of that test"`, once for each test. One
           whose buttons do nothing says `// Only tells.` This checks that the test is there, not what it does nor
           that every button has one: whoever reviews it has to. A dialog that is built in another way isn't seen.
           Tests, samples and the galleries don't count.
  pipes    a closure or its type between pipes. Blood has one spelling for both, with an arrow: `{ m => .Pop(m) }` or
           `{ (m: PopMsg) -> Msg => .Pop(m) }` for `|m: PopMsg| -> Msg { .Pop(m) }`, and `PopMsg -> Msg` or
           `(move PopMsg, u64) -> Msg` for the type `|PopMsg| -> Msg`. `./b rewrite --pass callable-type --in FOLDER`
           changes types. Tests count.
  worded   an error that is only a sentence, `Result<_, str>`: an enum says what happened
  bare     a function or constant with neither `pub` nor `priv` that no other file mentions, so it should be
           `priv`, or any such item that another package names in full, so it should be `pub`. A method called
           on a value isn't seen, nor a type that only its file names: others can still hold its values.
  reach    with --reach, which takes two minutes: a function, constant or type that nothing uses, or whose
           mark isn't what the compiler sees of its use: `pub` for what other packages use, their tests
           included, `priv` for what only its file uses, and neither for the rest. Of a type only a missing
           `pub` counts.
  tests    a file whose name doesn't end in `_tests.blood`, although it may have tests, that uses a function, constant
           or type which only such files have. `blood check` loads them and an app's build doesn't. A method called
           on a value isn't seen here, but ./b check sees it.
  fields   a field of a `pub struct` in a package with neither `pub` nor `priv`: any package can write it
  engine   a file of pkg/ui or pkg/abi that upstream lacks and docs/ENGINE.md doesn't list, or the other way
           round. Tests don't count.
  caps     a package.blood without `caps`, with one that neither its code names nor a package it uses has, or that
           gives a package more than that one asks for. What only tests need belongs in `test_caps`.
  numbers  a number or name that C and Blood both have and that isn't the same in both: scripts/shared_numbers.py
  cached   C that Blood keeps no test result for: assembly, or code that runs before `main`. Every test of every package
           that links it runs again after any change. pkg/ui/mac/offers_mac.h and stacks_mac.c show how to do without.
           Programs of tests don't count.
  kinds    a package in apps/ whose package.blood doesn't begin with its kind, as `/// Part: …`, or that uses one of
           its app that its kind may not use, or that has the name of a package in pkg/, which it would hide. Words that
           ask the system or have an `on`, and an `on` that takes more than three things beside its message and `cmds`
  room     in apps/, a folder with more than 10 files side by side, a file of more than 400 lines, or more than three files
           of tests among the others of a full folder. Tests don't count otherwise.
  joint    a window, a block or a `main` with more than three flows beside the files that each joint has, or whose `State`
           has more than 30 fields, or 60 with those of the structs of the joint that it holds, or a
           line there that writes into the state of a part. scripts/shape.py lists these files.
  near     a package below that a file names in full: in `miso_code.client` it is `changes.State`. Once for each file.
  docs     a file, command, option, environment variable or name in the code that README.md or docs/ mentions and
           that doesn't exist, a command of ./b that ./b help or docs/TOOLS.md leaves out, or a block of Blood code there, which nothing compiles: name a file instead

./b style --shrink lowers the allowance to what is left, for `reach` only with --reach. Nothing raises it.
"""
import collections
import json
import pathlib
import re
import subprocess
import sys

import doc_claims
import engine_files
import reach
import shape
import shared_numbers

UNCACHED = re.compile(r"^(?!\s*//).*(\b_?_?asm(?:__)?\b|__attribute__\(\((?:constructor|destructor)|\+\s*\(void\)\s*(?:load|initialize)\b)", re.M)

ROOT = pathlib.Path(__file__).resolve().parent.parent
STRUCTURE = ROOT / "docs/STRUCTURE.md"
ALLOWANCE = ROOT / "scripts/style-allowance.json"
# The engine follows upstream.
NOT_OURS = ("pkg/ui/", "pkg/abi/")
WIDEST = 120
MOST_PARAMS = 8
TOPS = ("apps", "plugins", "pkg", "tools")
# Single packages of an app that a gallery shows as well, and why.
SHOWN = {
    ("apps/pixelbook", "plugins/file-explorer/client/layouts"): "its pages were made when these were in the kit, and nothing else shows them",
}
# What is in pkg/ although fewer than two apps need it, and why.
ALONE = {
    "pkg/appkit": "only the kit's tests use it",
    "pkg/remote/proof": "only tests use it, of every app with a server",
    "pkg/chance": "only tests use it, of whatever takes random steps",
    "pkg/shell/far": "the way to shells that end with their app, beside the one to those that go on",
    "pkg/shell/live": "the server for all apps runs its shells with it too",
    "pkg/shell/server": "a program, which apps start and none uses",
    "pkg/remote/lasting": "the servers of the terminal and the File Explorer are about to use it as well",
    "pkg/interface_icons": "symbols for any app, though only the File Explorer needs one so far",
}
# The gallery: what its alerts ask about is made up.
SHOWS = {"apps/pixelbook"}
# Enums of which a place picks a few, like numbers or words: a new one changes nothing for the others.
PICKED = {"HighlightRole", "Icon", "Key", "Language", "Symbol"}
# What a package of pkg/ is. In an app its kind says it, see `kind`.
KINDS = {
    "pkg/core": "model", "pkg/settings": "model", "pkg/terminal": "model", "pkg/text": "model",
    "pkg/wording": "model",
    "pkg/block": "screens",
    "pkg/brand": "screens", "pkg/diff": "screens", "pkg/editor": "screens", "pkg/material_icons": "screens",
    "pkg/interface_icons": "screens", "pkg/file_icons": "screens", "pkg/kit": "screens", "pkg/quitting": "screens", "pkg/pierre_icons": "screens", "pkg/ui": "screens",
    "pkg/trial": "live", "pkg/chance": "live",
    "pkg/updates": "model", "pkg/updates/live": "live", "pkg/updates/notice": "screens",
    "pkg/bell": "live", "pkg/disk": "live", "pkg/private_files": "live", "pkg/remote": "live", "pkg/remote/proof": "model",
    "pkg/remote/lasting": "live",
    "pkg/file_names": "model", "pkg/file_names/live": "live",
    "pkg/shell": "model", "pkg/shell/kept": "model", "pkg/shell/client": "live", "pkg/shell/server": "live", "pkg/shell/far": "live", "pkg/shell/live": "live", "pkg/shell/tab": "screens", "pkg/settings/files": "live", "pkg/settings/rows": "screens", "pkg/settings/window": "screens", "pkg/settings/page_icons": "screens", "pkg/worker": "live",
}
CRASH_TESTER = "plugins/file-explorer/server/crash-tester"
# The sides of an app, by the first folder in it. The two ends only know what is in `shared`, so that they can be two
# programs, and even on two computers.
# `samples` plays the server for the client. Only `main` and tests use it, and it takes the book of the server.
SIDES = {"client": {"client", "shared"}, "server": {"server", "shared"}, "shared": {"shared"}, "samples": {"samples", "server", "shared"}}
MAY_USE = {"model": {"model"}, "screens": {"model", "screens"}, "live": {"model", "live"}}
# The lines of blood lint that count.
COUNTED = re.compile(r": (?:warning lint\[|advice lint\[(?:unused_needs|unused_fails)\])")
# What the code of a package that needs a capability names. `std.sys.Host` is all of the system but the network.
NEEDS = {
    "Clock": r"\bstd\.sys\.(?:\w*Clock|Host)\b", "Env": r"\bstd\.sys\.(?:\w*Env|Host)\b",
    "Fs": r"\bstd\.sys\.(?:\w*Fs|FsSys|Host)\b", "Net": r"\bstd\.sys\.\w*Net\b|\bhttp\.",
    "Process": r"\bstd\.sys\.(?:\w*Process|Host)\b", "Random": r"\bstd\.sys\.\w*Random\b",
    "Scheduler": r"\bstd\.tasks\b|\bScheduler\b", "Stdio": r"\bstd\.sys\.(?:\w*Stdio|Host)\b|\bdbg\(",
}
OUTSIDE = re.compile(r"\bstd\.sys\.(?:\w*(?:Clock|Env|Fs|Net|Process|Random|Stdio)|FsSys|Host|command|(?:read|write|spawn)\w*)\b"
                     r"|\bstd\.(?:process|tasks)\b|\bhttp\.\w+")


def ours(path):
    return path.startswith(tuple(f"{top}/" for top in TOPS)) and not path.startswith(NOT_OURS)


def package(path):
    """The package that a path belongs to: the nearest folder above it with a package.blood."""
    parts = path.split("/")
    for depth in range(min(len(parts), 5), 2, -1) if not path.startswith(NOT_OURS) else ():
        where = "/".join(parts[:depth])
        if (ROOT / where / "package.blood").is_file():
            return where
    return "/".join(parts[:2])


def in_feature(where):
    return where.startswith(("apps/", "plugins/")) and where.count("/") > 1


def is_app(where):
    return where.startswith(("apps/", "plugins/")) and where.count("/") == 1


def side(where):
    """`client`, `server`, `shared` or `samples`, for a package in one of these folders of an app. The crash tester is of both ends."""
    if where == CRASH_TESTER:
        return None
    first = where.split("/")[2] if in_feature(where) else None
    return first if first in SIDES else None


def kind(where):
    """What a package may reach: `model` nothing outside, `screens` no live package, `live` no screens. In an app the first
    line of its package.blood says it. A joint is free, as it puts the others together, and so is a line: one of a window needs its handle."""
    if not where.startswith(("apps/", "plugins/")):
        return KINDS.get(where)
    manifest = ROOT / where / "package.blood"
    said = shape.kind(manifest) if manifest.is_file() else None
    if side(where) == "server":
        return None if said == "Joint" else "live"
    if said == "Tool":
        return "screens" if side(where) == "client" else "model"
    return {"Words": "model", "Model": "model", "Part": "screens", "Subject": "live"}.get(said)


def manifests():
    """The package.blood of each package. The parts of ui count as ui."""
    files = sorted(file for top in TOPS for file in (ROOT / top).rglob("package.blood"))
    found = {file.parent.relative_to(ROOT).as_posix(): file for file in files}
    return {where: file for where, file in found.items() if where == package(where)}


def called(manifest):
    return re.search(r'\bname: "([\w.]+)"', re.sub(r"//.*", "", manifest.read_text()))[1]


def split(source):
    """The source without comments and without the words in strings, both as long as they were or
    shorter, and the numbers of the lines that lie inside a triple-quoted string."""
    out, inside, line, i = [], set(), 1, 0
    # What we are in: code (with its open braces), a string or a triple-quoted string.
    stack = [["code", 0]]
    while i < len(source):
        c, state = source[i], stack[-1]
        if c == "\n":
            line += 1
            if any(s[0] == '"""' for s in stack):
                inside.add(line)
            out.append(c)
            i += 1
        elif state[0] == "code":
            char = re.match(r"'(\\u\{[0-9A-Fa-f]+\}|\\.|[^\\'\n])'", source[i:i + 14]) if c == "'" else None
            raw = re.match(r'r(#*)".*?"\1', source[i:], re.S) if c == "r" and not source[i - 1:i].isalnum() else None
            if raw:
                out.append('""' + "\n" * raw[0].count("\n"))
                inside.update(range(line + 1, line + raw[0].count("\n") + 1))
                line += raw[0].count("\n")
                i += raw.end()
            elif source.startswith("//", i):
                end = source.find("\n", i)
                i = len(source) if end < 0 else end
            elif char:
                out.append("' '")
                i += char.end()
            elif c == '"':
                quote = '"""' if source.startswith('"""', i) else '"'
                stack.append([quote])
                out.append(quote)
                i += len(quote)
            else:
                if c == "{":
                    state[1] += 1
                elif c == "}":
                    state[1] -= 1
                    if state[1] < 0:
                        stack.pop()
                out.append(c)
                i += 1
        elif source.startswith(state[0], i):
            out.append(state[0])
            i += len(state[0])
            stack.pop()
        elif source.startswith("${", i):
            stack.append(["code", 0])
            out.append("${")
            i += 2
        elif c == "\\" and source[i + 1:i + 2] != "\n":
            i += 2
        else:
            i += 1
    return "".join(out), inside


def parameters(code):
    """Each function with its line and how many parameters it takes. The ones of a closure type don't count."""
    for m in re.finditer(r"^[ \t]*(?:@\w+(?:\([^)\n]*\))? )*(?:pub |priv )?fn ([\w.]+)", code, re.M):
        i, angle = m.end(), 0
        while i < len(code) and (angle > 0 or code[i] != "("):
            angle += {"<": 1, ">": -1}.get(code[i], 0)
            i += 1
        depth, count, start, closure = 0, 0, True, False
        while i < len(code):
            c = code[i]
            if c in "([{":
                depth += 1
            elif c in ")]}":
                depth -= 1
                if depth == 0:
                    break
            if c == "|" and depth == 1:
                closure = not closure
            if closure:
                pass
            elif depth == 1 and c in ",\n(":
                start = True
            elif start and depth == 1 and not c.isspace():
                count += 1
                start = False
            i += 1
        yield m[1], code.count("\n", 0, m.start()) + 1, count


def bare_items(sources):
    """The items with neither `pub` nor `priv` that should have one, by package. `sources` has the code by path."""
    wrong = collections.defaultdict(list)
    files, abroad = collections.Counter(), collections.defaultdict(set)
    for path, code in shape.near(sources, map(called, manifests().values())).items():
        files.update(set(re.findall(r"\w+", code)))
        for name in re.findall(r"\w+(?:\.\w+)+", code):
            parts = name.split(".")
            for end in range(2, len(parts) + 1):
                abroad[".".join(parts[:end])].add(package(path))
    item = re.compile(r"^(?:@\w+(?:\([^)\n]*\))? )*(?:linear )?(?:fn|struct|enum|const|type|trait) ([\w.]+)", re.M)
    for path, code in sources.items():
        if path.endswith("_tests.blood"):
            continue
        namespace = re.search(r"^namespace ([\w.]+)", code, re.M)
        for m in item.finditer(code):
            where = f"{path}:{code.count(chr(10), 0, m.start()) + 1}: {m[1]}"
            if m[1] == "main":
                continue
            if namespace and abroad[f"{namespace[1]}.{m[1]}"] - {package(path)}:
                wrong[package(path)].append(f"{where} is used by another package: make it `pub`")
            elif m[0].split()[-2] in ("fn", "const") and files[m[1].split(".")[-1]] == 1:
                wrong[package(path)].append(f"{where} is used only in its file: make it `priv`")
    return wrong


def namespace_of(code):
    found = re.search(r"^namespace ([\w.]+)", code, re.M)
    return found[1] if found else ""


def of_tests(sources):
    """The names that an app's code takes from files that its build leaves out, by package."""
    item = re.compile(r"^(?:@\w+(?:\([^)\n]*\))? )*(?:pub )?(?:linear )?(fn|struct|enum|const) (\w+)\b(?!\.)", re.M)
    wrong, kept, tests = collections.defaultdict(list), collections.defaultdict(set), collections.defaultdict(dict)
    for path, code in sources.items():
        for m in item.finditer(code):
            if path.endswith("_tests.blood"):
                tests[namespace_of(code)][m[2]] = m[1]
            else:
                kept[namespace_of(code)].add(m[2])
    # A bare word can be a local value, or a case of an enum.
    after = {"fn": r"\(", "const": r"\b", "struct": r"(?:\.| \{)", "enum": r"\."}
    for path, code in sources.items():
        if path.endswith("_tests.blood"):
            continue
        space = namespace_of(code)
        for name in sorted(tests[space].keys() - kept[space]):
            # The file's own parameter or local value of that name.
            if re.search(rf"(?<![\w.]){name}: |\blet (?:mut )?{name}\b", code):
                continue
            for m in re.finditer(rf"(?<![\w.]){name}{after[tests[space][name]]}", code):
                line = code.count("\n", 0, m.start()) + 1
                wrong[package(path)].append(f"{path}:{line}: only a _tests.blood file has {name}")
    return wrong


def bare_fields(path, code):
    """The fields of public structs that don't say whether other packages may use them."""
    code = code.replace("->", "  ")
    for m in re.finditer(r"\bpub struct (\w+)[^{;\n]*\{", code):
        depth, start, i = 0, True, m.end()
        while i < len(code) and (depth or code[i] != "}"):
            c = code[i]
            if start and not depth and (c.isalnum() or c == "_"):
                field = re.match(r"(\w+):", code[i:])
                if field:
                    where = f"{path}:{code.count(chr(10), 0, i) + 1}: {m[1]}.{field[1]}"
                    yield f"{where} is open to every package: make it `pub` or `priv`"
                start = False
            depth += {"(": 1, "[": 1, "{": 1, "<": 1, ")": -1, "]": -1, "}": -1, ">": -1}.get(c, 0)
            start = start or not depth and c in ",\n"
            i += 1


def enums(code):
    """The enums of a file as (name, its cases)."""
    for m in re.finditer(r"\benum (\w+)[^{;\n]*\{", code):
        cases, depth, i = [], 0, m.end()
        while i < len(code) and (depth or code[i] != "}"):
            case = re.match(r"[A-Z]\w*", code[i:i + 80]) if not depth and not code[i - 1].isalnum() else None
            if case:
                cases.append(case[0])
                i += case.end()
                continue
            depth += {"(": 1, "[": 1, "{": 1, ")": -1, "]": -1, "}": -1}.get(code[i], 0)
            i += 1
        yield m[1], cases


def matches(code):
    """The arms of each `match`, as (where its pattern starts, the pattern)."""
    for m in re.finditer(r"\bmatch\b(?! *[:=,)])", code):
        depth, i = 0, m.end()
        while i < len(code) and (depth or code[i] != "{"):
            depth += {"(": 1, "[": 1, ")": -1, "]": -1}.get(code[i], 0)
            i += 1
        arms, start, i = [], i + 1, i + 1
        while i < len(code) and (depth or code[i] != "}"):
            c = code[i]
            if not depth and code.startswith("=>", i):
                arms.append((start + len(code[start:i]) - len(code[start:i].lstrip()), code[start:i].strip()))
                i += 1
            # A pattern goes on in a line that starts with `|`.
            elif not depth and c in ",\n" and not re.match(r"\s*\|(?!\|)", code[i + 1:i + 200]):
                start = i + 1
            depth += {"(": 1, "[": 1, "{": 1, ")": -1, "]": -1, "}": -1}.get(c, 0)
            i += 1
        yield arms


def hidden_cases(path, code, known, foreign):
    """The places that would hide a new case of an enum. `known` has the cases of each of our enums, `foreign` those of
    the engine's and of the language. A `match` that fits one of those is left alone, and so are pairs."""
    for n, line in enumerate(code.split("\n")):
        if re.search(r"!\([^()]* is \.\w+(?:\([^()]*\))?(?: \|(?!\|)|(?: \|\|) [^()]* is \.)", line):
            yield f"{path}:{n + 1}: a `!` before several cases: match them all"
    for arms in matches(code):
        named = {name for _, pattern in arms for name in re.findall(r"(?:^|\| *|\s)\.([A-Z]\w*)", flat(pattern).split(" if ")[0])}
        if not named or any(named <= cases for cases in foreign):
            continue
        fits = sorted({name for name, cases in known if named <= cases} - PICKED)
        for at, pattern in arms:
            if fits and re.fullmatch(r"(?:move |mut )?(?:_|[a-z]\w*)", pattern):
                line = code.count("\n", 0, at) + 1
                yield f"{path}:{line}: `{pattern}` stands for cases of {' or '.join(fits[:3])}: name them"


# What can fail outside the app.
FALLIBLE = re.compile(r"\b(?:std\.sys\.(?:Fs|Net|Poll|Process|Random)\.\w+|std\.sys\.(?:(?:read|write)_|spawn)\w*|private_files\.\w+"
                      r"|std\.json\.decode(?:<[^()]*?>)?)\(")
# What comes after `??` or `=>` and still says what happened.
SAID = re.compile(r"\s*(?:fail\b|return (?:\.Err\b|\.(?!None\b)[A-Z])|\.(?!None\b)[A-Z]|\{|\?)")


def has_reason(lines, n):
    """Whether a comment in words is on line n, counted from 0, or on one of the two above."""
    for at in range(max(0, n - 2), n + 1):
        note = re.search(r"(?:^\s*|\s)//+(.*)", lines[at])
        if note and re.search(r"[A-Za-z’']+,? [A-Za-z’']+,? [A-Za-z’']+", note[1]):
            return True
    return False


def asks(sources, texts):
    """The alerts and dialogs that name no test for a late answer, or one that isn't there. `texts` has the
    files with their comments."""
    tests = collections.defaultdict(set)
    for path, text in texts.items():
        tests["/".join(path.split("/")[:2])].update(re.findall(r'^(?:@.* )?test "((?:[^"\\]|\\.)*)"', text, re.M))
    for path, code in sources.items():
        home = "/".join(path.split("/")[:2])
        if path.endswith("_tests.blood") or "/samples/" in path or home in SHOWS:
            continue
        lines = texts[path].split("\n")
        for m in re.finditer(r"\bui\.Alert\.new\b|\bkit\.dialog\(", code):
            n = code.count("\n", 0, m.start())
            above = n
            while above and lines[above - 1].lstrip().startswith("//"):
                above -= 1
            note = " ".join(line.strip().lstrip("/").strip() for line in lines[above:n])
            named = re.findall(r'Answered late: "((?:[^"\\]|\\.)*)"', note)
            for name in named:
                if name not in tests[home]:
                    yield path, f"{path}:{n + 1}: {home} has no test \"{name}\""
            if not named and not re.search(r"\bOnly tells\.", note):
                yield path, f"{path}:{n + 1}: name the test that answers this late: `// Answered late: \"…\"`, or `// Only tells.`"


def dropped(path, source, code):
    """The failures that turn into nothing without a reason beside them."""
    lines = source.split("\n")
    places = [m.start() for m in re.finditer(r"\blet _ = \(?try\b|\?\? \(\)", code)]
    places += [m.start() for m in re.finditer(r"\b(?:IoError|Nonzero) \{[^{}]*\} =>", code) if not SAID.match(code, m.end())]
    for m in FALLIBLE.finditer(code):
        at, deep = m.end(), 1
        while at < len(code) and deep:
            deep += {"(": 1, ")": -1}.get(code[at], 0)
            at += 1
        rest = re.compile(r"\s*\)*\s*\?\?").match(code, at)
        # A sentence is told. Text that can't be read as JSON gives nothing: that is what such a function is for.
        is_told = re.match(r'\s*return ""', code[rest.end():]) and re.search(r'\?\? return "\w', lines[code.count("\n", 0, at)]) if rest else False
        is_told = is_told or rest and code.startswith(" return tools.common.stop(", rest.end())
        is_reader = m[0].startswith("std.json") and rest and code.startswith(" return .None", rest.end())
        if rest and not (SAID.match(code, rest.end()) or is_told or is_reader):
            places.append(rest.end())
    for n in sorted({code.count("\n", 0, at) for at in places}):
        if not has_reason(lines, n):
            yield f"{path}:{n + 1}: a failure is dropped: tell it, handle it, or say in a comment why nothing is lost"


def pipes(path, code):
    """The closures and closure types between pipes. Where a value or a type can start, a pipe is nothing else."""
    for m in re.finditer(r"(?<!\|)\|", code):
        before = code[:m.start()].rstrip()[-8:]
        if before.endswith(tuple("(,=:{[<;")) or re.search(r"[-=]>$|\b(?:return|move)$", before):
            words = code[m.start():code.find("|", m.end()) + 1]
            yield f"{path}:{code.count(chr(10), 0, m.start()) + 1}: write {' '.join(words.split())} with an arrow"


def worded(path, code):
    for m in re.finditer(r"\bResult<[^;{}\n]*, str>", code):
        yield f"{path}:{code.count(chr(10), 0, m.start()) + 1}: an error that is only a sentence: use an enum"


def flat(pattern):
    """A pattern without what is inside its brackets."""
    while True:
        less = re.sub(r"\([^()]*\)|\{[^{}]*\}|\[[^\[\]]*\]", "", pattern)
        if less == pattern:
            return pattern
        pattern = less


def listed_cases(sources):
    """The lists that a new case of an enum would be missing from, as (path, message)."""
    enums = {}
    for code in sources.values():
        for m in re.finditer(r"\benum (\w+) \{([^{}()]*)\}", code):
            cases = frozenset(re.findall(r"\w+", re.sub(r"//.*", "", m[2])))
            if len(cases) > 2:
                enums[cases] = m[1]
    for path, code in sources.items():
        if is_app(package(path)) or path.endswith("_tests.blood"):
            continue
        for m in re.finditer(r"\[([\w.,\s]+)\]", code):
            cases = [name.split(".")[-1] for name in m[1].replace(",", " ").split()]
            name = enums.get(frozenset(cases))
            if name and len(set(cases)) == len(cases):
                line = code.count("\n", 0, m.start()) + 1
                yield path, f"{path}:{line}: a list of all cases of {name}: use `{name}.values()`"


def table(heading):
    """The rows of the table in docs/STRUCTURE.md whose second heading is `heading`, by package. Rows of one package add up."""
    rows, reading = {}, False
    for line in STRUCTURE.read_text().split("\n"):
        cells = [c.strip() for c in line.strip("|").split("|")] if line.startswith("|") else []
        if cells[:1] == ["Package"]:
            reading = heading in cells
        elif not cells:
            reading = False
        elif reading and cells[0].startswith("`"):
            name = cells[0].strip("`")
            rows[name] = f"{rows[name]}, {cells[-1]}" if name in rows else cells[-1]
    if not rows:
        sys.exit(f"style: no table with {heading} in {STRUCTURE.relative_to(ROOT)}")
    return rows


def names(cell):
    return re.findall(r"`([\w.-]+)`|\b(files)\b", cell)


def declared(manifest, field):
    """The packages of this workspace that a package.blood names in `field`. The parts of ui count as ui."""
    code = re.sub(r"//.*", "", manifest)
    listed = re.search(r"\b(?<!_)" + field + r": \[(.*?)\]\n|\b(?<!_)" + field + r": \[(.*?)\]", code + "\n", re.S)
    found = set()
    for dep in re.findall(r"Dep \{([^{}]*)\}", listed[0]) if listed else []:
        if "source:" not in dep:
            name = re.search(r'name: "([\w.]+)', dep)[1]
            found.add("ui" if name.startswith("ui.") else name)
    return found


def crosses(mine, theirs):
    """Whether a package of one kind may not use one of the other."""
    return theirs not in MAY_USE.get(mine, {theirs})


def layout():
    """The packages that are in the wrong folder or have another name than their folder, by package."""
    wrong, files = collections.defaultdict(list), manifests()
    where_is = {called(file): where for where, file in files.items()}
    for where, file in files.items():
        name = where.split("/", 1)[1].replace("/", ".").replace("-", "_")
        # pkg/terminal and pkg/text have those names, and `code` and `blocks` are what many a variable is called.
        if where.startswith(("plugins/terminal", "apps/text", "apps/code", "apps/blocks")):
            name = "miso_" + name
        if where.startswith("tools/"):
            name = "tools." + name
        if called(file) != name:
            wrong[where].append(f"{where} is called `{called(file)}`: its path makes it `{name}`")
        if where.startswith(("apps/", "plugins/")) and where.count("/") > 2 and not side(where) and where != CRASH_TESTER \
                and where.split("/")[-1] not in ("screens", "live"):
            wrong[where].append(f"{where}: a feature has only `screens` and `live` in it, and its model beside them")
    for folder in sorted(ROOT.iterdir()):
        if folder.is_dir() and folder.name not in (*TOPS, "build") and not folder.name.startswith("."):
            if any(folder.rglob("*.blood")):
                wrong[folder.name].append(f"{folder.name}/: packages are in apps/APP, plugins/PLUGIN, pkg/ or tools/")

    def app(where):
        return where.split("/")[1] if where.startswith(("apps/", "plugins/")) else None

    users = collections.defaultdict(set)
    for where, manifest in files.items():
        text = manifest.read_text()
        # Who names a package that isn't there hears it from ./b check.
        deps, tests = (
            {where_is[name] for name in declared(text, field) if name in where_is} for field in ("deps", "test_deps")
        )
        for target in sorted(deps | tests):
            if app(target) not in (None, app(where)) and (where, target) not in SHOWN:
                wrong[where].append(f"{where} uses {target}, which belongs to {app(target)}")
        for target in deps:
            users[target].add(where)
    for where in files:
        if not where.startswith("pkg/"):
            continue
        apps, seen, left = set(), {where}, [where]
        while left:
            for user in users[left.pop()] - seen:
                seen.add(user)
                left.append(user)
                apps.add(app(user))
        apps = sorted(apps - {None})
        if len(apps) < 2 and where not in ALONE:
            only = f"only {apps[0]} needs it: move it to apps/{apps[0]}" if apps else "no app needs it"
            wrong[where].append(f"{where}: {only}, or say in ALONE why not")
        elif len(apps) > 1 and where in ALONE:
            wrong[where].append(f"{where}: {' and '.join(apps)} need it now: take it out of ALONE")
    for where in sorted(set(ALONE) - set(files)):
        wrong[where].append(f"{where}: ALONE names it, and it isn't there")
    return wrong


def granted(text):
    """The capabilities in the first `caps` of a text, or None without one."""
    listed = re.search(r"(?<!_)\bcaps: \[([^\]]*)\]", text)
    return set(re.findall(r"\.(\w+)", listed[1])) if listed else None


def capabilities(sources):
    """What is wrong with the capabilities in each package.blood, as (package, message)."""
    texts = {where: re.sub(r"//.*", "", file.read_text()) for where, file in manifests().items()}
    dep = re.compile(r"\bDep \{([^{}]*)\}")
    own = {called(ROOT / where / "package.blood"): granted(dep.sub("", text)) for where, text in texts.items()}
    for where, text in texts.items():
        if not ours(where + "/"):
            continue
        caps = granted(dep.sub("", text))
        if caps is None:
            yield where, f"{where}/package.blood has no `caps`: say what it may do, or `caps: []`"
            continue
        passed = set()
        for one in dep.findall(re.split(r"\btest_deps: \[", text)[0]):
            name, given = re.search(r'name: "([\w.]+)"', one)[1], granted(one) or set()
            passed |= given
            for cap in sorted(given - (own.get(name) or set())) if name in own else ():
                yield where, f"{where}/package.blood gives `{name}` .{cap}, which that one doesn't ask for"
        code = "\n".join(code for path, code in sources.items() if package(path) == where)
        for cap in sorted(caps - passed):
            if not re.search(NEEDS[cap], code):
                yield where, f"{where}/package.blood has .{cap}, which nothing in it uses"


def is_plain(where, folder):
    """Whether a folder of a package only sorts files, and has no namespace of its own."""
    return all(
        f"\nnamespace {called(ROOT / where / 'package.blood')}\n" in "\n" + path.read_text()
        for path in (ROOT / where / folder).rglob("*.blood") if not path.name.endswith("_tests.blood")
    )


def uses():
    """What is wrong with who uses whom, by package and rule."""
    asked = subprocess.run(
        [ROOT / "b", "map", *(top for top in TOPS if (ROOT / top).is_dir()), "--deps", "--json", "--limit", "100000"], capture_output=True, text=True
    )
    if asked.returncode:
        sys.exit(f"style: blood map did not run\n{(asked.stdout + asked.stderr)[-2000:]}")
    wrong, used = collections.defaultdict(list), collections.defaultdict(set)
    where_is = {called(file): where for where, file in manifests().items()}
    name_of = {where: name for name, where in where_is.items()}
    order = {where: [a or b for a, b in names(cell)] for where, cell in table("Folders").items()}
    for edge in json.loads(asked.stdout)["deps"]:
        source, target = edge["from"], edge["to"]
        if not ours(source + "/") or package(target) not in name_of:
            continue
        where = package(source)
        if package(target) != where:
            used[where].add(name_of[package(target)])
            continue
        if where.startswith(("apps/", "plugins/")) and where not in order:
            continue
        folders = [(path.split("/") + ["files"])[where.count("/") + 1] for path in (source, target)]
        folders = ["files" if f not in order.get(where, []) and is_plain(where, f) else f for f in folders]
        missing = [f for f in folders if f not in order.get(where, [])]
        if missing:
            wrong[where].append(f"{where}: docs/STRUCTURE.md has no place for `{missing[0]}`")
        elif order[where].index(folders[0]) > order[where].index(folders[1]):
            wrong[where].append(f"{source} uses {target}, which is above it")
    for where, folders in order.items():
        for folder in folders:
            if not list((ROOT / where).glob("*.blood" if folder == "files" else f"{folder}/**/*.blood")):
                wrong[where].append(f"{where}: docs/STRUCTURE.md lists `{folder}`, which isn't there")
    listed = table("Uses")
    for where, manifest in manifests().items():
        if not ours(where + "/"):
            continue
        deps, tests = (declared(manifest.read_text(), field) for field in ("deps", "test_deps"))
        for name in sorted(deps - used[where]):
            wrong[where].append(f"{where}/package.blood names `{name}`, which only its tests use, if anything")
        # A package of an app needs no row: its kind says what it may use. A tool uses what it likes.
        if where.startswith(("apps/", "plugins/", "tools/")) and where not in listed:
            continue
        if {a for a, _ in names(listed.get(where, ""))} != deps | tests:
            wrong[where].append(f"{where}: docs/STRUCTURE.md and package.blood name different packages")
    crossed = collections.defaultdict(list)
    for where, targets in used.items():
        for name in sorted(targets):
            if crosses(kind(where), kind(where_is[name])):
                crossed[where].append(f"{where} is a {kind(where)} package and uses `{name}`")
            there = side(where_is[name])
            if side(where) and there and there not in SIDES[side(where)]:
                crossed[where].append(f"{where} is of the {side(where)} and uses `{name}`, which is of the {there}")
    return wrong, crossed


def outside(path, code):
    """The lines that reach files, processes or the network from a model or a screen."""
    if kind(package(path)) in ("model", "screens"):
        for m in OUTSIDE.finditer(code):
            yield f"{path}:{code.count(chr(10), 0, m.start()) + 1}: `{m[0]}` belongs to the live part"


def warnings(text):
    """The warnings of blood lint about our packages, as (package, line). Some name a place in a file, and others only the
    test or the function, whose name starts with its package."""
    where_is = {called(file): where for where, file in manifests().items()}
    for line in sorted(set(text.split("\n"))):
        if not COUNTED.search(line):
            continue
        place = re.match(r"([^\s:]+\.blood):\d+:\d+: \w+ lint\[", line)
        # A name can have a dot or a colon of its own later on.
        parts = re.match(r"[\w.]*", line)[0].split(".")
        name = next((n for n in (".".join(parts[:end]) for end in range(len(parts), 0, -1)) if n in where_is), None)
        if place:
            if ours(place[1]):
                yield package(place[1]), line
        elif not name:
            sys.exit(f"style: can't tell which package this warning is about: {line}")
        elif ours(where_is[name] + "/"):
            yield where_is[name], line


def linted():
    """What blood lint says of the whole workspace."""
    lint = subprocess.run([ROOT / "b", "lint"], capture_output=True, text=True)
    text = lint.stdout + lint.stderr
    # What the compiler refuses isn't linted.
    if "lint[" not in text and lint.returncode or re.search(r"^\[\w+\] rejected ", text, re.M):
        sys.exit(f"style: blood lint did not run\n{text[-2000:]}")
    return text


def findings(with_reach):
    found, sources, texts, engine = collections.defaultdict(list), {}, {}, {}
    # What the engine and the language name. The tests of the engine have enums that nothing else sees.
    foreign = [frozenset(two) for two in (("Some", "None"), ("Ok", "Err"), ("Less", "Equal", "Greater"))]
    for top in TOPS:
        for file in sorted((ROOT / top).rglob("*.blood")):
            path = file.relative_to(ROOT).as_posix()
            if not ours(path):
                if not path.endswith("_tests.blood"):
                    engine[path] = split(file.read_text())[0]
                    foreign += [frozenset(cases) for _, cases in enums(engine[path])]
                continue
            source = file.read_text()
            code, prose = split(source)
            sources[path], texts[path] = code, source
            found[package(path), "pipes"] += pipes(path, code)
            for n, (line, bare) in enumerate(zip(source.split("\n"), code.split("\n")), 1):
                comment = line.lstrip().startswith("//")
                if len(line) > WIDEST and n not in prose and (comment or len(bare) > WIDEST):
                    found[package(path), "long"].append(f"{path}:{n}: {len(line)} characters")
            if not path.endswith("_tests.blood"):
                if "/samples/" not in path:
                    found[package(path), "dropped"] += dropped(path, source, code)
                found[package(path), "worded"] += worded(path, code)
                found[package(path), "layers"] += outside(path, code)
                if not is_app(package(path)):
                    found[package(path), "fields"] += bare_fields(path, code)
            for name, n, count in parameters(code):
                if count > MOST_PARAMS:
                    found[package(path), "params"].append(f"{path}:{n}: {name} takes {count} parameters")
    shipped = {path: code for path, code in sources.items() if not path.endswith("_tests.blood")}
    known = [(name, frozenset(cases)) for code in shipped.values() for name, cases in enums(code)]
    for path, code in shipped.items():
        found[package(path), "cases"] += hidden_cases(path, code, known, foreign)
    for path, message in asks(sources, texts):
        found[package(path), "asks"].append(message)
    for path, message in listed_cases(sources):
        found[package(path), "cases"].append(message)
    for where, all_ in bare_items(sources).items():
        found[where, "bare"] += all_
    for where, all_ in of_tests(sources).items():
        found[where, "tests"] += all_
    for where, line in capabilities(shipped):
        found[where, "caps"].append(line)
    for path, line in shared_numbers.wrong(ROOT, TOPS, package, enums):
        found[package(path), "numbers"].append(line)
    for top in TOPS:
        for file in sorted((ROOT / top).rglob("*")):
            path = file.relative_to(ROOT).as_posix()
            if file.suffix not in shared_numbers.SUFFIXES or shared_numbers.TESTS.search(path):
                continue
            text = file.read_text()
            for m in UNCACHED.finditer(text):
                line = text.count("\n", 0, m.start(1)) + 1
                found[package(path), "cached"].append(f"{path}:{line}: with `{m[1]}` no test that links it is cached")
    if with_reach:
        told = reach.promised((ROOT / "docs/SERVICES.md").read_text())
        for where, line in reach.wrong(ROOT, sources, package, is_app, engine, told):
            found[where, "reach"].append(line)
    for where, line in warnings(linted()):
        found[where, "lint"].append(line)
    for rule, wrong in zip(("uses", "layers"), uses()):
        for where, all_ in wrong.items():
            found[where, rule] += sorted(set(all_))
    for where, all_ in layout().items():
        found[where, "layout"] += all_
    files = manifests()
    where_is = {called(file): where for where, file in files.items()}
    named = {
        where: {where_is[name] for name in declared(file.read_text(), "deps") if name in where_is}
        for where, file in files.items()
    }
    inside = {path: code for path, code in sources.items() if path.startswith(("apps/", "plugins/"))}
    whole = {path: texts[path] for path in inside}
    for rule, wrong in (
        ("kinds", [*shape.packages(files, named), *shape.hidden(files, called), *shape.told(inside, files)]), ("room", shape.room(whole, package)),
        ("joint", [*shape.joints(inside, files), *shape.pokes(inside, files, called)]), ("near", shape.far_names(inside, files, called, package)),
    ):
        for where, line in wrong:
            found[where, rule].append(line)
    found["docs", "docs"] += dict.fromkeys(doc_claims.wrong(ROOT))
    for wrong in engine_files.differences(engine_files.upstream()):
        found["pkg/ui", "engine"].append(wrong)
    return found


def main():
    with_reach = "--reach" in sys.argv[1:]
    found = findings(with_reach)
    allowed = json.loads(ALLOWANCE.read_text()) if ALLOWANCE.exists() else None
    now = collections.defaultdict(dict)
    for (where, rule), all_ in sorted(found.items()):
        now[where][rule] = len(all_)
    if "--shrink" in sys.argv[1:]:
        if allowed is not None:
            now = {
                where: {
                    rule: n if rule == "reach" and not with_reach else min(n, now.get(where, {}).get(rule, 0))
                    for rule, n in rules.items()
                }
                for where, rules in allowed.items()
            }
        left = {where: {r: n for r, n in rules.items() if n} for where, rules in now.items()}
        ALLOWANCE.write_text(json.dumps({w: r for w, r in left.items() if r}, indent=2, sort_keys=True) + "\n")
        allowed = json.loads(ALLOWANCE.read_text())
    failed = False
    allowed = allowed or {}
    for (where, rule), all_ in sorted(found.items()):
        limit = allowed.get(where, {}).get(rule, 0)
        if len(all_) > limit:
            failed = True
            print("\n".join(all_))
            print(f"style: {where} has {len(all_)} of `{rule}`, {limit} allowed\n")
    total = sum(len(all_) for all_ in found.values())
    room = sum(n for rules in allowed.values() for rule, n in rules.items() if with_reach or rule != "reach")
    if failed:
        sys.exit(1)
    print(f"ok: style, {total} left of {room} allowed")
    if total < room:
        print("Lower the allowance with ./b style --shrink")


if __name__ == "__main__":
    main()
