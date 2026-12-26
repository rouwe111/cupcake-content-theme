#!/usr/bin/env python3
"""Build a deterministic, installable WordPress theme ZIP from tracked files."""
import argparse
import re
import subprocess
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

SLUG = "cupcake-content-theme"
ROOT = Path(__file__).resolve().parents[1]
VERSION = re.compile(r"(?m)^(Version:[ \t]*)([0-9]+\.[0-9]+\.[0-9]+)[ \t]*$")
SEMVER = re.compile(r"v?([0-9]+)\.([0-9]+)\.([0-9]+)")
THEME_DIRS = {"assets", "inc", "template-parts"}
EXTENSIONS = {".php", ".css", ".js", ".svg", ".png", ".jpg", ".jpeg", ".gif",
              ".webp", ".avif", ".woff", ".woff2", ".ttf", ".json", ".ico"}
REQUIRED = {"style.css", "functions.php", "index.php", "screenshot.png"}


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args], text=True)


def parse_version(value):
    match = SEMVER.fullmatch(value)
    if not match:
        raise ValueError(f"Expected a stable semantic version, got {value!r}")
    return tuple(map(int, match.groups()))


def source_version():
    matches = VERSION.findall((ROOT / "style.css").read_text(encoding="utf-8"))
    if len(matches) != 1:
        raise ValueError("style.css must have exactly one Version: X.Y.Z header")
    return matches[0][1]


def choose_version(source, tags, current_tags):
    existing = [parse_version(t) for t in current_tags if t.startswith("v") and SEMVER.fullmatch(t)]
    if existing:
        return ".".join(map(str, max(existing)))
    past = [parse_version(t) for t in tags if t.startswith("v") and SEMVER.fullmatch(t)]
    floor = parse_version(source)
    if past:
        major, minor, patch = max(past)
        floor = max(floor, (major, minor, patch + 1))
    return ".".join(map(str, floor))


def package(output, version):
    parse_version(version)
    paths = []
    for name in git("ls-files", "-z").split("\0"):
        if not name:
            continue
        path = Path(name)
        included = (len(path.parts) == 1 and (path.suffix == ".php" or name in REQUIRED or name == "theme.json"))
        included = included or (path.parts[0] in THEME_DIRS and path.suffix.lower() in EXTENSIONS)
        if not included:
            continue
        if any(part.startswith(".") for part in path.parts) or (ROOT / path).is_symlink():
            raise ValueError(f"Unsafe theme file: {name}")
        paths.append(name)
    if not REQUIRED.issubset(paths):
        raise ValueError(f"Missing theme files: {REQUIRED - set(paths)}")

    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(output, "w", compression=ZIP_DEFLATED, compresslevel=9) as archive:
        for name in sorted(paths):
            data = (ROOT / name).read_bytes()
            if name == "style.css":
                style = data.decode("utf-8")
                style, count = VERSION.subn(lambda m: m.group(1) + version, style)
                if count != 1:
                    raise ValueError("Invalid theme version header")
                data = style.encode("utf-8")
            info = ZipInfo(f"{SLUG}/{name}")
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            info.compress_type = ZIP_DEFLATED
            archive.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(output) as archive:
        if archive.testzip() is not None:
            raise ValueError("Invalid ZIP")
    return output


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--next-version", action="store_true")
    parser.add_argument("--version")
    parser.add_argument("--output", type=Path)
    args = parser.parse_args()
    if args.next_version:
        print(choose_version(source_version(), git("tag", "--list").splitlines(),
                             git("tag", "--points-at", "HEAD").splitlines()))
        return
    if not args.output:
        parser.error("--output is required when building")
    package(args.output, args.version or source_version())


if __name__ == "__main__":
    main()
