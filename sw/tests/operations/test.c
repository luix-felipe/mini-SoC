/*
 * Teste bare-metal de operações, executado pelo PicoRV32.
 *
 * Não existe sistema operacional, printf() ou biblioteca C em execução.
 * O valor retornado por main() será colocado no registrador a0.
 * Depois, start.S escreverá esse valor no endereço tohost.
 */

int main(void)
{
    /*
     * volatile força a CPU a acessar os valores na memória, evitando que
     * o compilador resolva todo o teste antecipadamente como constantes.
     */
    volatile unsigned int a = 7u;
    volatile unsigned int b = 5u;

    unsigned int soma       = a + b;
    unsigned int subtracao  = a - b;
    unsigned int e_binario  = a & b;
    unsigned int ou_binario = a | b;
    unsigned int xor_binario = a ^ b;
    unsigned int desloca_esquerda = b << 1;
    unsigned int desloca_direita  = a >> 1;

    /*
     * Cada falha possui um código diferente.
     *
     * Isso permite descobrir qual operação falhou apenas observando
     * o valor escrito no registrador tohost.
     */
    if (soma != 12u)
        return 2;

    if (subtracao != 2u)
        return 3;

    if (e_binario != 5u)
        return 4;

    if (ou_binario != 7u)
        return 5;

    if (xor_binario != 2u)
        return 6;

    if (desloca_esquerda != 10u)
        return 7;

    if (desloca_direita != 3u)
        return 8;

    /* Código de sucesso esperado pelo testbench. */
    return 1;
}
