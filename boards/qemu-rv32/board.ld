MEMORY { ram (rwx) : ORIGIN = 0x80000000, LENGTH = 1M }
ENTRY(_start)

SECTIONS
{
  /* The machine starts at the first address. */
  .start  : { KEEP(*(.text._start)) } > ram
  .text   : { *(.text*) } > ram
  .rodata : { *(.rodata* .srodata*) . = ALIGN(4); } > ram
  .data   : { . = ALIGN(4); data_start = .; *(.data* .sdata*) . = ALIGN(4); data_end = .; } > ram
  data_from = LOADADDR(.data);
  .bss (NOLOAD) : { . = ALIGN(4); bss_start = .; *(.bss* .sbss* COMMON) . = ALIGN(4); bss_end = .; } > ram
  /DISCARD/ : { *(.comment) *(.eh_frame*) }
}
stack_top = ORIGIN(ram) + LENGTH(ram);
