#!/usr/bin/env bash
# Exercise preflight, installation, and rollback without a WordPress server.
set -euo pipefail
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
export TEST_THEME="$work/wordpress/wp-content/themes/cupcake-content-theme"
export TEST_PACKAGE="$work/new.zip"
mkdir -p "$TEST_THEME" "$work/bin"
cat > "$TEST_THEME/style.css" <<'CSS'
/*
Theme Name: Cupcake Content
Version: 1.0.0
*/
CSS
echo 'original' > "$TEST_THEME/original.txt"
python3 scripts/package-theme.py --version 1.0.1 --output "$TEST_PACKAGE"
digest="$(sha256sum "$TEST_PACKAGE" | cut -d ' ' -f1)"

cat > "$work/bin/wp" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
while [[ "$1" == --* ]]; do shift; done
case "$1 $2" in
    "core is-installed"|"plugin is-active") exit 0 ;;
    "option get")
        case "$3" in
            home) echo https://example.test ;;
            stylesheet) echo cupcake-content-theme ;;
            *) exit 2 ;;
        esac ;;
    "theme path") echo "$TEST_THEME" ;;
    "theme get") sed -n 's/^Version: //p' "$TEST_THEME/style.css" ;;
    "theme install")
        archive="$3"
        parent="$(dirname "$TEST_THEME")"
        rm -rf -- "$TEST_THEME"
        unzip -q "$archive" -d "$parent"
        ;;
    "elementor flush-css")
        [[ "$(sed -n 's/^Version: //p' "$TEST_THEME/style.css")" != "${FAIL_VERSION:-}" ]]
        ;;
    "eval "* ) exit 0 ;;
    *) echo "Unexpected wp command: $*" >&2; exit 2 ;;
esac
MOCK
cat > "$work/bin/curl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
output=""
url="${*: -1}"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --output) output="$2"; shift ;;
    esac
    shift
done
case "$url" in
    https://github.com/rouwe111/cupcake-content-theme/releases/download/*)
        cp "$TEST_PACKAGE" "$output" ;;
    https://example.test/) exit 0 ;;
    *) echo "Unexpected URL: $url" >&2; exit 2 ;;
esac
MOCK
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH"

sh scripts/strato-remote.sh check "$work/wordpress" https://example.test "" ""
test -f "$TEST_THEME/original.txt"
# A checksum mismatch must leave the original installation untouched.
if sh scripts/strato-remote.sh deploy "$work/wordpress" https://example.test 1.0.1 "$(printf '%064d' 0)"; then
    echo "Expected checksum failure" >&2
    exit 1
fi
test -f "$TEST_THEME/original.txt"
# An Elementor failure on the new version must restore the actual previous files.
if FAIL_VERSION=1.0.1 sh scripts/strato-remote.sh deploy "$work/wordpress" https://example.test 1.0.1 "$digest"; then
    echo "Expected rolled-back deployment to fail" >&2
    exit 1
fi
grep -qx 'Version: 1.0.0' "$TEST_THEME/style.css"
grep -qx original "$TEST_THEME/original.txt"
# A healthy deployment installs the versioned artifact in the expected folder.
sh scripts/strato-remote.sh deploy "$work/wordpress" https://example.test 1.0.1 "$digest"
grep -qx 'Version: 1.0.1' "$TEST_THEME/style.css"
test ! -e "$TEST_THEME/original.txt"
sh scripts/strato-remote.sh deploy "$work/wordpress" https://example.test 1.0.1 "$digest"
echo "Preflight, checksum guard, rollback, deployment, and retry passed."
