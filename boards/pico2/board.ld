MEMORY
{
  flash (rx)  : ORIGIN = 0x10000000, LENGTH = 4M
  ram   (rwx) : ORIGIN = 0x20000000, LENGTH = 520K
}
ENTRY(reset)
/* A program that has its own `fun tick` gets it called. */
PROVIDE(tick = fault);

SECTIONS
{
  .vectors :
  {
    vectors = .;
    LONG(ORIGIN(ram) + LENGTH(ram))  /* the stack, from the top of memory down */
    LONG(reset | 1)
    LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1)
    LONG(0) LONG(0) LONG(0)
    LONG(fault | 1) LONG(fault | 1)
    LONG(0)
    LONG(fault | 1)
    LONG(tick | 1)
    /* The 52 interrupts of this chip's own peripherals. The 14th is USB's. */
    LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1)
    LONG(fault | 1) LONG(usb_interrupt | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1)
    LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1)
    LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1) LONG(fault | 1)

    /* What the chip looks for in the first 4 KB before it runs anything: "an
       ARM program for the RP2350, to run as secure code", alone in its list. */
    LONG(0xffffded3)
    LONG(0x10210142)
    LONG(0x000001ff)
    LONG(0)
    LONG(0xab123579)
  } > flash
  .text   : { *(.text*) } > flash
  .rodata : { *(.rodata*) . = ALIGN(4); } > flash
  .data   : { . = ALIGN(4); data_start = .; *(.data*) . = ALIGN(4); data_end = .; } > ram AT > flash
  data_from = LOADADDR(.data);
  .bss (NOLOAD) : { . = ALIGN(4); bss_start = .; *(.bss* COMMON) . = ALIGN(8); bss_end = .; } > ram
  /* The stack may come down to here. What is left below it lets a panic speak. */
  stack_limit = bss_end + 1K;
  /DISCARD/ : { *(.ARM.exidx*) *(.ARM.extab*) *(.comment) }
}
