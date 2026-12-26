"""The numbers and names that C and Blood both have: ./b style's rule `numbers`.

A constant of the C and one of the Blood in the same package that are called the same must be the same. The C may have
UI_ in front, or UI_INBOX_. A comment right above an `enum` or a `#define` says where its other half is, and then nothing
in it can be missing there:

  // The numbers of `news.blood`.               each is a `const` of that file
  // In the order of `Kind` in `news.blood`.    PREFIX_ONE, PREFIX_TWO and so on are the cases One, Two of that enum
"""
import collections
import re

SUFFIXES = (".m", ".inc", ".h", ".c")
# What only tests have. The engine's generated headers are compared as any other.
TESTS = re.compile(r"/mac_tests/|_test\.c$|/samples\.m$")
# macOS and terminals have other numbers for the keys and what is held with them.
APART = re.compile(r"UI_(?:KEY|MOD)_")
HALF = re.compile(r"The numbers of `([\w.]+\.blood)`")
ORDER = re.compile(r"In the order of `(\w+)` in `([\w.]+\.blood)`")
C_CONST = re.compile(r"^(?:#define (\w+)[ \t]+(\S[^\n]*)|static const \w+ (\w+) = ([^;\n]+);)", re.M)
C_ENUM = re.compile(r"\benum(?: \w+)?(?: : \w+)? \{([^}]*)\}")
BLOOD_CONST = re.compile(r"^(?:pub |priv )?const (\w+)(?:: [^=\n]+)? = ([^\n]+)", re.M)


def value(text, known):
    """What a constant is, or None where it takes more than reading to say."""
    text = re.sub(r"\s*//.*", "", text).strip()
    if re.fullmatch(r'"[^"\\]*"', text):
        return text[1:-1]
    text = re.sub(r"\((?:u?int\d+_t|int|unsigned|CGFloat|float)\)", "", text)
    text = re.sub(r"\b(0x[0-9a-fA-F_]+?|[0-9][0-9_]*(?:\.[0-9]+)?)_?(?:[uif](?:8|16|32|64)|[uUlL]+|f)\b", r"\1", text)
    text = re.sub(r"\b[A-Z]\w*\b", lambda m: repr(known.get(m[0])), text)
    if not re.fullmatch(r"[\w\s.()+*/<>|&~-]+", text) or "None" in text or re.search(r"(?<![\w.])[a-zA-Z_]\w*", text):
        return None
    try:
        return eval(text, {"__builtins__": {}})
    except (SyntaxError, TypeError, ValueError, ZeroDivisionError):
        return None


def without_blocks(text):
    return re.sub(r"/\*.*?\*/", lambda m: "\n" * m[0].count("\n"), text, flags=re.S)


def of_c(text):
    """The constants of a C file, as (line, [(name, value)]). An enum is one group."""
    text, known, found = without_blocks(text), {}, []
    for m in sorted([*C_CONST.finditer(text), *C_ENUM.finditer(text)], key=lambda m: m.start()):
        if m.re is C_CONST:
            group = [(m[1] or m[3], value(m[2] or m[4], known))]
        else:
            group, last = [], -1
            for one in re.sub(r"//[^\n]*", "", m[1]).split(","):
                name, _, says = (part.strip() for part in one.partition("="))
                if name:
                    last = value(says, known) if says else None if last is None else last + 1
                    group.append((name, last))
        known.update(group)
        found.append((text.count("\n", 0, m.start()) + 1, group))
    return found


def of_blood(text):
    known = {}
    for m in BLOOD_CONST.finditer(text):
        known[m[1]] = value(m[2], known)
    return known


def note_above(lines, line):
    """The comment that ends right above a line."""
    note = []
    while line > 1 and lines[line - 2].startswith("//"):
        note.append(lines[line - 2].strip("/ "))
        line -= 1
    return " ".join(reversed(note))


def called(name):
    return [name, re.sub(r"^UI_(?:INBOX_)?", "", name)]


def wrong(root, tops, package, enums):
    """What differs, as (path, message). `enums` reads the cases of the enums of a Blood file."""
    blood = collections.defaultdict(dict)
    for top in tops:
        for file in sorted((root / top).rglob("*.blood")):
            if not file.name.endswith("_tests.blood"):
                blood[package(file.relative_to(root).as_posix())][file] = file.read_text()
    consts = {where: {file: of_blood(text) for file, text in files.items()} for where, files in blood.items()}
    for file in sorted(file for top in tops for file in (root / top).rglob("*") if file.suffix in SUFFIXES):
        path = file.relative_to(root).as_posix()
        if TESTS.search(path):
            continue
        text, own = file.read_text(), consts.get(package(path), {})
        lines = text.split("\n")
        for line, group in of_c(text):
            for name, number in group:
                for other, theirs in own.items() if not APART.match(name) else ():
                    twin = next((theirs[one] for one in called(name) if one in theirs), None)
                    if None not in (twin, number) and twin != number:
                        yield path, f"{path}:{line}: {name} is {number}, and {twin} in {other.name}"
            note = note_above(lines, line)
            for m in HALF.finditer(note):
                theirs = next((theirs for other, theirs in own.items() if other.name == m[1]), {})
                for name, number in group:
                    if number is None or all(theirs.get(one) is None for one in called(name)):
                        yield path, f"{path}:{line}: {name} has no `const` in {m[1]} that says its number"
            for m in ORDER.finditer(note):
                code = next((text for other, text in blood[package(path)].items() if other.name == m[2]), "")
                cases = dict(enums(code)).get(m[1], [])
                ours = ["".join(word.capitalize() for word in name.split("_")[1:]) for name, _ in group]
                numbers = [number for _, number in group]
                if ours != cases or numbers != list(range(numbers[0], numbers[0] + len(numbers))):
                    yield path, f"{path}:{line}: these aren't the cases of `{m[1]}` in {m[2]}, one after the other"
