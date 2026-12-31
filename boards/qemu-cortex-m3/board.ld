MEMORY
{
  flash (rx)  : ORIGIN = 0x00000000, LENGTH = 256K
  ram   (rwx) : ORIGIN = 0x20000000, LENGTH = 64K
}
ENTRY(reset)
/* A program that has its own `fun tick` gets it called. */
PROVIDE(tick = unhandled);

SECTIONS
{
  .vectors :
  {
    LONG(ORIGIN(ram) + LENGTH(ram))  /* the stack, from the top of memory down */
    LONG(reset | 1)
    LONG(unhandled | 1) LONG(unhandled | 1) LONG(unhandled | 1) LONG(unhandled | 1) LONG(unhandled | 1)
    LONG(0) LONG(0) LONG(0) LONG(0)
    LONG(unhandled | 1) LONG(unhandled | 1)
    LONG(0)
    LONG(unhandled | 1)
    LONG(tick | 1)
    /* The interrupts of this chip's own peripherals. */
    FILL(0) . = . + 4 * 44;
  } > flash
  .text   : { *(.text*) } > flash
  .rodata : { *(.rodata*) . = ALIGN(4); } > flash
  .data   : { . = ALIGN(4); data_start = .; *(.data*) . = ALIGN(4); data_end = .; } > ram AT > flash
  data_from = LOADADDR(.data);
  .bss (NOLOAD) : { . = ALIGN(4); bss_start = .; *(.bss* COMMON) . = ALIGN(4); bss_end = .; } > ram
  /DISCARD/ : { *(.ARM.exidx*) *(.ARM.extab*) *(.comment) }
}
