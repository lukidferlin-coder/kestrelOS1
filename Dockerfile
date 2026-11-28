# Pinned build host: Debian stable with every live-build dependency.
#   docker build -t kestrel-builder .
#   docker run --rm --privileged -v "$PWD":/work -w /work kestrel-builder ./build.sh
# (--privileged is required: live-build mounts /proc, /sys and /dev inside the chroot.)
FROM debian:trixie
ENV DEBIAN_FRONTEND=noninteractive
# Enable non-free-firmware etc. so `make check-packages` can resolve firmware packages.
RUN if [ -f /etc/apt/sources.list.d/debian.sources ]; then \
      sed -i 's/^Components: main$/Components: main contrib non-free non-free-firmware/' /etc/apt/sources.list.d/debian.sources; \
    fi
RUN apt-get update && apt-get install -y --no-install-recommends \
      live-build debootstrap debian-archive-keyring squashfs-tools xorriso \
      syslinux syslinux-common isolinux syslinux-utils mtools dosfstools \
      grub-common grub-pc-bin grub-efi-amd64-bin zstd rsync sudo ca-certificates \
      imagemagick librsvg2-bin fonts-dejavu-core fonts-inter gnupg xz-utils \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /work
