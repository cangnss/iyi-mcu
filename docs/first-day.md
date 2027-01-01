# The day the board comes

*[Türkçe](first-day.tr.md)*

The order in which to try a Pico 2 for the first time. Each step stands on the one before it: when one fails, do not go on, and look at the table below.

You need a Pico 2 and a Micro-USB cable that **carries data**: some only charge. Connect nothing to the board for the first five steps.

## 1. See the board

Hold the BOOTSEL button while you plug in the cable, then let it go.

```bash
./mcu find
```

Expected: `pico2 drive /Volumes/RP2350`. If the Mac asks whether the accessory may connect, allow it.

## 2. Blink the light

```bash
./mcu run examples/blink.iyi pico2
```

Expected: the green light on the board changes every half second. The Mac may say that the disk was not ejected properly. That is normal: the board stops being a disk once it has the program. Ctrl-C leaves the terminal, and the program goes on.

## 3. Load without the button, and let the board try itself

**Without** BOOTSEL:

```bash
./mcu run examples/check_board.iyi pico2
```

Expected: every line begins with `ok`, and the end says `everything is as it should be`. A line that begins with `LOOK` says what is not. Keep all of the output.

## 4. Unplug it and plug it in

Without the button. Expected: the program starts by itself, and the light blinks after about two seconds. `./mcu find` says `pico2 running /dev/cu.usbmodemiyi1`.

## 5. Modbus

```bash
./mcu upload examples/modbus_device.iyi pico2
cd examples/computer
iyi run light.iyi -- /dev/cu.usbmodemiyi1
iyi run light.iyi -- /dev/cu.usbmodemiyi1 on
```

Expected: the first prints the chip's temperature, the second switches the light on.

## 6. The sensor

**Unplug USB** first, then connect the BME280 by the table in the README, check the wires twice, and plug USB in.

```bash
cd ../..
./mcu run examples/i2c_scan.iyi pico2
./mcu run examples/weather.iyi pico2
```

Expected: the first says 118 or 119. The second gives the room's temperature, humidity and pressure. A finger near the sensor makes the temperature rise.

## When it does not work

If the board or the sensor gets hot, or something smells burnt, **unplug USB at once**.

| What happens | What to look at |
|---|---|
| No board in step 1 | Another cable. Straight into the computer, without a hub. Press the button before you plug in, and hold it while you do |
| The board is seen, no light in step 2 | The program may not start. Keep what `./mcu find` says |
| The light blinks, the terminal stays empty | Something may be wrong with USB. Unplug and plug in without the button, and keep what `ls /dev/cu.*` says |
| The light blinks very fast | The program panicked. `./mcu listen` says why |
| Step 3 asks for the button | The running program did not make way. Plug in with BOOTSEL, go on, and make a note of it |
| `nobody answers` | SDA and SCL are swapped, or 3V3 or GND is off |
| No line for the humidity | The sensor is a BMP280, not a BME280 |

To report a failure, give the number of the step, the command and all of the output.
