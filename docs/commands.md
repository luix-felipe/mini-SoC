# Comandos do CHIPUS — guia de reprodução

Atualizado em 2026-12-21 para o SoC integrado. A inspiração da estrutura vem do
[RV32-multicycle](https://github.com/cmosuea-arch/RV32-multicycle). A versão
experimental do guia de 2026-10-19 permanece no histórico Git.

## Preparação

A partir da raiz de `mini-SoC`, siga o [guia do ambiente](../docker/README.md).
O script `docker/prepare-workspace.sh` obtém as revisões fixadas do PicoRV32 e do
NoX em `../ip-candidates`.

No WSL, execute uma vez por ambiente de trabalho:

```bash
make setup-peakrdl
make gen-adc-regbank
```

O primeiro comando instala o compilador SystemRDL e o PeakRDL-regblock em
`build/peakrdl-venv/` com versões locais fixadas. O segundo elabora o RDL e gera
`build/adc-regbank/adc_regbank_pkg.sv`, `adc_regbank.sv` e `adc_regbank_hwif.rpt`.
Os arquivos gerados são compartilhados com o Docker. Se o `.rdl` mudar, execute
novamente a geração no ambiente em que o Python virtual foi criado.

## Simulação e firmware

| Alvo | Entradas e finalidade |
| --- | --- |
| `make firmware` | C/Assembly de operações, ELF, BIN, HEX e ROM de referência |
| `make sim-memory` | RAM com preload do HEX e quatro leituras |
| `make sim-wrapper` | Teste do wrapper e das máscaras de byte |
| `make sim-system` | CPU + RAM, firmware de operações |
| `make sim-system-wrapper` | Mesmo firmware pelo wrapper |
| `make test-wrapper` | Regressão da memória e dos dois caminhos CPU/RAM |
| `make test-adc-model` | Modelo SAR, capturador e quatro falhas intencionais |
| `make test-adc-regbank` | Registradores gerados e protocolo CPUIF |
| `make firmware-adc-irq` | Assembly de teste da IRQ 4 |
| `make firmware-adc-filter` | Startup com contexto da IRQ + aplicação C |
| `make sim-adc-irq` | Interrupção com execução real no PicoRV32 |
| `make sim-adc-filter` | Oito amostras e cinco médias móveis, verificadas pelo TB |
| `make test-adc` | Modelo, regbank e testes integrados |
| `make test-all` | Regressão funcional completa dos testes locais |

As receitas em `sw/Makefile` compilam os firmwares nas regiões de build de cada
aplicação e usam o linker comum de 4 KiB. O startup do filtro reserva `0x10` para
a IRQ e inicializa `.bss`. A receita do testbench lê os símbolos do ELF com `nm`
para localizar os vetores e contadores. Assim, o TB acompanha o mapa realmente
produzido pela toolchain.

```bash
make sim-adc-irq SIM_ARGS=+vcd
make sim-adc-filter SIM_ARGS=+vcd
```

Esses comandos criam os VCD em `build/adc-irq/` e `build/adc-filter/`.
Para os testes Icarus existentes, use `VVP_ARGS=+vcd` nos alvos que suportam a opção.
As mensagens de execução ficam em `build/logs/`.

`make -n test-all` exibe as receitas. `make -B test-all` força a reconstrução
no ambiente que possui o PeakRDL. `make clean` apaga `build/`, inclusive o
ambiente virtual, as waveforms e a netlist; preserve evidências necessárias
antes de executá-lo.

## Síntese lógica

```bash
make synth-generic
bash docker/run.sh make synth
```

O primeiro alvo executa a síntese genérica com as duas blackboxes e o segundo
usa o PDK dentro do Docker. Se o terminal já estiver dentro do contêiner,
execute `make synth` diretamente. O `make synth` inclui a síntese genérica,
mapeamento e releitura da netlist SKY130. As entradas estão em `flow/synth/`.

Consulte [flow/README.md](../flow/README.md) para os relatórios, o SDC e os limites
dessa entrega. A análise de timing e a implementação física ficam como trabalhos
futuros.
