#!/usr/bin/env bash
# Build release archives for macOS and/or Linux (ADR-0032).
#
#   tools/build.sh [all|macos|linux]        # default: all
#
# Steps: check engine + templates → read version → import → run GUT tests → export →
# package into export/<version>/ with SHA256SUMS. The same script runs locally and in CI
# (.github/workflows/release.yml).
#
# Env:
#   GODOT       Godot binary (default: godot). Must match tools/godot-version.txt.
#   SKIP_TESTS  set to 1 to skip GUT (local experiments only; CI never sets it).
#
# In CI on a tag build (GITHUB_REF_TYPE=tag) the tag must be "v<version>", where
# <version> is application/config/version in project.godot.
set -euo pipefail

target="${1:-all}"
case "$target" in all|macos|linux) ;; *) echo "usage: tools/build.sh [all|macos|linux]" >&2; exit 2 ;; esac

root="$(cd "$(dirname "$0")/.." && pwd)"
game="$root/boomer-shooter-game"
godot="${GODOT:-godot}"

die() { echo "build.sh: $*" >&2; exit 1; }
step() { echo; echo "==> $*"; }
sha256() { if command -v sha256sum >/dev/null; then sha256sum "$@"; else shasum -a 256 "$@"; fi; }

# --- 1. Engine and templates ------------------------------------------------------------
step "Checking Godot"
pinned="$(tr -d '[:space:]' < "$root/tools/godot-version.txt")"
command -v "$godot" >/dev/null || die "Godot not found ('$godot'). Set GODOT or run tools/install_godot.sh."
engine="$("$godot" --headless --version 2>/dev/null | tail -n1 || true)"
[[ "$engine" == "$pinned.stable."* ]] \
  || die "Godot is '$engine' but tools/godot-version.txt pins $pinned. Use the pinned version."
case "$(uname -s)" in
  Darwin) tpl_dir="$HOME/Library/Application Support/Godot/export_templates/$pinned.stable" ;;
  *)      tpl_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$pinned.stable" ;;
esac
needs=()
[[ "$target" == linux ]] || needs+=(macos.zip)
[[ "$target" == macos ]] || needs+=(linux_release.x86_64)
for f in "${needs[@]}"; do
  [[ -s "$tpl_dir/$f" ]] || die "export template $f missing in $tpl_dir. Run tools/install_godot.sh."
done
echo "Godot $engine, templates in $tpl_dir"

# --- 2. Version ---------------------------------------------------------------------------
version="$(sed -n 's/^config\/version="\(.*\)"$/\1/p' "$game/project.godot")"
[[ -n "$version" ]] || die "application/config/version is not set in project.godot."
[[ "$version" =~ ^[0-9A-Za-z.+-]+$ ]] || die "version '$version' has characters unsafe for file names."
if [[ "${GITHUB_REF_TYPE:-}" == tag ]]; then
  [[ "${GITHUB_REF_NAME:-}" == "v$version" ]] \
    || die "tag '${GITHUB_REF_NAME:-}' does not match project version '$version' (expected v$version)."
fi
echo "Version $version"

# --- 3. Import ----------------------------------------------------------------------------
# A clean checkout has no .godot/ import cache; exports need it. Fail on script errors
# here (e.g. a broken editor addon) because Godot itself still exits 0.
step "Importing project"
import_log="$(mktemp)"
presets="$game/export_presets.cfg"
presets_backup=""
# On any exit: put back the committed export preset if we patched it (step 5).
cleanup() {
  rm -f "$import_log"
  if [[ -n "$presets_backup" ]]; then cp "$presets_backup" "$presets"; rm -f "$presets_backup"; fi
}
trap cleanup EXIT
run_import() {  # $1: log pattern that fails the build
  "$godot" --headless --path "$game" --import >"$import_log" 2>&1 || { cat "$import_log"; die "import failed."; }
  if grep -E "$1" "$import_log"; then
    die "import reported script errors (see above)."
  fi
}
# With no cache, Godot loads the project theme before importing the font it uses and
# reports a Parse Error. The first pass fills the cache and only checks scripts; by the
# second pass everything is imported, so any remaining Parse Error is real.
run_import "SCRIPT ERROR|Failed to load script"
run_import "SCRIPT ERROR|Parse Error|Failed to load script"

# --- 4. Tests -----------------------------------------------------------------------------
if [[ "${SKIP_TESTS:-0}" == 1 ]]; then
  [[ -z "${CI:-}" ]] || die "SKIP_TESTS is not allowed in CI."
  step "Skipping tests (SKIP_TESTS=1)"
else
  step "Running GUT tests"
  (cd "$game" && "$godot" --headless -s addons/gut/gut_cmdln.gd -gdir=res://test -gexit) \
    || die "tests failed; not packaging a build."
fi

# --- 5. Export + package ------------------------------------------------------------------
out="$root/export/$version"
stage="$out/.stage"
rm -rf "$out"
mkdir -p "$stage"
artifacts=()

# Godot can exit 0 even when an export fails, so also check the output file exists.
export_preset() {
  local preset="$1" dest="$2"
  "$godot" --headless --path "$game" --export-release "$preset" "$dest" \
    || die "export of preset '$preset' failed."
  [[ -s "$dest" ]] || die "export of preset '$preset' produced no file at $dest."
}

if [[ "$target" != linux ]]; then
  step "Exporting macOS"
  name="boomer-shooter-$version-macos.zip"
  # macOS shows the version from Info.plist, and Apple requires it to be numeric
  # ("0.1.0", not "0.1.0-alpha"). Godot's CLI can't override preset options, so fill
  # them in for this export only and restore the committed preset afterwards.
  mac_version="${version%%[-+]*}"
  [[ "$mac_version" =~ ^[0-9]+(\.[0-9]+){0,2}$ ]] || die "can't derive a numeric macOS version from '$version'."
  presets_backup="$(mktemp)"
  cp "$presets" "$presets_backup"
  sed -i.bak \
    -e "s/^application\/short_version=.*/application\/short_version=\"$mac_version\"/" \
    -e "s/^application\/version=.*/application\/version=\"$mac_version\"/" \
    "$presets" && rm -f "$presets.bak"
  # A .zip destination makes Godot write the zipped .app directly (bundle permissions
  # and the ad-hoc code signature stay intact).
  export_preset "macOS" "$stage/$name"
  cp "$presets_backup" "$presets"; rm -f "$presets_backup"; presets_backup=""
  mv "$stage/$name" "$out/$name"
  artifacts+=("$name")
fi

if [[ "$target" != macos ]]; then
  step "Exporting Linux"
  dir="boomer-shooter-$version-linux-x86_64"
  mkdir -p "$stage/$dir"
  export_preset "Linux" "$stage/$dir/BoomerShooterGame.x86_64"
  chmod +x "$stage/$dir/BoomerShooterGame.x86_64"
  cat > "$stage/$dir/README.txt" <<TXT
Boomer Shooter $version (alpha) for Linux x86_64

Run:   ./BoomerShooterGame.x86_64
Needs: a GPU driver with OpenGL 3.3 support.

This is an alpha build: expect bugs. Logs and settings are kept in
~/.local/share/godot/app_userdata/BoomerShooterGame/
TXT
  # A tarball (not zip) keeps the executable bit.
  tar -C "$stage" -czf "$out/$dir.tar.gz" "$dir"
  artifacts+=("$dir.tar.gz")
fi

rm -rf "$stage"
(cd "$out" && sha256 "${artifacts[@]}" > SHA256SUMS)

step "Done: $out"
(cd "$out" && ls -lh "${artifacts[@]}" SHA256SUMS)
