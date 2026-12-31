# 06. Hardware abstraction layer

Everything here is **PROPOSED**, except where it says VERIFIED.

## Three layers

```mermaid
flowchart LR
  A[Application, drivers] --> T[Traits<br/>OutputPin, InputPin, SerialWriter, I2cBus, SpiBus, Delay]
  T --> H[Chip HAL<br/>Pin, Uart, I2c]
  H --> R[Registers<br/>generated from SVD]
  R --> M[(Memory-mapped hardware)]
```

| Layer | Contents | Where it lives |
|---|---|---|
| Registers | Addresses and fields of one chip, generated | Chip package |
| HAL | Types that set up and use a peripheral | Chip package |
| Traits | What a driver may expect of any chip | One small shared package |

The split between traits and chips follows Rust's `embedded-hal`, whose point is that a driver written once serves many platforms ([repository](https://github.com/rust-embedded/embedded-hal)).

## Registers

| Need | Finding |
|---|---|
| Volatile semantics | VERIFIED: every access is kept, in order, as one instruction (E1, E5, E11) |
| No hidden cost | VERIFIED: a register write is two or three instructions, the same as C; no call, no allocation (E1) |
| Width | 32 bits VERIFIED. 8 and 16 bits: 8 bits VERIFIED in the RISC-V experiment (E8), 16 UNKNOWN |
| Layout as a struct | `lib` structs have C layout and `offsetof` (VERIFIED). But reading a field of one is an ordinary, not a volatile access. **Do not map peripherals with `lib` structs** |
| Bitfields | None in the language. Use generated methods |
| Barriers | `asm("dsb" ::: "memory" : "volatile")` VERIFIED on ARM; `fence` exists as a primitive in the compiler: `src/compiler/lower/primitives.iyi:728` |
| Atomic set and clear | Prefer the chip's own set/clear registers (RP2350, STM32 `BSRR`). Otherwise mask interrupts |
| Alignment | Natural alignment follows from the address |

A volatile access is not a barrier for ordinary memory. A DMA buffer needs a barrier after it is written and before the transfer starts.

### Generated registers

Vendors describe their chips in SVD files. A generator writes iyi from them:

```crystal
# PROPOSED: generated
struct Sio
  BASE = 0xd0000000_u64

  def self.gpio_out_set : Register
    Register.new(BASE + 0x14_u64)
  end
end
```

Fields become methods that answer or take small integers or enums. The generated code must fold to constants at `--release`; the test for it is a comparison of instructions with C's.

### Interrupt-safe access

A read-modify-write of a register or a variable that an interrupt also touches is a race. iyi's `Share` rules check data races between *tasks* (`SPEC.md:3006`); they know nothing of interrupts. NOT IMPLEMENTED, and not to be claimed.

Proposal for the first versions: `Interrupts.masked { ... }`, and state shared with a handler lives in a type whose only access is through such a block. Later: teach the check that an exported handler is another unit.

## Traits

```crystal
# PROPOSED
pub trait OutputPin
  abstract def set(on : Bool) : Nil
end

pub trait I2cBus
  abstract def write(address : UInt8, bytes : Bytes) : Nil | I2cError
  abstract def read(address : UInt8, into : Bytes) : Nil | I2cError
end
```

Errors are members of the answer's union, as everywhere in iyi. This is a real advantage over C's status codes: the compiler makes the caller look.

## What an application should look like

The aim, from the project's own goal that a newcomer can use it:

```crystal
# PROPOSED: none of these names exist
import board::{LED, BUTTON}
import mcu/pin::{Pin}
import mcu/time::{wait}

led    = Pin.output(LED)
button = Pin.input(BUTTON)

loop do
  led.set(button.pressed?)
  wait 10
end
```

No register, no address and no `@[Unsafe]` in it. The unsafe modules are inside the packages.

## Peripherals: where each belongs

| | Trait in the shared package | Implementation | When |
|---|---|---|---|
| GPIO | `OutputPin`, `InputPin` | Chip | First |
| Timer, delay | `Delay`, `Clock` | Chip; SysTick shared by Cortex-M | First |
| UART | `Reader`, `Writer` over bytes | Chip | First |
| Interrupts | None; differs too much | Architecture package (NVIC, PLIC) | First |
| Watchdog | `Watchdog#feed` | Chip | With the first UART |
| I2C, SPI | `I2cBus`, `SpiBus` | Chip | Second |
| ADC, PWM | `AnalogInput`, `PwmOutput` | Chip | Second |
| DMA | None at first; inside the HAL | Chip | Third |
| Flash, RTC | Small traits | Chip | Third |
| CAN | Own package | Chip | On demand; matters for industry |
| DAC | `AnalogOutput` | Chip | On demand |
| USB device | Serial port only, at first | Chip, or a C stack such as TinyUSB | Early on boards without a serial converter, since error messages travel over it |
| Ethernet, Wi-Fi | None | Vendor's C libraries | Through [07](07_C_INTEROPERABILITY.md) |

**Not in iyi's standard library.** None of this belongs in `src/std`. The traits package may ask to become official when two chip families from two manufacturers use it.

## Avoiding premature abstraction

Write the HAL of the first chip without traits. Write the second. Then take as a trait what turned out the same in both. A trait drawn from one chip describes that chip.

## Acceptance criteria

- `led.set(true)` with a constant pin compiles to the same number of instructions as the C SDK's inline call, at the release setting.
- One I2C sensor driver runs unchanged on two chips of different manufacturers.
- An application that uses only the HAL compiles without `@[Unsafe]`.
- Using a pin that the chip does not have is refused, at compile time where the pin is a constant.
