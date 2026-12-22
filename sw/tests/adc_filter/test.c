/* Aplicação CHIPUS de média móvel, com o mapa MMIO de docs/architecture.md. */
/* Cada acesso volatile lê ou escreve um endereço de hardware de 32 bits.
 * SOC pede a conversão, EOC indica conclusão e DOUT contém o código bruto. */
#define ADC_SOC  (*(volatile unsigned int *)0x20000000u)
#define ADC_EOC  (*(volatile unsigned int *)0x20000004u)
#define ADC_DOUT (*(volatile unsigned int *)0x20000008u)
#define TOHOST   (*(volatile unsigned int *)0x10000000u)

#define WINDOW_SIZE 4u
#define SAMPLE_COUNT 8u

/* O startup zera a janela em .bss. position aponta para a próxima posição
 * a substituir. A soma máxima é 4 × 1023 = 4092, em códigos do ADC. */
static unsigned int window[WINDOW_SIZE];
static unsigned int position;
static unsigned int sum;

/* A bancada encontra estes símbolos na RAM pelo ELF. Com oito entradas,
 * as janelas completas terminam nas amostras 4, 5, 6, 7 e 8. */
volatile unsigned int raw_samples[SAMPLE_COUNT];
volatile unsigned int filtered_samples[SAMPLE_COUNT - WINDOW_SIZE + 1u];
volatile unsigned int sample_count;
volatile unsigned int filtered_count;

extern void wait_for_irq(void);

/* start.S chama esta rotina com a máscara lida de q1. O bit 4 vale 0x10.
 * Em caso de falha, tohost=2 indica sequência inválida e 3, dado fora da faixa. */
void adc_irq_handler(unsigned int irq_mask)
{
    if (irq_mask != 0x10u || ADC_EOC != 1u ||
        sample_count >= SAMPLE_COUNT) {
        TOHOST = 2u;
        return;
    }

    unsigned int sample = ADC_DOUT;

    if (sample > 1023u) {
        TOHOST = 3u;
        return;
    }

    raw_samples[sample_count] = sample;

    /* Substitui a amostra mais antiga pela nova. */
    sum = sum - window[position];
    window[position] = sample;
    sum = sum + sample;

    /* Avança pela janela circular de quatro posições. */
    position = (position + 1u) % WINDOW_SIZE;

    /* sample_count ainda exclui a amostra atual. A divisão inteira descarta
     * a fração e mantém a média em códigos do ADC, antes da calibração em °C. */
    if (sample_count + 1u >= WINDOW_SIZE) {
        filtered_samples[filtered_count] = sum / WINDOW_SIZE;
        filtered_count++;
    }

    /* A bancada mede da IRQ até esta escrita, antes do retorno da rotina. */
    sample_count++;

    /* Aquisição sob demanda. A próxima IRQ pode chegar enquanto o Assembly
     * restaura o contexto. O PicoRV32 retém o pedido pendente no bit 4. */
    if (sample_count < SAMPLE_COUNT)
        ADC_SOC = 1u;
    else
        TOHOST = 1u;
}

int main(void)
{
    /* main faz o primeiro pedido. Os demais partem de adc_irq_handler. */
    ADC_SOC = 1u;

    while (1) {
        wait_for_irq();
    }
}
