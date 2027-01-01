#!/bin/sh
# The three sums test/programs/bme280.iyi must print, by Bosch's own driver:
#   git clone --depth 1 https://github.com/boschsensortec/BME280_SensorAPI
#   sh test/oracle/bme280.sh BME280_SensorAPI
set -eu
here=$(CDPATH= cd "$(dirname "$0")" && pwd -P)
out=$(mktemp)
trap 'rm -f "$out"' EXIT
${CC:-cc} -O1 -fwrapv -DBME280_64BIT_ENABLE -I"$1" "$here/bme280_sums.c" -o "$out"
"$out"
