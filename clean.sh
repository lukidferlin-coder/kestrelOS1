#!/usr/bin/env bash
# Safely remove build state. Unmounts leftover chroot bind mounts first so that
# a crashed build can never cause `rm -rf` to wander into the host filesystem.
#   scripts/clean.sh               remove chroot/binary/state, keep package cache
#   scripts/clean.sh --all         also remove cache and out/
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="$ROOT/build"
ALL=0; [ "${1:-}" = "--all" ] && ALL=1

if [ "$(id -u)" -ne 0 ]; then exec sudo "$0" "$@"; fi
[ -d "$BUILD" ] || exit 0

# unmount anything still mounted under build/ (deepest first)
awk -v p="$BUILD/" 'index($2, p) == 1 { print $2 }' /proc/mounts | sort -r | while read -r m; do
  umount -l "$m" 2>/dev/null || true
done

rm -rf --one-file-system "$BUILD/chroot" "$BUILD/binary" "$BUILD/.build" "$BUILD/local" \
       "$BUILD/live-image-"* "$BUILD"/*.iso "$BUILD"/*.contents "$BUILD"/*.files "$BUILD"/*.packages \
       "$BUILD/build.log"
if [ "$ALL" -eq 1 ]; then
  rm -rf --one-file-system "$BUILD" "$ROOT/out"
fi
