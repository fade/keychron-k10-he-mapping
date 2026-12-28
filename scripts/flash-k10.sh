#!/bin/sh
# Flash Keychron K10 HE ANSI (3434:0EA0) firmware v1.2.0 over STM32 DFU.
# Start this BEFORE putting the keyboard in its bootloader: it checks
# everything first, then waits for the bootloader and flashes unattended.
#
# The firmware image is not in this repository. Download v1.2.0 for the K10 HE
# ANSI (PID 0x0EA0) from Keychron's K10 HE firmware page into firmware/ at the
# top of this repository. The checksum below pins that exact file.
set -eu

top=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)
fw="$top/firmware/k10_he_ansi_v1.2.0_2605281106.bin"
sum=62849a3c13c24227d5b32e8d6cdec767ca591a8d64b5032414d77e39cc53d386
log="$HOME/flash-k10.log"
dfu=0483:df11

die() { echo "STOP: $*" >&2; exit 1; }

command -v dfu-util >/dev/null || die "dfu-util is not installed (sudo pacman -S dfu-util qmk-udev)"
test -e /usr/lib/udev/rules.d/50-qmk.rules || test -e /etc/udev/rules.d/50-qmk.rules \
    || die "qmk-udev is not installed (sudo pacman -S qmk-udev), so the bootloader would be root-only"
test -f "$fw" || die "firmware not found: $fw (download v1.2.0 from Keychron's K10 HE firmware page)"
echo "$sum  $fw" | sha256sum -c --quiet - || die "firmware checksum does not match"
# A keyboard left in its bootloader by a failed flash shows only the DFU device.
lsusb -d 3434:0ea0 >/dev/null || lsusb -d "$dfu" >/dev/null \
    || die "neither the K10 HE (3434:0ea0) nor its bootloader ($dfu) is connected"

echo "Checks passed. Now, using the mouse or another keyboard if you need to:"
echo "  1. unplug the K10 cable"
echo "  2. set the mode switch to Cable"
echo "  3. hold Esc and plug the cable back in, then let go"
echo "Waiting up to 5 minutes for the STM32 bootloader ($dfu)..."

i=0
until lsusb -d "$dfu" >/dev/null 2>&1; do
    i=$((i + 1))
    [ "$i" -le 300 ] || die "no bootloader after 5 minutes; nothing was flashed"
    sleep 1
done
sleep 2
echo "Bootloader found. Flashing; do not unplug. Log: $log"

if dfu-util -a 0 -d "$dfu" -s 0x08000000:leave -D "$fw" >"$log" 2>&1; then
    echo "Flash finished."
else
    rc=$?
    # dfu-util often reports an error on the final :leave reset even after a good write.
    if grep -q -E 'File downloaded successfully|Download done' "$log"; then
        echo "Flash written; dfu-util exited $rc on the reset step, which is usual."
    else
        tail -n 15 "$log"
        die "dfu-util failed (exit $rc). The bootloader is in ROM: replug with Esc held and run this again."
    fi
fi

echo "Waiting for the keyboard to come back..."
i=0
until lsusb -d 3434:0ea0 >/dev/null 2>&1; do
    i=$((i + 1))
    [ "$i" -le 30 ] || { echo "Not back after 30 s: unplug and replug the K10 (no Esc)."; exit 0; }
    sleep 1
done
sleep 1
for d in /sys/bus/usb/devices/*; do
    if [ "$(cat "$d/idVendor" 2>/dev/null)" = 3434 ] && [ "$(cat "$d/idProduct" 2>/dev/null)" = 0ea0 ]; then
        echo "K10 HE is back, bcdDevice $(cat "$d/bcdDevice") (0120 is firmware 1.2.0)."
    fi
done
echo "Next: load profiles/xkb_native_f19.json in the Launcher, then move the slider to Mac, press Caps Lock to turn it off, and move the slider back to Win."
