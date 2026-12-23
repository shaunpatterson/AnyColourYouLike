#!/usr/bin/env bash
# Runs the pinned OpenGrep binary. Usage: opengrep.sh install | test | scan [paths...]
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(tr -d '[:space:]' <"$root/.opengrep/VERSION")"
bin="${OPENGREP_HOME:-$HOME/.opengrep/cli}/$version/opengrep"

install() {
  local asset sum
  case "$(uname -m)" in
    arm64) asset=opengrep_osx_arm64 ;;
    x86_64) asset=opengrep_osx_x86 ;;
    *) echo "unsupported machine: $(uname -m)" >&2 && exit 1 ;;
  esac
  mkdir -p "$(dirname "$bin")"
  curl -fsSL -o "$bin.download" "https://github.com/opengrep/opengrep/releases/download/$version/$asset"
  sum="$(awk -v a="$asset" '$2 == a { print $1 }' "$root/.opengrep/checksums.txt")"
  echo "$sum  $bin.download" | shasum -a 256 -c - >/dev/null
  chmod +x "$bin.download"
  mv "$bin.download" "$bin"
}

verb="${1:-scan}"
shift || true
if [ "$verb" = install ]; then
  [ -x "$bin" ] || install
  exit 0
fi
[ -x "$bin" ] || { echo "opengrep not installed; run: make setup" >&2 && exit 1; }
cd "$root"
case "$verb" in
  test) "$bin" test .opengrep/rules ;;
  scan)
    [ "$#" -gt 0 ] || set -- Sources Tests App
    paths=()
    for p in "$@"; do [ -e "$p" ] && paths+=("$p"); done
    "$bin" scan --error --disable-version-check --no-git-ignore --config .opengrep/rules "${paths[@]}"
    ;;
  *) echo "unknown verb: $verb" >&2 && exit 2 ;;
esac
