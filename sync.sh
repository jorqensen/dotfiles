#!/usr/bin/env bash
# Copy dotfiles between this repo and $HOME (WSL / Linux). See README.md.
#   ./sync.sh [status|diff|pull|collect|check] [path...]
# Paths are relative to $HOME, e.g. .config/git/config. No paths = every file.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if grep -qi microsoft /proc/version 2>/dev/null; then platform=wsl; else platform=linux; fi
distro="$(. /etc/os-release 2>/dev/null && echo "${ID:-}")"
host="$(uname -n)"; host="${host,,}"
layers=(shared "$platform" ${distro:+"$distro"} "hosts/$host-$platform")

# Colors only in a terminal, and never when NO_COLOR is set.
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  green=$'\e[32m' yellow=$'\e[33m' red=$'\e[31m' dim=$'\e[2m' bold=$'\e[1m' off=$'\e[0m'
else
  green='' yellow='' red='' dim='' bold='' off=''
fi

# Every file in the active layers; a later layer overrides an earlier one.
declare -A src
order=()
for layer in "${layers[@]}"; do
  [ -d "$repo/$layer" ] || continue
  while IFS= read -r -d '' f; do
    rel="${f#"$repo/$layer/"}"
    [ -n "${src[$rel]+x}" ] || order+=("$rel")
    src[$rel]="$layer"
  done < <(find "$repo/$layer" -type f -print0 | sort -z)
done

show_help=; [ $# -gt 0 ] || show_help=1
cmd="${1:-status}"; shift || true
case "$cmd" in status|diff|pull|collect|check) ;; *)
  echo "usage: sync.sh [status|diff|pull|collect|check] [path...]" >&2; exit 2;;
esac

sel=()
for p in "$@"; do p="${p#"$HOME/"}"; p="${p#\~/}"; sel+=("$p"); done
[ ${#sel[@]} -gt 0 ] || sel=("${order[@]}")

# Check every path first, so nothing is copied when one of them is wrong.
for rel in "${sel[@]}"; do
  [ -n "${src[$rel]+x}" ] || { echo "not in an active layer: $rel" >&2; exit 1; }
done

# What the selected dotfiles need, from dependencies.conf, and whether it is here.
# Fills dep_state, dep_need, dep_file and dep_fix, plus the number missing in dep_missing.
dep_state=() dep_need=() dep_file=() dep_fix=() dep_missing=0
add_dep() { dep_state+=("$1"); dep_need+=("$2"); dep_file+=("$3"); dep_fix+=("$4"); }
load_deps() {
  local file type need fix state rel name
  local settings=.claude/settings.json installed="$HOME/.claude/plugins/installed_plugins.json"
  local -A picked=() listed=()
  for rel in "${sel[@]}"; do picked[$rel]=1; done
  while IFS='|' read -r file type need fix || [ -n "$file" ]; do
    read -r file <<< "$file"; read -r type <<< "$type"; read -r need <<< "$need"; read -r fix <<< "$fix"
    case "$file" in ''|'#'*) continue;; esac
    [ "$type" != plugin ] || listed[$need]=1
    [ -n "${picked[$file]+x}" ] || continue
    state=missing
    case "$type" in
      command) if type -P "$need" >/dev/null; then state=ok; fi ;;
      file)    if [ -e "$HOME/$need" ]; then state=ok; fi ;;
      plugin)  if grep -qsF "\"$need\":" "$installed"; then state=ok; fi ;;
      *) echo "dependencies.conf: unknown type '$type' for $need" >&2; exit 1 ;;
    esac
    [ $state = ok ] || dep_missing=$(( dep_missing + 1 ))
    add_dep "$state" "$need" "$file" "$fix"
  done < "$repo/dependencies.conf"
  # Plugins that are switched on here but have no line in dependencies.conf.
  if [ -n "${picked[$settings]+x}" ] && [ -f "$HOME/$settings" ]; then
    while IFS= read -r name; do
      name="${name#\"}"; name="${name%%\"*}"
      [ -n "${listed[$name]+x}" ] || add_dep unlisted "$name" "$settings" "add a line for it to dependencies.conf"
    done < <(grep -oE '"[^"[:space:]]+@[^"[:space:]]+"[[:space:]]*:[[:space:]]*true' "$HOME/$settings" || true)
  fi
}

if [ "$cmd" = check ]; then
  load_deps
  if [ ${#dep_need[@]} -eq 0 ]; then echo "${dim}Nothing to check: these files need nothing.$off"; exit 0; fi
  w=5; for need in "${dep_need[@]}"; do [ ${#need} -le $w ] || w=${#need}; done
  printf "  %s%-8s %-*s  %s%s\n" "$bold" State "$w" Needs For "$off"
  for i in "${!dep_need[@]}"; do
    state="${dep_state[$i]}"
    case "$state" in ok) color=$green;; unlisted) color=$yellow;; *) color=$red;; esac
    printf "  %s%-8s%s %-*s  %s%s%s\n" "$color" "$state" "$off" "$w" "${dep_need[$i]}" "$dim" "${dep_file[$i]}" "$off"
    [ "$state" = ok ] || echo "           fix: ${dep_fix[$i]}"
  done
  exit 0
fi

if [ "$cmd" = status ]; then
  chain=""
  for l in "${layers[@]}"; do
    if [ -d "$repo/$l" ]; then part="$l"; else part="$dim$l$off"; fi
    chain+="${chain:+ $dim→$off }$part"
  done
  echo "${bold}Layers${off}  $chain"
  echo
  w=4; for rel in "${sel[@]}"; do [ ${#rel} -le $w ] || w=${#rel}; done
  printf "  %s%-8s %-*s  %s%s\n" "$bold" State "$w" File Layer "$off"
fi

declare -A count=([same]=0 [differs]=0 [missing]=0)
done_n=0
for rel in "${sel[@]}"; do
  layer="${src[$rel]}"; r="$repo/$layer/$rel"; h="$HOME/$rel"
  if [ ! -e "$h" ]; then state=missing; elif cmp -s "$r" "$h"; then state=same; else state=differs; fi
  count[$state]=$(( count[$state] + 1 ))
  case "$state" in same) color=$green;; differs) color=$yellow;; *) color=$red;; esac
  case "$cmd" in
    status)
      printf "  %s%-8s%s %-*s  %s%s%s\n" "$color" "$state" "$off" "$w" "$rel" "$dim" "$layer" "$off" ;;
    diff)
      if [ "$state" = differs ]; then
        diff -u --color="$([ -n "$off" ] && echo always || echo never)" \
          --label "repo: $layer/$rel" --label "home: ~/$rel" "$r" "$h" || true
        echo; done_n=$(( done_n + 1 ))
      fi ;;
    pull)
      if [ "$state" != same ]; then
        mkdir -p "$(dirname "$h")"; cp "$r" "$h"
        echo "  $green✓$off pulled     $rel"; done_n=$(( done_n + 1 ))
      fi ;;
    collect)
      if [ "$state" = differs ]; then
        cp "$h" "$r"
        echo "  $green✓$off collected  $rel $dim→ $layer$off"; done_n=$(( done_n + 1 ))
      fi ;;
  esac
done

tally() { if [ "$1" -gt 0 ]; then echo "$3$1 $2$off"; else echo "$dim$1 $2$off"; fi; }
case "$cmd" in
  status)  echo; echo "  $(tally "${count[same]}" same "$green") $dim·$off $(tally "${count[differs]}" differ "$yellow") $dim·$off $(tally "${count[missing]}" missing "$red")" ;;
  diff)    [ $done_n -gt 0 ] || echo "${dim}No differences.$off" ;;
  pull)
    [ $done_n -gt 0 ] || echo "${dim}Nothing to pull: every file is the same.$off"
    load_deps
    [ $dep_missing -eq 0 ] || echo "${yellow}Missing dependencies: $dep_missing. Run ./sync.sh check to see them.$off" ;;
  collect) [ $done_n -gt 0 ] || echo "${dim}Nothing to collect: no file differs.$off" ;;
esac

# Called without a command: list the commands below the status.
if [ -n "$show_help" ]; then
  echo
  echo "${bold}Commands${off}  ./sync.sh <command> [path...]"
  echo
  echo "  status   ${dim}Show whether each file is the same, differs or is missing here$off"
  echo "  diff     ${dim}Show what differs between this machine and the repo$off"
  echo "  pull     ${dim}Copy files from the repo onto this machine$off"
  echo "  collect  ${dim}Copy this machine's files back into the repo$off"
  echo "  check    ${dim}Show whether everything the dotfiles need is installed$off"
fi
exit 0
