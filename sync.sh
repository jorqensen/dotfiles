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

[ "$cmd" = status ] && echo "layers: ${layers[*]}"
for rel in "${sel[@]}"; do
  if [ -z "${src[$rel]+x}" ]; then echo "not in an active layer: $rel" >&2; exit 1; fi
  r="$repo/${src[$rel]}/$rel"; h="$HOME/$rel"
  if [ ! -e "$h" ]; then state=missing; elif cmp -s "$r" "$h"; then state=same; else state=differs; fi
  case "$cmd" in
    status)  printf '%-8s %-45s %s\n' "$state" "$rel" "${src[$rel]}" ;;
    diff)    [ "$state" = differs ] && { diff -u --color=auto --label "repo: ${src[$rel]}/$rel" --label "home: ~/$rel" "$r" "$h" || true; } ;;
    pull)    [ "$state" = same ] || { mkdir -p "$(dirname "$h")"; cp "$r" "$h"; echo "pulled    $rel"; } ;;
    collect) [ "$state" = differs ] && { cp "$h" "$r"; echo "collected $rel -> ${src[$rel]}"; } ;;
  esac
done
exit 0
