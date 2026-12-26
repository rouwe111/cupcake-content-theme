#!/bin/sh
# Runs on STRATO. Only the installed Cupcake theme directory is replaced.
set -eu
mode="$1"
wp_path="$2"
site="${3%/}"
version="$4"
digest="$5"
slug=cupcake-content-theme
fail() { echo "ERROR: $*" >&2; exit 1; }
wp_safe() { wp --path="$wp_path" --skip-plugins --skip-themes "$@"; }
wp_live() { wp --path="$wp_path" "$@"; }
health() { curl --fail --silent --show-error --location --max-time 30 --output /dev/null "$site/"; }

for cmd in wp php curl zip unzip sha256sum mktemp; do
    command -v "$cmd" >/dev/null || fail "Missing tool: $cmd"
done
test -d "$wp_path" || fail "WordPress path does not exist"
wp_safe core is-installed || fail "WordPress not installed"
wp_safe eval 'if (is_multisite()) { exit(1); }' || fail "Multisite is not supported"
home="$(wp_safe option get home)"
[ "${home%/}" = "$site" ] || fail "Configured WordPress home does not match WP_SITE_URL"
[ "$(wp_safe option get stylesheet)" = "$slug" ] || fail "Expected theme is not active"
theme_dir="$(wp_safe theme path "$slug" --dir)"
[ "$(basename "$theme_dir")" = "$slug" ] && [ -f "$theme_dir/style.css" ] || fail "Unexpected theme directory"
[ ! -L "$theme_dir" ] && [ -z "$(find "$theme_dir" -type l -print -quit)" ] || fail "Theme must not contain symlinks"
[ -w "$theme_dir" ] && [ -w "$(dirname "$theme_dir")" ] || fail "Theme directory is not writable"
old="$(wp_safe theme get "$slug" --field=version)"
wp_safe plugin is-active elementor || fail "Elementor is not active"
health || fail "Site is unhealthy before deployment"
echo "Connection verified; active Cupcake theme version: $old"
[ "$mode" = check ] && exit 0
[ "$mode" = deploy ] || fail "Unknown mode"

# Never install an older release from a delayed/retried workflow.
if [ "$old" = "$version" ]; then
    echo "This version is already installed."
    exit 0
fi
php -r 'exit(version_compare($argv[1], $argv[2], "<") ? 0 : 1);' "$old" "$version" \
    || fail "Refusing to downgrade the theme"
umask 077
work="$(mktemp -d /tmp/cupcake-release.XXXXXXXX)"
keep=0
cleanup() { if [ "$keep" = 0 ]; then rm -rf -- "$work"; else echo "Recovery backup retained: $work" >&2; fi; }
trap cleanup EXIT
bundle="$work/cupcake-content-theme.zip"
backup="$work/previous-theme.zip"
curl --fail --silent --show-error --location --retry 2 --max-time 120 \
    --output "$bundle" "https://github.com/rouwe111/cupcake-content-theme/releases/download/v$version/cupcake-content-theme.zip"
printf '%s  %s\n' "$digest" "$bundle" | sha256sum --check --status || fail "Release checksum mismatch"
unzip -tq "$bundle" >/dev/null || fail "Invalid release archive"

# Back up the actual installed files, including any previous local edits.
(cd "$(dirname "$theme_dir")" && zip -qr "$backup" "$slug")
unzip -tq "$backup" >/dev/null || fail "Invalid backup archive"
keep=1
verify() {
    [ "$(wp_safe theme get "$slug" --field=version)" = "$1" ] &&
    [ "$(wp_safe option get stylesheet)" = "$slug" ] &&
    wp_live elementor flush-css &&
    wp_live eval 'echo "WordPress bootstrap OK\n";' &&
    health
}
if wp_safe theme install "$bundle" --force && verify "$version"; then
    keep=0
    echo "Deployed Cupcake Content v$version successfully."
else
    echo "Deployment failed; restoring previous theme files." >&2
    if wp_safe theme install "$backup" --force && verify "$old"; then
        keep=0
        fail "Deployment rolled back to version $old"
    fi
    fail "Automatic rollback could not be verified; backup retained for recovery"
fi
