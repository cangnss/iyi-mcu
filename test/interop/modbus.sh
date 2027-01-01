#!/bin/sh
# iyi-modbus, the package for computers, against the Modbus device of this
# repository: on each emulated board, or on a real one.
#
#   sh test/interop/modbus.sh                             the emulators
#   ./mcu upload test/interop/device.iyi pico2
#   sh test/interop/modbus.sh /dev/cu.usbmodemiyi1        a real board
#
# Needs iyi 0.22 on PATH.
set -eu
here=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
root=$(dirname "$(dirname "$here")")
work=$root/.build/interop
mkdir -p "$work"
(cd "$here" && iyi build check.iyi -o "$work/check")
[ $# = 0 ] || exec "$work/check" "$1"
bad=0
for board in qemu-cortex-m3 qemu-cortex-m33 qemu-rv32; do
  echo "$board"
  (cd "$root" && MCU_OUT="" ./mcu build test/interop/device.iyi "$board" >/dev/null)
  . "$root/boards/$board/board.conf"
  port=5021
  $emulator -display none -monitor none -serial "tcp:127.0.0.1:$port,server=on,wait=off" -kernel "$root/.build/$board/device/program.elf" </dev/null >"$work/emulator.txt" 2>&1 &
  running=$!
  sleep 1
  "$work/check" $port || bad=1
  kill $running
  wait $running 2>/dev/null || true
done
exit $bad
