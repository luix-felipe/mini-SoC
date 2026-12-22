    # Startup do teste de operações. O filtro possui seu próprio vetor
    # de interrupção em sw/tests/adc_filter/start.S.
.section .text.start
.balign 4

.globl _start
.type _start, @function

.option push
.option norvc

_start:
    # A pilha cresce para endereços menores.
    # 0x1000 é o primeiro endereço depois da memória de 4 KiB.
    la sp, __stack_top

    # Chama a função C:
    #
    # int main(void);
    #
    # O valor retornado por main ficará no registrador a0.
    call main

    # Endereço do registrador tohost.
    li t0, 0x10000000

    # Escreve o retorno de main no tohost.
    sw a0, 0(t0)

1:
    # Loop de segurança caso a simulação não termine imediatamente.
    j 1b

.size _start, . - _start

.option pop
