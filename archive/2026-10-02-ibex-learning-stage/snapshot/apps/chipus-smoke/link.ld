/* Script de ligacao: determina onde cada secao do programa vive na SRAM. */
OUTPUT_ARCH("riscv")
/* O ELF comeca no simbolo _start definido em smoke.S. */
ENTRY(_start)

/* Regiao fisica visivel pelo processador: 64 KiB a partir de 0x10000000. */
MEMORY
{
  SRAM (rwx) : ORIGIN = 0x10000000, LENGTH = 64K
}

SECTIONS
{
  /* Reserva 0x80 bytes no inicio e posiciona codigo/constantes depois. */
  .text ORIGIN(SRAM) + 0x80 : ALIGN(4) {
    KEEP(*(.text.start))
    *(.text .text.*)
    *(.rodata .rodata.*)
  } > SRAM

  /* Dados inicializados e gravaveis. */
  .data : ALIGN(4) {
    *(.sdata .sdata.*)
    *(.data .data.*)
  } > SRAM

  /* Dados inicialmente zero; NOLOAD evita ocupa-los na imagem do firmware. */
  .bss (NOLOAD) : ALIGN(4) {
    __bss_start = .;
    *(.sbss .sbss.*)
    *(.bss .bss.*)
    *(COMMON)
    __bss_end = .;
  } > SRAM

  /* Metadados do compilador nao precisam ser carregados na SRAM. */
  /DISCARD/ : { *(.comment) *(.riscv.attributes) }
}

/* A pilha cresce para baixo a partir do ultimo byte da SRAM. */
PROVIDE(__stack_top = ORIGIN(SRAM) + LENGTH(SRAM));
