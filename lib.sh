#!/usr/bin/env bash
# Shared helpers. Sourced by the other scripts, never executed directly.

if [ -t 2 ]; then
  C_B=$'\e[1m'; C_G=$'\e[32m'; C_Y=$'\e[33m'; C_R=$'\e[31m'; C_0=$'\e[0m'
else
  C_B=''; C_G=''; C_Y=''; C_R=''; C_0=''
fi
info() { printf '%s==>%s %s\n'      "$C_G$C_B" "$C_0" "$*" >&2; }
warn() { printf '%swarning:%s %s\n' "$C_Y$C_B" "$C_0" "$*" >&2; }
die()  { printf '%serror:%s %s\n'   "$C_R$C_B" "$C_0" "$*" >&2; exit 1; }

# Every key a user may set in config.env / local.env / environment.
CONFIG_VARS="DISTRO_NAME DISTRO_ID DISTRO_VERSION DISTRO_CODENAME DISTRO_URL DISTRO_TAGLINE
ACCENT ACCENT2 DEFAULT_MODE SUITE ARCH KERNEL_FLAVOUR MIRROR SECURITY_MIRROR SNAPSHOT
SQUASHFS_COMP SECURE_BOOT MEMTEST HOSTNAME USERNAME USER_FULLNAME LOCALE KEYBOARD TIMEZONE
BOOT_TIMEOUT FEATURES FIREFOX_L10N EXTRA_PACKAGES"

# Variables computed from the above; they are available to templates as @@NAME@@ too.
DERIVED_VARS="DISTRO_NAME_UPPER IMAGE_NAME ISO_VOLUME BOOTLOADERS APPEND_BASE
GTK_THEME ICON_THEME CURSOR_THEME WM_THEME WALLPAPER BUILD_MIRROR BUILD_SECURITY_MIRROR APT_OPTIONS BUILD_DATE"

# load_config: source config.env, then local.env, then re-apply environment overrides.
load_config() {
  local root="${ROOT:?ROOT must be set}" v
  declare -A saved=()
  for v in $CONFIG_VARS; do
    if [ -n "${!v+x}" ]; then saved[$v]="${!v}"; fi
  done
  # shellcheck source=/dev/null
  . "$root/config.env"
  # shellcheck source=/dev/null
  if [ -f "$root/local.env" ]; then . "$root/local.env"; fi
  for v in "${!saved[@]}"; do printf -v "$v" '%s' "${saved[$v]}"; done

  # ---- validation ----
  [[ "$DISTRO_ID" =~ ^[a-z][a-z0-9-]*$ ]]  || die "DISTRO_ID must match [a-z][a-z0-9-]*"
  [[ "$ACCENT" =~ ^[0-9A-Fa-f]{6}$ ]]      || die "ACCENT must be 6 hex digits"
  [[ "$ACCENT2" =~ ^[0-9A-Fa-f]{6}$ ]]     || die "ACCENT2 must be 6 hex digits"
  case "$DEFAULT_MODE" in dark|light) ;; *) die "DEFAULT_MODE must be dark or light" ;; esac
  case "$ARCH" in amd64|i386) ;; *) die "ARCH must be amd64 or i386" ;; esac
  if [ "$ARCH" = i386 ] && [ "$SUITE" != bookworm ]; then
    warn "Debian $SUITE has no i386 kernel/installer support; only bookworm (oldstable/LTS) can build i386 images."
  fi

  # ---- derived values ----
  DISTRO_NAME_UPPER="${DISTRO_NAME^^}"
  IMAGE_NAME="${DISTRO_ID}-${DISTRO_VERSION}"
  ISO_VOLUME="$(printf '%s %s' "$DISTRO_NAME_UPPER" "$DISTRO_VERSION" | cut -c1-32)"
  BOOTLOADERS="syslinux,grub-efi"
  [ "$ARCH" = i386 ] && BOOTLOADERS="syslinux"
  APPEND_BASE="boot=live components quiet splash"
  if [ "$DEFAULT_MODE" = dark ]; then
    GTK_THEME="Kestrel-Dark";  ICON_THEME="Papirus-Dark"; CURSOR_THEME="Breeze_Snow"
    WALLPAPER="kestrel-dark.png"
  else
    GTK_THEME="Kestrel-Light"; ICON_THEME="Papirus";      CURSOR_THEME="breeze_cursors"
    WALLPAPER="kestrel-light.png"
  fi
  WM_THEME="$GTK_THEME"
  if [ -n "$SNAPSHOT" ]; then
    BUILD_MIRROR="http://snapshot.debian.org/archive/debian/${SNAPSHOT}/"
    BUILD_SECURITY_MIRROR="http://snapshot.debian.org/archive/debian-security/${SNAPSHOT}/"
    APT_OPTIONS="--yes -o Acquire::Check-Valid-Until=false"
  else
    BUILD_MIRROR="$MIRROR"
    BUILD_SECURITY_MIRROR="$SECURITY_MIRROR"
    APT_OPTIONS="--yes"
  fi
  if [ -n "${SOURCE_DATE_EPOCH:-}" ]; then
    BUILD_DATE="$(date -u -d "@$SOURCE_DATE_EPOCH" +%Y-%m-%d)"
  else
    BUILD_DATE="$(date -u +%Y-%m-%d)"
  fi

  RENDER_VARS="$CONFIG_VARS $DERIVED_VARS"
  # shellcheck disable=SC2086
  export $RENDER_VARS
}

# render_tree DIR: replace every @@VAR@@ in the text files below DIR with its value.
render_tree() {
  local dir="$1" f var val esc
  while IFS= read -r -d '' f; do
    grep -Iq . "$f" 2>/dev/null || continue          # skip binary / empty files
    grep -q '@@[A-Z0-9_]\+@@' "$f" || continue
    for var in $RENDER_VARS; do
      val="${!var-}"
      esc="$(printf '%s' "$val" | sed -e 's/[\\&|]/\\&/g')"
      sed -i "s|@@${var}@@|${esc}|g" "$f"
    done
  done < <(find "$dir" -type f -print0)
  # Catch typos: any placeholder left over is a bug.
  if grep -rIn '@@[A-Z0-9_]\+@@' "$dir" >&2; then
    die "unresolved @@PLACEHOLDER@@ found in $dir (see above)"
  fi
}
