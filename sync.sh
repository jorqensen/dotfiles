#!/usr/bin/env bash
# Copy dotfiles between this repo and $HOME (WSL / Linux). See README.md.
#   ./sync.sh [status|diff|pull|collect] [path...]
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

cmd="${1:-status}"; shift || true
case "$cmd" in status|diff|pull|collect) ;; *)
  echo "usage: sync.sh [status|diff|pull|collect] [path...]" >&2; exit 2;;
esac

sel=()
for p in "$@"; do p="${p#"$HOME/"}"; p="${p#\~/}"; sel+=("$p"); done
[ ${#sel[@]} -gt 0 ] || sel=("${order[@]}")

# Check every path first, so nothing is copied when one of them is wrong.
for rel in "${sel[@]}"; do
  [ -n "${src[$rel]+x}" ] || { echo "not in an active layer: $rel" >&2; exit 1; }
done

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
  pull)    [ $done_n -gt 0 ] || echo "${dim}Nothing to pull: every file is the same.$off" ;;
  collect) [ $done_n -gt 0 ] || echo "${dim}Nothing to collect: no file differs.$off" ;;
esac
exit 0
