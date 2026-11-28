#!/usr/bin/env bash
# Turn the rendered SVG masters in <build>/assets into every raster the image needs:
# wallpapers, logos, Plymouth artwork, the BIOS (syslinux) splash and the UEFI (GRUB) theme.
# Needs: rsvg-convert (librsvg2-bin), convert (imagemagick); grub-mkfont (grub-common) is optional.
set -euo pipefail
BUILD="${1:?usage: gen-branding.sh BUILD_DIR}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib.sh
. "$ROOT/scripts/lib.sh"
load_config

A="$BUILD/assets"
CH="$BUILD/config/includes.chroot"
BIN="$BUILD/config/includes.binary"
command -v rsvg-convert >/dev/null || die "rsvg-convert missing (apt install librsvg2-bin)"
command -v convert      >/dev/null || die "convert missing (apt install imagemagick)"

png() { # svg out width height
  rsvg-convert -w "$3" -h "$4" "$1" -o "$2"
}

info "Rendering branding assets"
mkdir -p "$CH/usr/share/backgrounds/kestrel" "$CH/usr/share/pixmaps" \
         "$CH/usr/share/icons/hicolor/scalable/apps" "$CH/usr/share/icons/hicolor/48x48/apps" \
         "$CH/usr/share/icons/hicolor/128x128/apps" "$CH/usr/share/plymouth/themes/kestrel" \
         "$BIN/isolinux" "$BIN/boot/grub/kestrel" "$BIN/boot/grub/fonts"

# ---- desktop ----------------------------------------------------------------
png "$A/wallpaper-dark.svg"  "$CH/usr/share/backgrounds/kestrel/kestrel-dark.png"  1920 1080
png "$A/wallpaper-light.svg" "$CH/usr/share/backgrounds/kestrel/kestrel-light.png" 1920 1080
cp  "$CH/usr/share/backgrounds/kestrel/kestrel-dark.png" "$CH/usr/share/backgrounds/kestrel/login.png"

# ---- logo / icon ---------------------------------------------------------------
cp "$A/logo.svg" "$CH/usr/share/icons/hicolor/scalable/apps/kestrel.svg"
png "$A/logo.svg" "$CH/usr/share/icons/hicolor/48x48/apps/kestrel.png"   48  48
png "$A/logo.svg" "$CH/usr/share/icons/hicolor/128x128/apps/kestrel.png" 128 128
png "$A/logo.svg" "$CH/usr/share/pixmaps/kestrel-logo.png" 256 256

# ---- Plymouth ---------------------------------------------------------------------
P="$CH/usr/share/plymouth/themes/kestrel"
png "$A/logo.svg" "$P/logo.png" 160 160
convert -size 260x4 xc:none -fill "#ffffff30"      -draw "roundrectangle 0,0 259,3 2,2" "$P/bar-bg.png"
convert -size 260x4 xc:none -fill "#${ACCENT}"     -draw "roundrectangle 0,0 259,3 2,2" "$P/bar-fg.png"

# ---- BIOS boot menu (syslinux needs a 640x480 PNG) -------------------------------------
tmp="$(mktemp --suffix=.png)"; trap 'rm -f "$tmp"' EXIT
png "$A/wallpaper-dark.svg" "$tmp" 1280 720
convert "$tmp" -resize 640x480^ -gravity center -extent 640x480 \
        -fill "#00000070" -draw "rectangle 0,0 639,479" "$BIN/isolinux/splash.png"

# ---- UEFI boot menu (GRUB theme) -----------------------------------------------------------
G="$BIN/boot/grub/kestrel"
png "$A/wallpaper-dark.svg" "$G/background.png" 1280 720
convert -size 8x8 "xc:#${ACCENT}e0" "$G/select_c.png"

# GRUB fonts: DejaVu converted to .pf2 so the menu is not stuck with the blocky default font.
GRUB_FONT_REG="Unifont Regular 16"; GRUB_FONT_BOLD="Unifont Regular 16"
reg=/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf
bold=/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf
if command -v grub-mkfont >/dev/null && [ -f "$reg" ] && [ -f "$bold" ]; then
  grub-mkfont -s 18 -o "$BIN/boot/grub/fonts/dejavu-regular-18.pf2" "$reg"
  grub-mkfont -s 30 -o "$BIN/boot/grub/fonts/dejavu-bold-30.pf2"    "$bold"
  GRUB_FONT_REG="DejaVu Sans Regular 18"; GRUB_FONT_BOLD="DejaVu Sans Bold 30"
else
  warn "grub-mkfont or DejaVu not found: GRUB menu will use the built-in Unifont."
fi

cat > "$G/theme.txt" <<EOF
# ${DISTRO_NAME} GRUB theme (generated)
title-text: ""
desktop-image: "background.png"
desktop-image-scale-method: "crop"
desktop-color: "#0b1020"
terminal-font: "${GRUB_FONT_REG}"
terminal-left: "6%"
terminal-top: "8%"
terminal-width: "88%"
terminal-height: "80%"

+ label {
    top = 9%
    left = 0
    width = 100%
    align = "center"
    text = "${DISTRO_NAME} ${DISTRO_VERSION}"
    font = "${GRUB_FONT_BOLD}"
    color = "#ffffff"
}
+ label {
    top = 17%
    left = 0
    width = 100%
    align = "center"
    text = "${DISTRO_TAGLINE}"
    font = "${GRUB_FONT_REG}"
    color = "#9fb0d0"
}
+ boot_menu {
    left = 25%
    top = 28%
    width = 50%
    height = 52%
    item_font = "${GRUB_FONT_REG}"
    selected_item_font = "${GRUB_FONT_REG}"
    item_color = "#cfd8ea"
    selected_item_color = "#ffffff"
    item_height = 36
    item_padding = 10
    item_spacing = 6
    icon_width = 0
    icon_height = 0
    selected_item_pixmap_style = "select_*.png"
}
+ label {
    id = "__timeout__"
    top = 90%
    left = 0
    width = 100%
    align = "center"
    text = "Starting in %d seconds   -   press any key to stop the countdown"
    font = "${GRUB_FONT_REG}"
    color = "#8a94a6"
}
+ label {
    top = 94%
    left = 0
    width = 100%
    align = "center"
    text = "Up/Down: select    Enter: boot    e: edit    c: command line"
    font = "${GRUB_FONT_REG}"
    color = "#5f6b82"
}
EOF
info "Branding assets ready"
