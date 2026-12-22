// Teste isolado da IRQ 4 no SoC. O programa principal usa t3 e t4,
// enquanto o vetor usa t0 a t2 e entrega a amostra e a contagem em s0 e s1.
#include "custom_ops.S"

.section .text.start
.option norvc

.globl _start
.globl irq_vec

_start:
    j boot

    # Endereço do vetor no RTL. O mesmo valor numérico aparece abaixo
    # como máscara da IRQ 4 porque 1 deslocado quatro posições vale 0x10.
.org 0x10

irq_vec:
    # Identifica a interrupção recebida.
    picorv32_getq_insn(t0, q1)
    li t1, 0x10
    bne t0, t1, fail

    # Confirma que EOC indica conversão concluída.
    li t0, 0x20000000
    lw t1, 4(t0)
    li t2, 1
    bne t1, t2, fail

    # Guarda a amostra recebida em s0.
    lw s0, 8(t0)

    # Conta as interrupções atendidas.
    addi s1, s1, 1

    # Retorna ao programa principal.
    picorv32_retirq_insn()

boot:
    li s1, 0

    # Habilita a IRQ 4.
    li t3, 0xFFFFFFEF
    picorv32_maskirq_insn(zero, t3)

    # Solicita uma conversão.
    li t3, 0x20000000
    li t4, 1
    sw t4, 0(t3)

    # O laço permite observar o desvio e o retorno ao trabalho em andamento.
    # Seus ciclos entram no tempo total do teste, além da conversão e da IRQ.
    li t3, 64

work:
    addi t3, t3, -1
    bnez t3, work

    # Confirma que ocorreu exatamente uma interrupção.
    li t3, 1
    bne s1, t3, fail

    # Envia a amostra recebida ao testbench.
    li t3, 0x10000000
    sw s0, 0(t3)

    j .

fail:
    li t3, 0x10000000
    li t4, -1
    sw t4, 0(t3)

    j .
