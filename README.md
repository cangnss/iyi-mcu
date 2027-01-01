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
```

On Debian or Ubuntu the first line is `sudo apt install clang lld llvm qemu-system-arm qemu-system-misc git curl`.

`setup` runs once. It takes about a minute after the downloads, and up to 7 GB of memory. An installed iyi is not needed and not touched.

| Command | What it does |
|---|---|
| `./mcu run PROGRAM.iyi [BOARD]` | builds the program and runs it |
| `./mcu build PROGRAM.iyi [BOARD]` | builds it and says how much room it takes |
| `./mcu upload PROGRAM.iyi [BOARD]` | puts it on a real board, and leaves the USB port to other programs |
| `./mcu listen` | shows what the board on USB writes |
| `./mcu test` | runs every test on every board |
| `./mcu doctor` | says which tools are missing |
| `./mcu boards` | lists the boards |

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
| `chips/` | what belongs to a chip: clocks, pins, time, USB, its thermometer |
| `parts/` | what any board can use: Modbus |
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
- Read sensors: I2C, SPI, analog inputs and PWM are missing. Of the chip itself the temperature can be read.
- Speak Modbus over RS-485.
- Make objects: `.new` of a class, `Array`, `Hash`, and strings with `#{}` need memory to be made in. They are refused.
- Roots, sines and the rest of `std/math`. The four operations, comparing and rounding work.
- Pass a struct to C by value. Pass a pointer to it.
- Show source lines in a debugger.

A variable that an interrupt changes too must be read and written through `Register`. Nothing checks this for you: `test/programs/interrupt.iyi` shows how.

## License

Apache-2.0
