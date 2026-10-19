/*
 * Linker script do baseline PicoRV32, usado pelo fluxo em sw/.
 *
 * A memória disponível ocupa 4 KiB:
 *
 *   0x00000000 ─ código e dados
 *        ...
 *   0x00000F00 ─ início da área reservada para a pilha
 *   0x00001000 ─ topo da pilha e fim da memória
 */

OUTPUT_ARCH(riscv)
ENTRY(_start)

MEMORY
{
    RAM (rwx) : ORIGIN = 0x00000000, LENGTH = 4K
}

SECTIONS
{
    /*
     * O processador começa executando no endereço 0.
     * KEEP impede que o linker descarte a rotina _start.
     */
    .text :
    {
        KEEP(*(.text.start))
        *(.text)
        *(.text.*)
    } > RAM

    /* Constantes somente para leitura. */
    .rodata :
    {
        . = ALIGN(4);
        *(.rodata)
        *(.rodata.*)
    } > RAM

    /* Variáveis globais inicializadas. */
    .data :
    {
        . = ALIGN(4);
        *(.data)
        *(.data.*)
        *(.sdata)
        *(.sdata.*)
    } > RAM

    /* Variáveis globais inicialmente zeradas. */
    .bss (NOLOAD) :
    {
        . = ALIGN(4);
        __bss_start = .;

        *(.bss)
        *(.bss.*)
        *(.sbss)
        *(.sbss.*)
        *(COMMON)

        __bss_end = .;
    } > RAM

    . = ALIGN(16);
    __firmware_end = .;

    /* A pilha cresce de 0x1000 para endereços menores. */
    __stack_top    = ORIGIN(RAM) + LENGTH(RAM);
    __stack_bottom = __stack_top - 256;

    /*
     * Interrompe a linkedição se código e dados invadirem os
     * 256 bytes reservados para a pilha.
     */
    ASSERT(
        __firmware_end <= __stack_bottom,
        "ERRO: firmware e pilha nao cabem na memoria de 4 KiB"
    )
}
