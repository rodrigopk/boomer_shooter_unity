#!/usr/bin/env bash
# Run bot playtests headless and analyse them (ADR-0030).
#
#   tools/run_bot_matches.sh <batch-name> [runs=20] [profiles="novice average skilled"] [levels="undercroft arena"]
#
# Telemetry goes to boomer-shooter-game/logs/telemetry/<batch-name>/ (gitignored), then
# tools/analyze_telemetry.py prints the metrics for the whole batch.
# Env: SPELL (fire, ice or lightning, default: fire), GODOT (default: godot), JOBS (parallel runs, default: nproc/2), TIMEOUT (game s, 240).
set -euo pipefail

batch="${1:?usage: run_bot_matches.sh <batch-name> [runs] [profiles] [levels]}"
runs="${2:-20}"
profiles="${3:-novice average skilled}"
levels="${4:-undercroft arena}"
godot="${GODOT:-godot}"
jobs="${JOBS:-$(( $(nproc) / 2 > 0 ? $(nproc) / 2 : 1 ))}"
timeout_s="${TIMEOUT:-240}"
spell="${SPELL:-fire}"

root="$(cd "$(dirname "$0")/.." && pwd)"
game="$root/boomer-shooter-game"
out="$game/logs/telemetry/$batch"
rm -rf "$out"
mkdir -p "$out"

scene_args() {
  case "$1" in
    undercroft) echo "--scene=res://scenes/levels/undercroft.tscn --route=res://scenes/levels/undercroft_bot_route.tres" ;;
    torch_keep) echo "--scene=res://scenes/levels/debug/torch_keep.tscn --route=res://scenes/levels/debug/torch_keep_bot_route.tres" ;;
    level_01)   echo "--scene=res://scenes/levels/debug/level_01_run.tscn --route=res://scenes/levels/debug/level_01_bot_route.tres" ;;
    arena)    echo "--scene=res://scenes/levels/debug/debug_combat_arena_run.tscn --route=res://scenes/levels/debug/debug_combat_arena_bot_route.tres" ;;
    *) echo "unknown level $1" >&2; exit 1 ;;
  esac
}

tasks=()
for level in $levels; do
  for profile in $profiles; do
    for seed in $(seq 1 "$runs"); do
      tasks+=("$(scene_args "$level") --profile=$profile --spell=$spell --seed=$seed")
    done
  done
done

echo "Running ${#tasks[@]} matches ($jobs parallel) → $out"
printf '%s\n' "${tasks[@]}" | xargs -P "$jobs" -I{} sh -c \
  "cd '$game' && timeout 600 '$godot' --headless --fixed-fps 60 res://scenes/debug/bot_match.tscn -- --bot --telemetry-dir='$out' --timeout=$timeout_s {} >/dev/null 2>&1 || echo 'match failed: {}' >&2"

python3 "$root/tools/analyze_telemetry.py" "$out"
