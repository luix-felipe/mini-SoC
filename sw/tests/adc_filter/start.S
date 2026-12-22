// Startup CHIPUS. Referência: PicoRV32 firmware/start.S e custom_ops.S.
#include "custom_ops.S"

.section .text.start
.option norvc

.globl _start
.globl irq_vec
.globl wait_for_irq

_start:
    j boot

.org 0x10

irq_vec:
    # Reserva 64 bytes na pilha.
    addi sp, sp, -64

    # Preserva os registradores utilizados pela rotina C.
    sw ra,  0(sp)
    sw t0,  4(sp)
    sw t1,  8(sp)
    sw t2, 12(sp)
    sw t3, 16(sp)
    sw t4, 20(sp)
    sw t5, 24(sp)
    sw t6, 28(sp)

    sw a0, 32(sp)
    sw a1, 36(sp)
    sw a2, 40(sp)
    sw a3, 44(sp)
    sw a4, 48(sp)
    sw a5, 52(sp)
    sw a6, 56(sp)
    sw a7, 60(sp)

    # Passa a identificação da IRQ como argumento da função C.
    picorv32_getq_insn(a0, q1)
    call adc_irq_handler

    # Recupera os registradores.
    lw ra,  0(sp)
    lw t0,  4(sp)
    lw t1,  8(sp)
    lw t2, 12(sp)
    lw t3, 16(sp)
    lw t4, 20(sp)
    lw t5, 24(sp)
    lw t6, 28(sp)

    lw a0, 32(sp)
    lw a1, 36(sp)
    lw a2, 40(sp)
    lw a3, 44(sp)
    lw a4, 48(sp)
    lw a5, 52(sp)
    lw a6, 56(sp)
    lw a7, 60(sp)

    # Libera o espaço da pilha e retorna da interrupção.
    addi sp, sp, 64
    picorv32_retirq_insn()

boot:
    # Inicializa a pilha.
    la sp, __stack_top

    # Inicializa as variáveis da seção BSS.
    la t0, __bss_start
    la t1, __bss_end

clear_bss:
    bgeu t0, t1, enable_irq
    sw zero, 0(t0)
    addi t0, t0, 4
    j clear_bss

enable_irq:
    # Habilita a IRQ 4.
    li t0, 0xFFFFFFEF
    picorv32_maskirq_insn(zero, t0)

    # Inicia a aplicação C.
    call main

    j .

wait_for_irq:
    # Aguarda uma interrupção pendente.
    picorv32_waitirq_insn(zero)
    ret
