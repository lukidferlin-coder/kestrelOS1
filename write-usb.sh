#!/usr/bin/env bash
# Write a Kestrel ISO to a USB stick (hybrid image: BIOS + UEFI).
#   sudo scripts/write-usb.sh out/kestrel-1.0-amd64.iso /dev/sdX
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=lib.sh
. "$ROOT/scripts/lib.sh"

[ $# -eq 2 ] || die "usage: $0 IMAGE.iso /dev/sdX"
ISO="$1"; DEV="$2"
[ "$(id -u)" -eq 0 ] || exec sudo "$0" "$@"
[ -f "$ISO" ] || die "no such file: $ISO"
[ -b "$DEV" ] || die "$DEV is not a block device"
case "$(lsblk -dno TYPE "$DEV")" in disk) ;; *) die "$DEV is not a whole disk (use /dev/sdX, not /dev/sdX1)";; esac

# Refuse disks that hold the running system or are not removable/USB, unless forced.
rootdisk="$(lsblk -no PKNAME "$(findmnt -no SOURCE /)" 2>/dev/null | head -n1 || true)"
[ "/dev/$rootdisk" != "$DEV" ] || die "$DEV holds the running system. Refusing."
tran="$(lsblk -dno TRAN "$DEV" || true)"; rm_flag="$(lsblk -dno RM "$DEV" || true)"
if [ "$tran" != usb ] && [ "$rm_flag" != 1 ] && [ "${FORCE:-0}" != 1 ]; then
  die "$DEV does not look like a USB/removable disk. Re-run with FORCE=1 if you are certain."
fi

lsblk -o NAME,SIZE,MODEL,TRAN,MOUNTPOINTS "$DEV"
warn "ALL DATA ON $DEV WILL BE DESTROYED."
read -r -p "Type the device name again to confirm ($DEV): " ans
[ "$ans" = "$DEV" ] || die "aborted"

umount "${DEV}"?* 2>/dev/null || true
info "Writing $(basename "$ISO") to $DEV ..."
dd if="$ISO" of="$DEV" bs=4M conv=fsync oflag=direct status=progress
sync
info "Done. Remaining space on the stick can hold persistence:"
info "  sudo overlay/config/includes.chroot/usr/sbin/kestrel-persistence -d $DEV     (or: make persistence DEV=$DEV)"
