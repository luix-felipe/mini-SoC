/* Aplicação CHIPUS de média móvel, com o mapa MMIO de docs/architecture.md. */
#define ADC_SOC  (*(volatile unsigned int *)0x20000000u)
#define ADC_EOC  (*(volatile unsigned int *)0x20000004u)
#define ADC_DOUT (*(volatile unsigned int *)0x20000008u)
#define TOHOST   (*(volatile unsigned int *)0x10000000u)

#define WINDOW_SIZE 4u
#define SAMPLE_COUNT 8u

static unsigned int window[WINDOW_SIZE];
static unsigned int position;
static unsigned int sum;

/* Resultados observáveis pelo testbench. */
volatile unsigned int raw_samples[SAMPLE_COUNT];
volatile unsigned int filtered_samples[SAMPLE_COUNT - WINDOW_SIZE + 1u];
volatile unsigned int sample_count;
volatile unsigned int filtered_count;

extern void wait_for_irq(void);

/* Função chamada a cada interrupção do ADC. */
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

    /* Calcula a média quando existem quatro amostras. */
    if (sample_count + 1u >= WINDOW_SIZE) {
        filtered_samples[filtered_count] = sum / WINDOW_SIZE;
        filtered_count++;
    }

    sample_count++;

    /* Solicita a próxima conversão após o processamento. */
    if (sample_count < SAMPLE_COUNT)
        ADC_SOC = 1u;
    else
        TOHOST = 1u;
}

int main(void)
{
    /* Solicita a primeira conversão. */
    ADC_SOC = 1u;

    while (1) {
        wait_for_irq();
    }
}
