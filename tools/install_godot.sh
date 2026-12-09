#!/usr/bin/env bash
# Install the pinned Godot version and its macOS + Linux export templates (ADR-0032).
#
#   tools/install_godot.sh
#
# Reads the version from tools/godot-version.txt and downloads the official builds from
# github.com/godotengine/godot/releases, checking them against Godot's SHA512-SUMS.txt.
#
# "Export templates" are the prebuilt game runtimes Godot packs a project into when it
# exports. They must match the editor version exactly. The official archive holds every
# platform (~1.2 GB); only the four files our presets need are extracted.
#
# On Linux it also installs the editor binary (needed for headless builds/CI). On macOS
# use your Godot.app; only the templates are installed.
#
# Env:
#   GODOT_DOWNLOAD_DIR  where downloads are kept (default: ~/.cache/boomer-shooter/godot)
#   GODOT_BIN_DIR       where the Linux binary goes (default: ~/.local/opt/godot)
#
# The last line of output is the path to the Godot binary (Linux) so callers can use it.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
version="$(tr -d '[:space:]' < "$root/tools/godot-version.txt")"
tag="${version}-stable"
base="https://github.com/godotengine/godot/releases/download/${tag}"
dl="${GODOT_DOWNLOAD_DIR:-$HOME/.cache/boomer-shooter/godot}/${tag}"
templates_zip="Godot_v${tag}_export_templates.tpz"
needed_templates=(version.txt macos.zip linux_release.x86_64 linux_debug.x86_64)

case "$(uname -s)" in
  Linux)
    os=linux
    tpl_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/${version}.stable"
    ;;
  Darwin)
    os=macos
    tpl_dir="$HOME/Library/Application Support/Godot/export_templates/${version}.stable"
    ;;
  *) echo "install_godot.sh: unsupported OS $(uname -s)" >&2; exit 1 ;;
esac

sha512() { if command -v sha512sum >/dev/null; then sha512sum "$1"; else shasum -a 512 "$1"; fi | cut -d' ' -f1; }

# Download $1 into $dl (once) and verify it against SHA512-SUMS.txt.
fetch() {
  local name="$1" expected actual
  mkdir -p "$dl"
  [[ -s "$dl/SHA512-SUMS.txt" ]] || curl -fsSL "$base/SHA512-SUMS.txt" -o "$dl/SHA512-SUMS.txt"
  expected="$(awk -v f="$name" '$2 == f {print $1}' "$dl/SHA512-SUMS.txt")"
  [[ -n "$expected" ]] || { echo "install_godot.sh: $name not listed in SHA512-SUMS.txt" >&2; exit 1; }
  if [[ ! -s "$dl/$name" ]] || [[ "$(sha512 "$dl/$name")" != "$expected" ]]; then
    echo "Downloading $name ..." >&2
    # Progress bar only in a terminal; CI logs get a quiet download.
    local progress=(-sS); [[ -t 2 ]] && progress=(--progress-bar)
    curl -fL --retry 3 "${progress[@]}" "$base/$name" -o "$dl/$name.part"
    mv "$dl/$name.part" "$dl/$name"
  fi
  actual="$(sha512 "$dl/$name")"
  [[ "$actual" == "$expected" ]] || { echo "install_godot.sh: checksum mismatch for $name" >&2; exit 1; }
}

# --- Export templates -------------------------------------------------------------------
missing=0
for f in "${needed_templates[@]}"; do [[ -s "$tpl_dir/$f" ]] || missing=1; done
if (( missing )); then
  fetch "$templates_zip"
  mkdir -p "$tpl_dir"
  # The archive stores files under templates/; -j drops that folder.
  unzip -o -j -q "$dl/$templates_zip" "${needed_templates[@]/#/templates/}" -d "$tpl_dir"
  # The full archive is only needed once; drop it so caches stay small.
  rm -f "$dl/$templates_zip"
  echo "Installed export templates into $tpl_dir" >&2
else
  echo "Export templates already installed in $tpl_dir" >&2
fi

# --- Editor binary (Linux only) ---------------------------------------------------------
if [[ "$os" == linux ]]; then
  bin_dir="${GODOT_BIN_DIR:-$HOME/.local/opt/godot}"
  bin="$bin_dir/Godot_v${tag}_linux.x86_64"
  if [[ ! -x "$bin" ]]; then
    fetch "Godot_v${tag}_linux.x86_64.zip"
    mkdir -p "$bin_dir"
    unzip -o -q "$dl/Godot_v${tag}_linux.x86_64.zip" -d "$bin_dir"
    chmod +x "$bin"
    echo "Installed Godot into $bin" >&2
  else
    echo "Godot already installed at $bin" >&2
  fi
  echo "$bin"
fi
