#!/usr/bin/env bash
# Kestrel OS build driver.
#   ./build.sh                       build with config.env
#   ARCH=i386 SUITE=bookworm KERNEL_FLAVOUR=686 ./build.sh
#   ./build.sh --stage-only          render the live-build tree into ./build and stop
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "$ROOT/scripts/lib.sh"

STAGE_ONLY=0
for a in "$@"; do
  case "$a" in
    --stage-only) STAGE_ONLY=1 ;;
    -h|--help) sed -n '2,5p' "${BASH_SOURCE[0]}"; exit 0 ;;
    *) die "unknown option: $a" ;;
  esac
done

load_config

if [ "$STAGE_ONLY" -eq 0 ] && [ "$(id -u)" -ne 0 ]; then
  info "live-build needs root; re-running through sudo"
  exec sudo -E "$0" "$@"
fi

BUILD="$ROOT/build"
OUT="$ROOT/out"

[ "$STAGE_ONLY" -eq 1 ] || bash "$ROOT/scripts/check-host.sh"

# ---------------------------------------------------------------- stale state
bash "$ROOT/scripts/clean.sh" --keep-cache 2>/dev/null || true

# ---------------------------------------------------------------- stage tree
info "Staging live-build tree in $BUILD"
mkdir -p "$BUILD" "$OUT"
rm -rf "$BUILD/config" "$BUILD/auto" "$BUILD/assets"
mkdir -p "$BUILD/config" "$BUILD/auto" "$BUILD/assets"
cp -a "$ROOT/overlay/auto/."   "$BUILD/auto/"
cp -a "$ROOT/overlay/config/." "$BUILD/config/"
cp -a "$ROOT/assets/."         "$BUILD/assets/"

# optional package groups
for f in $FEATURES; do
  src="$BUILD/config/optional-lists/$f.list.chroot"
  [ -f "$src" ] || die "unknown feature '$f' (no overlay/config/optional-lists/$f.list.chroot)"
  cp "$src" "$BUILD/config/package-lists/50-$f.list.chroot"
done
rm -rf "$BUILD/config/optional-lists"

# generated package lists
if [ -n "$FIREFOX_L10N" ]; then
  for l in $FIREFOX_L10N; do echo "firefox-esr-l10n-$l"; done \
    > "$BUILD/config/package-lists/60-firefox-l10n.list.chroot"
fi
if [ -n "$EXTRA_PACKAGES" ]; then
  # shellcheck disable=SC2086
  printf '%s\n' $EXTRA_PACKAGES > "$BUILD/config/package-lists/70-extra.list.chroot"
fi

# render @@placeholders@@ everywhere, then derive raster branding from the SVGs
render_tree "$BUILD/auto"
render_tree "$BUILD/config"
render_tree "$BUILD/assets"
bash "$ROOT/scripts/gen-branding.sh" "$BUILD"

chmod +x "$BUILD"/auto/* "$BUILD"/config/hooks/live/* "$BUILD"/config/includes.chroot/usr/bin/* "$BUILD"/config/includes.chroot/usr/sbin/* 2>/dev/null || true

if [ "$STAGE_ONLY" -eq 1 ]; then
  info "Staged only. Inspect $BUILD, then run: cd build && sudo lb config && sudo lb build"
  exit 0
fi

# ---------------------------------------------------------------- build
cd "$BUILD"
info "lb config ($SUITE / $ARCH)"
lb config
info "lb build — this takes 15-60 minutes depending on bandwidth and CPU"
lb build

# ---------------------------------------------------------------- collect
iso="$(find "$BUILD" -maxdepth 1 -name '*.iso' -print -quit)"
[ -n "$iso" ] || die "build finished but no ISO was produced (see build/build.log)"
final="$OUT/${IMAGE_NAME}-${ARCH}.iso"
mv -f "$iso" "$final"
( cd "$OUT" && sha256sum "$(basename "$final")" > "$(basename "$final").sha256" )
if [ -n "${SUDO_USER:-}" ]; then chown "$SUDO_USER": "$final" "$final.sha256"; fi
info "Done: $final ($(du -h "$final" | cut -f1))"
info "Write it to a USB stick:  sudo scripts/write-usb.sh $final /dev/sdX"
