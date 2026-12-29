#!/usr/bin/env python3
"""The shape of the packages in apps/, as docs/STRUCTURE.md tells it: the rules `kinds`, `room`, `joint` and `near` of ./b style.
Without an argument, or with the folder of an app, this prints ./b tree: every package with the first line of its
package.blood, which begins with its kind."""
import collections
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
# What a package of each kind may use of its own app.
MAY_USE = {
    "Words": {"Words"},
    "Tool": {"Words", "Tool"},
    "Model": {"Words", "Tool", "Model"},
    "Part": {"Words", "Tool", "Model", "Part"},
    "Subject": {"Words", "Tool", "Model", "Subject"},
    "Line": {"Words", "Tool", "Model", "Line"},
    "Joint": {"Words", "Tool", "Model", "Part", "Subject", "Line", "Joint"},
}
FIRST = re.compile(r"/// (" + "|".join(MAY_USE) + r"): \S")
MOST_FILES, MOST_LINES, MOST_FIELDS, MOST_FLOWS, MOST_ARGUMENTS = 10, 400, 30, 3, 3
# With the fields of the structs of the joint that its State holds, so that a struct is no way around MOST_FIELDS.
MOST_HELD = 60
# The galleries have a file for each page, and the sidebar shows a folder as one group: more files there are more pages.
GALLERIES = "apps/pixelbook/sections/"
# The files that a joint has beside its flows. `main` and the three after it are those of a whole app.
OF_JOINT = {"state", "update", "window", "draw", "commands", "menus", "settings", "layout",
            "main", "args", "ending", "pictures"}


def first_line(manifest):
    return manifest.read_text().split("\n")[0]


def kind(manifest):
    """The kind that a package.blood says its package is, or None."""
    found = FIRST.match(first_line(manifest))
    return found[1] if found else None


def in_app(where):
    return where.startswith(("apps/", "plugins/"))


def packages(files, uses):
    """What is wrong with the kinds. `files` has the package.blood of each package, `uses` the packages that it names."""
    kinds = {where: kind(file) for where, file in files.items() if in_app(where)}
    for where, mine in kinds.items():
        if mine is None:
            yield where, f"{where}/package.blood begins without its kind: `/// Part: …`, or {', '.join(sorted(MAY_USE))}"
            continue
        for target in sorted(uses[where]):
            theirs = kinds.get(target)
            if theirs and theirs not in MAY_USE[mine]:
                yield where, f"{where} is a {mine} and uses {target}, a {theirs}"


def told(sources, files):
    """Words that are more than words, and an `on` that takes too much from its joint. `sources` has no tests."""
    for where, manifest in files.items():
        mine = kind(manifest) if in_app(where) else None
        for path, code in sources.items() if mine else ():
            if path.endswith("_tests.blood") or home(path, files) != where:
                continue
            does = re.search(r"\bstd\.sys\.\w+|^pub fn State\.on\b", code, re.M)
            if mine == "Words" and does and "/samples/" not in path:
                yield where, f"{path}:{code.count(chr(10), 0, does.start()) + 1}: `{does[0]}` in Words: it is a Tool, a Model or a Part"
            for on in re.finditer(r"^(?:pub )?fn State\.on\((.*?)\)\s*(?:->|needs\b|\{)", code, re.M | re.S):
                names = re.findall(r"(?:^|[,\n(])\s*(?:mut |move )*(\w+): ", on[1])
                more = [name for name in names if name not in ("s", "m", "msg", "cmds")]
                if len(more) > MOST_ARGUMENTS:
                    line = code.count("\n", 0, on.start()) + 1
                    yield where, f"{path}:{line}: `on` takes {len(more)} things ({', '.join(more)}): make them one struct, or it is no part"


def home(path, files):
    """The folder of the package that a file belongs to."""
    folder = path.rsplit("/", 1)[0]
    while folder not in files and "/" in folder:
        folder = folder.rsplit("/", 1)[0]
    return folder


def room(sources, package):
    """The folders with too many files side by side, and the files that are too long. Tests are counted apart."""
    beside, tests = collections.Counter(), collections.Counter()
    for path, source in sources.items():
        folder, name = path.rsplit("/", 1)
        if name.endswith("_tests.blood"):
            tests[folder] += 1
        elif name != "package.blood":
            beside[folder] += 1
            lines = source.count("\n")
            if lines > MOST_LINES:
                yield package(path), f"{path} has {lines} lines, more than {MOST_LINES}"
    for folder, n in sorted(beside.items()):
        if n > MOST_FILES and not folder.startswith(GALLERIES):
            yield package(folder + "/x"), f"{folder} has {n} files side by side, more than {MOST_FILES}"
        elif folder.rsplit("/", 1)[1] != "tests" and tests[folder] > 3 and n + tests[folder] > MOST_FILES:
            yield package(folder + "/x"), f"{folder} has {tests[folder]} files of tests among the others: put them in tests/"


def joints(sources, files):
    """The files of a joint that are neither its own, nor of a part, nor a flow in its place, and a State that remembers too much."""
    for where, manifest in files.items():
        if not in_app(where) or kind(manifest) != "Joint":
            continue
        below = {other[len(where) + 1:].split("/")[0].replace("-", "_") for other in files if other.startswith(where + "/")}
        own = {path[len(where) + 1:]: code for path, code in sources.items() if path.rsplit("/", 1)[0] == where}
        code_of = [code for path, code in sources.items() if home(path, files) == where and not path.endswith("_tests.blood")]
        flows = sorted(
            name for name in own
            if name != "package.blood" and not name.endswith("_tests.blood") and name[:-6] not in OF_JOINT | below
        )
        if len(flows) > MOST_FLOWS:
            yield where, f"{where} has {len(flows)} flows beside its own files: put them in flows/ ({', '.join(flows)})"
        for name, code in own.items():
            state = re.search(r"^pub struct State \{(.*?)^\}", code, re.S | re.M)
            fields = re.findall(r"^    (?:pub |priv )?\w+: ", state[1], re.M) if state else []
            if len(fields) > MOST_FIELDS:
                yield where, f"{where}/{name}: State has {len(fields)} fields, more than {MOST_FIELDS}"
            held = len(fields) + sum(fields_of(one, code_of) for one in structs_in(state[1])) if state else 0
            if held > MOST_HELD:
                yield where, f"{where}/{name}: State holds {held} fields with those of its own structs, more than {MOST_HELD}"


def pokes(sources, files, called):
    """Lines of a joint that write into the state of a part, which only the part may change: once for each field and file."""
    kinds = {called(file): kind(file) for where, file in files.items() if in_app(where)}
    for where, manifest in files.items():
        if not in_app(where) or kind(manifest) != "Joint":
            continue
        own = {path: code for path, code in sources.items() if home(path, files) == where and "_tests.blood" not in path}
        state = re.search(r"^pub struct State \{(.*?)^\}", "\n".join(own.values()), re.S | re.M)
        for field, theirs in re.findall(r"^    (?:pub |priv )?(\w+): ([\w.]+)\.State\b", state[1], re.M) if state else ():
            whose = kinds.get(theirs) or kinds.get(f"{called(manifest)}.{theirs}")
            if whose in (None, "Joint"):
                continue
            for path, code in own.items():
                for name in sorted(set(re.findall(rf"(?<![\w.])s\.{field}\.([\w.]+) [-+*/]?= ", code))):
                    yield where, f"{path} writes `{field}.{name}`: a part changes its own state, so give it a method that says what is meant"


def structs_in(fields):
    """The structs of the same package that the fields of a State are made of."""
    return set(re.findall(r"^    (?:pub |priv )?\w+: (?:\w+<)*([A-Z]\w+)\b(?!\.)", fields, re.M))


def fields_of(name, codes):
    for code in codes:
        found = re.search(rf"^(?:@\w+(?:\([^)]*\))? )*(?:pub |priv )?struct {name} \{{(.*?)\}}$", code, re.S | re.M)
        if found:
            return len(re.findall(r"(?:^|[,\n])\s*(?:pub |priv )?\w+: ", re.sub(r"//.*", "", found[1])))
    return 0


def hidden(files, called):
    """The packages of an app that hide one of pkg/ from the code above them."""
    general = {called(file).split(".")[0] for where, file in files.items() if not in_app(where)}
    for where, file in files.items():
        if in_app(where) and where.count("/") > 1 and called(file).split(".")[-1] in general:
            yield where, f"{where} hides the package `{called(file).split('.')[-1]}` from the code in the folder above it"


def far_names(sources, files, called, package):
    """Names of a package below that are written in full, once for each file. In tests a local value often has the short name."""
    names = {called(file) for where, file in files.items() if in_app(where)}
    for path, code in sources.items():
        space = re.search(r"^namespace ([\w.]+)", code, re.M)
        if not in_app(path) or path.endswith("_tests.blood") or not space:
            continue
        below = sorted({name[len(space[1]) + 1:].split(".")[0] for name in names if name.startswith(space[1] + ".")})
        if below:
            found = re.search(rf"(?<![\w.]){re.escape(space[1])}\.({'|'.join(below)})\.(?=\w)", code[space.end():])
            if found:
                line = code.count("\n", 0, space.end() + found.start()) + 1
                yield package(path), f"{path}:{line}: `{found[0][:-1]}` is `{found[1]}` here"


def near(sources, called_of):
    """The code with the near names of packages written in full, for rules that look for full names."""
    out = {}
    names = set(called_of)
    for path, code in sources.items():
        space = re.search(r"^namespace ([\w.]+)", code, re.M)
        if space:
            for one in sorted({n[len(space[1]) + 1:].split(".")[0] for n in names if n.startswith(space[1] + ".")}):
                code = re.sub(rf"(?<![\w.]){one}\.(?=[A-Za-z_])", f"{space[1]}.{one}.", code)
        out[path] = code
    return out


def tree(top):
    told = set()
    for manifest in sorted((ROOT / top).rglob("package.blood"), key=lambda file: file.parent.parts):
        where = manifest.parent.relative_to(ROOT)
        depth = len(where.parts) - 2
        # A folder that only holds others, such as `shared`, has no line of its own.
        for above in [*where.parents][-3::-1]:
            if above.as_posix() not in ("apps", "plugins") and above not in told and not (ROOT / above / "package.blood").is_file():
                print(f"{'  ' * (len(above.parts) - 2)}{above.name}/")
                told.add(above)
        words = re.match(r"((?:///.*\n)+)", manifest.read_text())
        says = " ".join(line.lstrip("/ ") for line in words[1].splitlines()) if words else ""
        says = re.split(r"(?<=[.!?]) (?=[A-Z])", says)[0]
        print(f"{'  ' * depth + where.name:<26}{says}")


if __name__ == "__main__":
    asked = sys.argv[1] if len(sys.argv) > 1 else ""
    folder = asked if "/" in asked or not asked else f"plugins/{asked}" if (ROOT / "plugins" / asked).is_dir() else f"apps/{asked}"
    folder = folder or "apps"
    if not (ROOT / folder).is_dir():
        sys.exit(f"tree: there is no {folder}")
    tree(folder)
