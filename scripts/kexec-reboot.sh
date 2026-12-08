#!/bin/sh
# Reboot via kexec (skips firmware/bootloader): extract the kernel and initrd
# from the UKI, load them with the running kernel's command line, then run a
# normal systemd kexec shutdown.
# Must run as root: install root-owned and allow it in sudoers, see README.
#   sudo install -o root -g root -m 755 scripts/kexec-reboot.sh /usr/local/bin/wedgewood-kexec
set -eu

uki=${WEDGEWOOD_UKI:-/boot/EFI/Linux/arch-linux.efi}

d=$(mktemp -d)
trap 'rm -rf -- "$d"' EXIT

objcopy -O binary --only-section=.linux "$uki" "$d/vmlinuz"
objcopy -O binary --only-section=.initrd "$uki" "$d/initrd"
[ -s "$d/vmlinuz" ] && [ -s "$d/initrd" ] || { echo "empty kernel/initrd from $uki" >&2; exit 1; }

kexec -s -l "$d/vmlinuz" --initrd="$d/initrd" --command-line="$(cat /proc/cmdline)"
systemctl kexec
