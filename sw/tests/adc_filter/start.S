// Startup CHIPUS. Referência: PicoRV32 firmware/start.S e custom_ops.S.
// O compilador encontra estas macros no diretório firmware do PicoRV32.
// Elas codificam as instruções de IRQ específicas do núcleo.
#include "custom_ops.S"

.section .text.start
.option norvc

.globl _start
.globl irq_vec
.globl wait_for_irq

_start:
    # No reset, salta sobre a rotina de interrupção para inicializar a RAM.
    j boot

    # A seção começa em zero. O vetor deve coincidir com PROGADDR_IRQ no RTL.
.org 0x10

irq_vec:
    # A interrupção pode chegar no meio de outra função. Salvamos os 16
    # registradores que uma chamada C pode alterar (16 palavras de 4 bytes).
    addi sp, sp, -64

    # ra guarda o retorno da chamada e t0 a t6 são temporários.
    sw ra,  0(sp)
    sw t0,  4(sp)
    sw t1,  8(sp)
    sw t2, 12(sp)
    sw t3, 16(sp)
    sw t4, 20(sp)
    sw t5, 24(sp)
    sw t6, 28(sp)

    # a0 a a7 transportam argumentos e resultados.
    sw a0, 32(sp)
    sw a1, 36(sp)
    sw a2, 40(sp)
    sw a3, 44(sp)
    sw a4, 48(sp)
    sw a5, 52(sp)
    sw a6, 56(sp)
    sw a7, 60(sp)

    # O núcleo guarda em q1 a máscara das IRQs em atendimento.
    # O primeiro argumento de adc_irq_handler chega em a0.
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

    # retirq retoma o programa pelo endereço salvo em q0 pelo PicoRV32.
    addi sp, sp, 64
    picorv32_retirq_insn()

boot:
    # Inicializa a pilha.
    la sp, __stack_top

    # link.ld marca .bss como NOLOAD. O HEX não traz os zeros iniciais
    # da janela, da soma e dos contadores. O laço grava uma palavra por vez.
    la t0, __bss_start
    la t1, __bss_end

clear_bss:
    bgeu t0, t1, enable_irq
    sw zero, 0(t0)
    addi t0, t0, 4
    j clear_bss

enable_irq:
    # Na máscara do PicoRV32, zero libera a fonte. Só o bit 4 está zerado.
    li t0, 0xFFFFFFEF
    picorv32_maskirq_insn(zero, t0)

    # Inicia a aplicação C.
    call main

    j .

wait_for_irq:
    # waitirq espera uma IRQ pendente sem fazer leituras repetidas de EOC.
    picorv32_waitirq_insn(zero)
    ret
