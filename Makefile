# Convenience wrapper around the scripts. Run `make help`.
SHELL := /bin/bash
ISO   ?= $(lastword $(sort $(wildcard out/*.iso)))

.PHONY: help iso i386 stage check-packages test test-uefi test-usb usb persistence clean distclean docker-image docker-iso
help:
	@echo "make iso               build the amd64 ISO (needs root/sudo, ~12 GB disk)"
	@echo "make i386              build a 32-bit ISO on Debian bookworm (see README)"
	@echo "make stage             render the live-build tree into ./build without building"
	@echo "make check-packages    verify package names against the local apt (best run in the Docker image)"
	@echo "make test              boot the ISO in QEMU (BIOS, CD-ROM)"
	@echo "make test-uefi         boot the ISO in QEMU with OVMF (UEFI)"
	@echo "make test-usb          boot a 4 GiB USB-stick image in QEMU (for testing persistence)"
	@echo "make usb DEV=/dev/sdX  write the ISO to a USB stick"
	@echo "make persistence DEV=/dev/sdX   add a persistence partition to a written stick"
	@echo "make docker-iso        build inside a pinned debian:trixie container (reproducible host)"
	@echo "make clean | distclean"

iso:            ; bash ./build.sh
i386:           ; ARCH=i386 SUITE=bookworm KERNEL_FLAVOUR=686 bash ./build.sh
stage:          ; bash ./build.sh --stage-only
check-packages: ; bash scripts/check-packages.sh
test:           ; bash scripts/test-qemu.sh $(ISO)
test-uefi:      ; bash scripts/test-qemu.sh $(ISO) --uefi
test-usb:       ; bash scripts/test-qemu.sh $(ISO) --persist-disk out/usb-test.img
usb:            ; @test -n "$(DEV)" || { echo "usage: make usb DEV=/dev/sdX"; exit 1; }
	sudo bash scripts/write-usb.sh $(ISO) $(DEV)
persistence:    ; @test -n "$(DEV)" || { echo "usage: make persistence DEV=/dev/sdX"; exit 1; }
	sudo bash overlay/config/includes.chroot/usr/sbin/kestrel-persistence -d $(DEV)
clean:          ; bash scripts/clean.sh
distclean:      ; bash scripts/clean.sh --all

docker-image:
	docker build -t kestrel-builder .
docker-iso: docker-image
	docker run --rm --privileged -v "$(CURDIR)":/work -w /work -e SOURCE_DATE_EPOCH -e ARCH -e SUITE kestrel-builder bash ./build.sh
