OUTPUT_ARCH(riscv)
ENTRY(_start)
MEMORY { ram (rwx) : ORIGIN = 0x60020000, LENGTH = 64K }
SECTIONS {
  .text : { KEEP(*(.init)) *(.text .text.*) *(.rodata .rodata.* .srodata .srodata.*) . = ALIGN(4); } >ram
  .data : { *(.data* .sdata*) } >ram
  .bss (NOLOAD) : { *(.bss* .sbss* COMMON) } >ram
  ASSERT(SIZEOF(.text) < 0x1000, "program overlaps results")
  ASSERT(SIZEOF(.data) == 0 && SIZEOF(.bss) == 0, "requires CRT startup")
  __stack_top = ORIGIN(ram) + 0x2000;
  /DISCARD/ : { *(.comment*) *(.eh_frame*) }
}
