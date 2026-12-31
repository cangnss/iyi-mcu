#!/bin/sh
# Compares every address and bit in chips/rp2350/rp2350.iyi with Raspberry Pi's
# own C headers:
#   git clone --depth 1 https://github.com/raspberrypi/pico-sdk
#   sh test/oracle/rp2350.sh pico-sdk
set -eu
regs=$1/src/rp2350/hardware_regs/include/hardware/regs
here=$(CDPATH= cd "$(dirname "$0")/../.." && pwd -P)
[ -d "$regs" ] || { echo "no headers in $regs" >&2; exit 1; }
sed -n 's/^  \([A-Z][A-Z0-9_]*\) *= *\(0x[0-9a-f]*\)_u.*/\1 \2/p' "$here/chips/rp2350/rp2350.iyi" >/tmp/rp2350.$$
trap 'rm -f /tmp/rp2350.$$' EXIT
same=0 wrong=0
while read -r name ours; do
  theirs=$(sed -n "s/^#define $name  *_u(\(0x[0-9a-fA-F]*\)).*/\1/p" "$regs"/*.h | head -1)
  if [ -n "$theirs" ] && [ $((ours)) = $((theirs)) ]; then same=$((same + 1))
  else wrong=$((wrong + 1)); echo "  $name: $ours here, ${theirs:-nothing} there"; fi
done </tmp/rp2350.$$
echo "$same the same, $wrong not"
[ $wrong = 0 ] && [ $same -gt 0 ]
