#!/usr/bin/env bash
# Verify the build host has what live-build needs.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib.sh
. "$ROOT/scripts/lib.sh"

PKGS="live-build debootstrap debian-archive-keyring squashfs-tools xorriso syslinux syslinux-common
isolinux syslinux-utils mtools dosfstools grub-common grub-pc-bin grub-efi-amd64-bin zstd rsync
imagemagick librsvg2-bin fonts-dejavu-core"

missing=()
for p in $PKGS; do
  dpkg -s "$p" >/dev/null 2>&1 || missing+=("$p")
done
if [ "${#missing[@]}" -gt 0 ]; then
  warn "Missing host packages: ${missing[*]}"
  die  "Install them with:  sudo apt install ${missing[*]}   (or use: make docker-iso)"
fi
command -v lb >/dev/null || die "lb (live-build) not found"

free_gb=$(df -Pk "$ROOT" | awk 'NR==2{printf "%d", $4/1048576}')
[ "$free_gb" -ge 12 ] || warn "Only ${free_gb} GB free in $ROOT; a build wants ~12 GB."

if ! grep -qi '^ID=debian' /etc/os-release 2>/dev/null; then
  warn "Host is not Debian. It usually works, but the Docker builder (make docker-iso) is the supported path."
fi
info "Host looks fine (live-build $(dpkg-query -W -f='${Version}' live-build))"
