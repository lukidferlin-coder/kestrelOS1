# Kestrel OS — reproducible build system

A Debian 13 "trixie" (current stable) live distribution that boots from USB on BIOS and UEFI,
built with `live-build`, aimed at old and low-spec hardware. Name, colours and content are all
set in `config.env`; rename it by editing a few lines.

> **Status:** written without network access, so the full build has **not been run yet**. Syntax-checked,
> template rendering and boot-menu generation were tested in a dry run. Expect to fix small things
> (usually a renamed package) on the first real build. See "First build" below.

## First build

    make docker-iso            # pinned debian:trixie container, needs Docker (recommended)
    # or, on a Debian 13 host:
    sudo apt install live-build debootstrap squashfs-tools xorriso syslinux syslinux-common isolinux \
         syslinux-utils mtools dosfstools grub-pc-bin grub-efi-amd64-bin grub-common zstd rsync \
         imagemagick librsvg2-bin fonts-dejavu-core
    make iso

Result: `out/kestrel-1.0-amd64.iso` + `.sha256` (~1.3-1.6 GB with every feature; ~15-60 min).
Test before touching real hardware: `make test` (BIOS), `make test-uefi`, `make test-usb` (persistence).
Write to a stick: `sudo scripts/write-usb.sh out/*.iso /dev/sdX`.
If a package name is rejected: `make check-packages` inside the container lists the bad names.

## Design decisions

| Choice | Why |
|---|---|
| **Debian 13 trixie** | Current stable (supported to 2030). It has **no i386 kernel**; 32-bit images need `make i386` (bookworm, LTS). |
| **Xfce 4.20** (not LXQt / Openbox) | GTK3 shares libraries with Firefox, Thunar, Mousepad (one toolkit in RAM; LXQt would add Qt next to GTK apps). `xfconf` makes the dark/light toggle scriptable. Compositor is optional. Openbox+tint2 is lighter but you hand-build settings, mounting, polkit and theming and it feels less polished. |
| **LightDM + gtk-greeter** | Themeable, tiny, works with live-config autologin. |
| **zram + earlyoom + sysctl tuning** | Biggest practical win on 1-2 GB RAM. |
| **zstd squashfs** | Faster decompression on slow CPUs than xz (ISO is a bit larger). `SQUASHFS_COMP=xz` for smaller. |
| **Adaptive effects** | Compositing is enabled at first login only with >= 3 GB RAM (or never with boot option `kestrel.lowfx`). |
| **Materia-derived themes + Papirus + Breeze cursors + Inter** | `Kestrel-Light` / `Kestrel-Dark` are generated at build time from Materia with your accent colour layered on. |

## Features

* **Boot menu (UEFI: themed GRUB, BIOS: themed syslinux):** Live from USB, Live **toram**, Live **persistence**,
  Safe graphics, Troubleshooting (UEFI), language/keyboard/timezone picker (11 presets), boot from disk / firmware setup.
* **Preseeding:** defaults from `config.env` (`LOCALE KEYBOARD TIMEZONE HOSTNAME USERNAME`), overridable per boot
  from the menu or by kernel parameters (`live-config.locales=hr_HR.UTF-8 live-config.keyboard-layouts=hr ...`).
* **Persistence:** `sudo kestrel-persistence` (live session, menu entry "Set Up Persistence") or `make persistence DEV=/dev/sdX`
  creates a partition labelled `persistence` in the free space after the image. Reboot with the persistence entry.
* **Dark/light toggle:** panel button, Welcome app switch, or `kestrel-theme toggle|dark|light`. Switches GTK, Qt (via GTK platform theme),
  window borders, icons, cursor, wallpaper and the freedesktop colour-scheme (Firefox, libadwaita).
* **Apps:** Firefox ESR, Thunar, Mousepad, Xfce Terminal, mpv, Ristretto, Atril, AbiWord + Gnumeric, NetworkManager (+ applet),
  Synaptic, Xfce Task Manager + htop, GParted, Welcome app, Calamares installer, firmware (`firmware-linux-free/nonfree`, iwlwifi, realtek, atheros, brcm).
  Choose groups with `FEATURES=` in `config.env`.
* **Branding:** os-release (diverted, survives upgrades), issue/motd, Plymouth theme, LightDM greeter, wallpapers, Calamares branding.

## Customising

Edit `config.env` (or `local.env`, or pass env vars: `DISTRO_NAME=Foo ACCENT=ff6b6b ./build.sh`). Artwork masters are in `assets/*.svg`.
Package lists: `overlay/config/package-lists/`. Files copied into the image: `overlay/config/includes.chroot/`.
Build-time scripts: `overlay/config/hooks/live/`.

## Layout

    build.sh  config.env  Makefile  Dockerfile
    assets/              SVG masters (logo, wallpapers)
    scripts/             lib, check-host, check-packages, gen-branding, clean, write-usb, test-qemu, measure-ram
    overlay/auto/        live-build auto scripts
    overlay/config/      package lists, includes.chroot, hooks (chroot + binary boot-menu generator)
    build/ out/          generated (git-ignored); the ISO lands in out/

## RAM budget (~400 MB idle)

The design targets it: no xfce4-goodies, no recommends, no CUPS/Avahi/Bluetooth/colord, volatile journald,
zram, compositing off on small machines. **Not measured yet.** After booting, run `scripts/measure-ram.sh`
(it reports real used memory and the top consumers). If over budget, first try `FEATURES=""`-style trimming,
dropping `gvfs-backends`, `spice-vdagent`, and `xfce4-notifyd`. Note: `toram` needs RAM >= ISO squashfs size + working
set (about 3 GB+); on 1-2 GB machines use the normal "run from USB" entry.

## i386 (optional)

Trixie dropped i386 as a regular architecture, so 32-bit needs Debian 12: `make i386`
(`ARCH=i386 SUITE=bookworm KERNEL_FLAVOUR=686`; use `686-pae` if every target CPU has PAE).
Bookworm is now oldstable/LTS, packages such as `qt6-gtk-platformtheme` may not exist there: use
`make check-packages` and edit lists. Only BIOS boot is built for i386. Untested.

## Known limitations / things to verify on first run

* Calamares branding patches `branding.desc`/`settings.conf` with sed on top of `calamares-settings-debian`; run a test install in QEMU.
* Panel plugin XML and the accent CSS overlay were written from memory of Xfce 4.20/Materia; if the panel looks default, check `~/.config/xfce4/xfconf`.
* GRUB font names (`DejaVu Sans Regular 18`) depend on `grub-mkfont`; it falls back to Unifont.
* Secure Boot: `SECURE_BOOT=auto`; custom kernel modules are not signed.
* Live user password is `live` (live-config default). Change it for anything but demos.
* `SNAPSHOT=YYYYMMDDTHHMMSSZ` pins packages to snapshot.debian.org for bit-for-bit-ish rebuilds (best effort).
