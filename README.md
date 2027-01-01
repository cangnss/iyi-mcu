# iyi-mcu

*[Türkçe](README.tr.md)*

Programs for microcontrollers in [iyi](https://iyi.dev): no operating system, no garbage collector and no C under them.

> **An early experiment.** Programs run in an emulator, on three kinds of processor. The Raspberry Pi Pico 2 is built for, and has not been tried on a real one yet.

```crystal
struct Oven
  @@heat : Int32 = 285

  def self.warm(by : Int32) : Nil
    @@heat = @@heat + by
  end

  def self.heat : Int32
    @@heat
  end
end

6.times do |i|
  Oven.warm 5
  print "step "
  print i + 1
  puts Oven.heat > 300 ? ": lamp on" : ": lamp off"
end
```

## Try it

On a Mac:

```bash
brew install llvm lld qemu
./mcu setup
./mcu run examples/thermostat.iyi
./mcu run examples/temperature.iyi qemu-rv32
MCU_SECONDS=0 ./mcu run examples/oven.iyi
```

On Debian or Ubuntu the first line is `sudo apt install clang lld llvm qemu-system-arm qemu-system-misc git curl`.

The last one goes on until Ctrl-C.

`setup` runs once. It takes about a minute after the downloads, and up to 7 GB of memory. An installed iyi is not needed and not touched.

| Command | What it does |
|---|---|
| `./mcu run PROGRAM.iyi [BOARD]` | builds the program and runs it |
| `./mcu build PROGRAM.iyi [BOARD]` | builds it and says how much room it takes |
| `./mcu upload PROGRAM.iyi [BOARD]` | puts it on a real board, and leaves the USB port to other programs |
| `./mcu listen` | shows what the board on USB writes |
| `./mcu find` | says which board is on USB, and changes nothing |
| `./mcu test` | runs every test on every board |
| `./mcu doctor` | says which tools are missing |
| `./mcu boards` | lists the boards |

| Setting | What it does |
|---|---|
| `MCU_SECONDS=30` | how long a program may run in the emulator: 10 when not said, 0 for no end |
| `MCU_LINE=FILE` | the emulator's serial line is not shown but left open for another program, as a board's USB port is. Its name is in `FILE` while the program runs. What the program writes before somebody opens the line is lost |
| `MCU_OUT=FOLDER` | where what is built goes, as `FOLDER/BOARD/PROGRAM/`: `.build` when not said |

For a program that calls `./mcu`: stopping it with SIGTERM or SIGINT stops the emulator too. SIGKILL does not. `./mcu find` writes `pico2 drive PLACE` for a board that waits for a program and `pico2 running PORT` for one that runs a program of iyi, and ends with 1 when there is none.

| Board | Processor |
|---|---|
| `qemu-cortex-m3` (used when none is named) | ARM Cortex-M3, in the emulator |
| `qemu-cortex-m33` | ARM Cortex-M33, the Pico 2's kind, in the emulator |
| `qemu-rv32` | 32-bit RISC-V, in the emulator |
| `pico2` | Raspberry Pi Pico 2, a real board. **Not tried yet** |

## A light on the Pico 2

```crystal
led = Pin.output(LED)

while true
  led.toggle
  wait 500
end
```

```bash
./mcu run examples/blink.iyi pico2
```

The first time, hold the board's BOOTSEL button while you plug in the USB cable. The program is copied, starts by itself, and what it writes with `puts` appears in the terminal. From then on the button is not needed: `./mcu run` asks the running program to make way.

A new board? [The day the board comes](docs/first-day.md) has the order in which to try it.

`./mcu listen` shows what a program that is already on the board writes. Before anyone listens, the last kilobyte is kept.

| In a program | What it does |
|---|---|
| `Pin.output(25)` | a pin to switch: `on`, `off`, `toggle`, `set(true)`. `LED` is the light on the board |
| `Pin.input(15)` | a pin for a button between it and GND: `pressed?` |
| `wait 500` | waits 500 milliseconds |
| `microseconds` | the time since the start; begins again at 0 every 71 minutes |
| `puts` | writes to the computer over USB, and to the serial port on GP0, 115200 bits a second |
| `chip_temperature` | how warm the chip is, in degrees, as `Float64`. A rough number: a few degrees off is usual |
| `Usb.read?` | the next byte the computer sent, or `nil` |

A program that panics makes the light blink fast.

## A knob, a dimmer, a servo

```crystal
knob = Pin.analog(26)
light = Pin.pwm(LED)

while true
  light.share = knob.read * 16
  wait 10
end
```

`examples/knob.iyi` needs a knob (a potentiometer of 10 kOhm): its ends to 3V3 and GND, its middle to GP26. `examples/breathe.iyi` needs nothing but the board.

| In a program | What it does |
|---|---|
| `Pin.analog(26)` | a pin that measures a voltage: GP26, GP27 or GP28 |
| `knob.read`, `knob.millivolts` | 0 to 4095, or 0 to 3300: sixteen measurements, averaged |
| `Pin.pwm(15)`, `Pin.pwm(15, 50)` | a pin that goes on and off quickly: 1000 times a second, or 50 |
| `light.percent = 30` | on for 30 percent of the time. `light.share` is the same from 0 to 65535 |
| `servo.microseconds = 1500` | on for so long each time, as a servo wants it |

Never put more than 3.3 volts on a pin: it breaks the chip. A pin cannot drive a motor by itself, that takes a driver. Neighbours such as GP14 and GP15 have one PWM speed between them, and GP0 and GP16 one output: a program that asks for more panics.

## A Modbus device

Modbus is how meters, drives and PLCs talk in a plant. A program can be such a device: `Modbus` keeps its numbers and answers the computer.

```crystal
led = Pin.output(LED)
Modbus.start 1

while true
  Modbus.set_input 0, (chip_temperature * 10.0).round.to_i
  led.set Modbus.coil?(0)
  Modbus.serve 10
end
```

`examples/modbus_device.iyi` is this with a clock. Put it on the Pico 2, then ask it from the computer with [iyi-modbus](https://github.com/cangnss/iyi-modbus), which needs [iyi](https://iyi.dev) 0.22 installed:

```bash
./mcu upload examples/modbus_device.iyi pico2
cd examples/computer
iyi run light.iyi -- /dev/cu.usbmodemiyi1
iyi run light.iyi -- /dev/cu.usbmodemiyi1 on
```

The first `iyi run` prints the temperature and the light, the second switches the light on. On Linux the port is `/dev/ttyACM0` or near it.

| In a program | What it does |
|---|---|
| `Modbus.start 1` | this is device 1, and the line is Modbus' from here on: `puts` keeps off it |
| `Modbus.serve 10` | answers for 10 milliseconds, in the place of `wait`. A program that does not serve does not answer |
| `Modbus.set_input 0, 235` | a number the computer reads (input register) |
| `Modbus.holding(0)`, `set_holding` | a number both read and write (holding register) |
| `Modbus.set_discrete 0, true` | a yes or no the computer reads (discrete input) |
| `Modbus.coil?(0)`, `set_coil` | a yes or no both read and write (coil) |

There are 64 of each kind, from address 0. It answers functions 1 to 6, 15 and 16, as Modbus RTU. Anyone on the line can write: Modbus has no passwords.

On the Pico 2 the line is the USB cable. An RS-485 line, as in a plant, is not there yet.

## A sensor

The BME280 measures the temperature, the humidity and the pressure of the air. It talks over I2C, two wires that many sensors can share. Connect it while the USB cable is out:

| BME280 | Pico 2 |
|---|---|
| VIN or VCC | 3V3 (pin 36) |
| GND | GND (pin 38) |
| SDA | GP4 (pin 6) |
| SCL | GP5 (pin 7) |

```bash
./mcu run examples/i2c_scan.iyi pico2
./mcu run examples/weather.iyi pico2
```

The first one says which addresses answer: 118 or 119 for a BME280. If nobody does, a wire is wrong. The second one writes the numbers every two seconds.

| In a program | What it does |
|---|---|
| `Bme280.read` | measures once. `false` when no sensor answers. It may be plugged in later |
| `Bme280.temperature`, `humidity`, `pressure` | the last numbers: degrees Celsius, percent, hPa |
| `Bme280.humidity?` | whether the sensor has humidity. The BMP280, often sold as a BME280, has not |
| `I2C.start 6, 7` | other pins for SDA and SCL: an even one and the next. Without it, GP4 and GP5 |
| `I2C.read(0x76, 0xd0)` | one register of a sensor, or `nil` when it does not answer |
| `I2C.write(0x76, 0xf4, 0x25_u8)` | writes one. `false` when it does not answer |

`examples/weather_station.iyi` puts the numbers on Modbus, and `examples/computer/weather.iyi` reads them on the computer:

```bash
./mcu upload examples/weather_station.iyi pico2
cd examples/computer
iyi run weather.iyi -- /dev/cu.usbmodemiyi1
```

The formulas for the BME280 are those of Bosch's own driver, and give the same numbers (`test/oracle/bme280.sh`).

## How it works

iyi's compiler makes code for computers, and refuses microcontrollers. But before machine code it writes the program in an in-between form, its IR. iyi-mcu takes that and has LLVM do the rest:

```
program.iyi ── iyi's compiler ──> IR ── bridge ──> LLVM ──> program for the chip
```

The bridge has one rule: what it does not know, it refuses by name. A program that is built does what it says, or stops and says why.

| Folder | What is in it |
|---|---|
| `bridge/` | iyi's compiler as a library, and the part that writes LLVM's text |
| `core/` | what every program has: `puts`, `times`, floats, registers, panics, start-up |
| `arch/` | what belongs to a processor: ARM, RISC-V |
| `chips/` | what belongs to a chip: clocks, pins, time, USB, I2C, analog inputs, PWM, its thermometer |
| `parts/` | what any board can use: Modbus, the BME280 |
| `boards/` | what belongs to a board: its memory, its light |
| `docs/embedded/` | the study this work started from |

iyi's compiler is taken at one commit, because its IR may change with any other. `bridge/compiler.patch` changes one line of that copy, so that a struct handed to C is seen and refused.

## Floats

Most small chips have no instructions for `Float64`. iyi-mcu works them out with whole numbers instead, in iyi (`core/soft_float.iyi`), and gives the same bits a computer does: `test/programs/arithmetic.iyi` checks it against `test/oracle/arithmetic.c`.

It costs room and time: a program that uses floats is about 5 KB larger, and each operation takes many instructions where `Int32` takes one. Where every byte or microsecond counts, count in tenths: 235 for 23.5 degrees.

`puts` writes six places after the point at most.

## What it cannot do yet

- Say that it works on a real board. The addresses of the Pico 2 were compared with Raspberry Pi's own headers (`test/oracle/rp2350.sh`), and its programs ran in an emulator that someone else wrote ([rp2350sim](https://github.com/akhenakh/rp2350sim)); the board itself has not been there.
- Be sold as a USB product: the numbers it gives itself are [pid.codes'](https://pid.codes/1209/0001/) for trying things out.
- Talk SPI. Pins, I2C, analog inputs and PWM work on the Pico 2 only.
- Speak Modbus over RS-485.
- Make objects: `.new` of a class, `Array`, `Hash`, and strings with `#{}` need memory to be made in. They are refused.
- Roots, sines and the rest of `std/math`. The four operations, comparing and rounding work.
- Pass a struct to C by value. Pass a pointer to it.
- Show source lines in a debugger.

A variable that an interrupt changes too must be read and written through `Register`. Nothing checks this for you: `test/programs/interrupt.iyi` shows how.

## License

Apache-2.0
