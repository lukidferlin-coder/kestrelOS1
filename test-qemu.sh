#!/usr/bin/env bash
# Boot the ISO in QEMU.
#   scripts/test-qemu.sh out/kestrel-1.0-amd64.iso [--uefi] [--usb] [--ram MB] [--persist-disk FILE]
#   --usb            attach the ISO as a USB mass-storage disk (how real hardware sees it)
#   --uefi           boot with OVMF firmware instead of SeaBIOS (needs the `ovmf` package)
#   --persist-disk   use FILE (raw image, created if absent) as the "USB stick"; ISO is copied in first
set -euo pipefail
ISO="${1:?usage: $0 ISO [--uefi] [--usb] [--ram MB] [--persist-disk FILE]}"; shift
RAM=1536; UEFI=0; USB=0; PDISK=""
while [ $# -gt 0 ]; do
  case "$1" in
    --uefi) UEFI=1 ;; --usb) USB=1 ;; --ram) RAM="$2"; shift ;; --persist-disk) PDISK="$2"; shift ;;
    *) echo "unknown option $1" >&2; exit 1 ;;
  esac; shift
done
args=(-m "$RAM" -smp 2 -device virtio-vga -device intel-hda -device hda-duplex -nic user,model=virtio-net-pci)
[ -w /dev/kvm ] && args+=(-enable-kvm -cpu host)
if [ "$UEFI" -eq 1 ]; then
  fw=""; for c in /usr/share/ovmf/OVMF.fd /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/qemu/OVMF.fd; do [ -f "$c" ] && fw="$c" && break; done
  [ -n "$fw" ] || { echo "OVMF firmware not found (apt install ovmf)" >&2; exit 1; }
  args+=(-bios "$fw")
fi
if [ -n "$PDISK" ]; then
  if [ ! -f "$PDISK" ]; then
    echo "Creating 4 GiB USB-stick image $PDISK from the ISO (leaves free space for persistence)"
    truncate -s 4G "$PDISK"; dd if="$ISO" of="$PDISK" conv=notrunc status=none
  fi
  args+=(-drive if=none,id=stick,file="$PDISK",format=raw -device qemu-xhci -device usb-storage,drive=stick,bootindex=1)
elif [ "$USB" -eq 1 ]; then
  args+=(-drive if=none,id=stick,file="$ISO",format=raw,readonly=on -device qemu-xhci -device usb-storage,drive=stick,bootindex=1)
else
  args+=(-cdrom "$ISO" -boot d)
fi
exec qemu-system-x86_64 "${args[@]}"
