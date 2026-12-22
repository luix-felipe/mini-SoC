# CHIPUS Mini-SoC — sensor de temperatura

Projeto de integração digital RISC-V para SKY130A, desenvolvido com o PicoRV32,
memória unificada de 4 KiB e interface de um SAR ADC de 10 bits. A aplicação em
firmware recebe conversões por interrupção e calcula uma média móvel de quatro
amostras. O marco de dezembro de 2026 abrange a simulação RTL integrada e a
síntese lógica das células digitais, com SRAM e ADC representados por blackboxes.

## Arquitetura

```text
                         SRAM 4 KiB
                            ↕
PicoRV32 ←── valid/ready ── decode ── ADC regbank ── controlador ── SAR ADC
    ↑                                  │                            ↑
    └────────────── IRQ 4 ─────────────┘                     sensor diferencial
    │
    └── firmware em C: média móvel e resultado em memória
```

| Região | Finalidade |
| --- | --- |
| `0x00000000–0x00000FFF` | RAM de código, dados e pilha |
| `0x10000000` | `tohost`, sinalização do resultado do teste |
| `0x20000000` | `SOC`, pedido de conversão |
| `0x20000004` | `EOC`, estado de conclusão |
| `0x20000008` | `DOUT`, amostra de 10 bits |

O topo é [`rtl/picorv32_system.sv`](rtl/picorv32_system.sv). A arquitetura e a
interface dos registradores estão detalhadas em [architecture.md](docs/architecture.md)
e [adc-regbank.md](docs/adc-regbank.md).

## Resultados demonstrados

| Verificação | Resultado |
| --- | --- |
| ADC de referência (Ngspice) | −0,9 / 0 / +0,9 V diferenciais → 255 / 511 / 768 |
| Modelo comportamental | 13 conversões concluídas, latência de 11 ciclos, `valid` de um ciclo |
| Regbank gerado por SystemRDL | Reset, comandos, retenção e acessos inválidos aprovados |
| Interrupção integrada | Amostra 500, uma IRQ atendida, retorno confirmado |
| Média móvel | 8 amostras, cinco médias corretas: 504, 505, 503, 506, 502 |
| Desempenho observado | 517 ciclos de latência máxima de processamento, clock comum de 1 MHz |
| Síntese SKY130 HD | 7.069 células digitais, área de 92.477,4432 µm², duas blackboxes |
| Verificação da netlist | 0 problemas estruturais e 0 células digitais não mapeadas |

A frequência de amostragem periódica, as vistas físicas das macros, a estratégia
de boot, timing e implementação física são trabalhos futuros. A área medida
corresponde à lógica digital externa às duas blackboxes. Consulte as evidências
e o histórico de testes no [índice da documentação](docs/README.md).

## Organização do repositório

```text
mini-SoC/
├── Makefile       entrada única dos comandos
├── rtl/           topo digital, memória, periférico ADC e wrapper analógico
├── sw/            startup, linker script e firmwares de teste
├── sim/           modelos, testbenches, filelists e receitas de simulação
├── flow/
│   ├── synth/     blackboxes, fontes, script Yosys e SDC
│   └── pnr/       espaço para a implementação física
├── docker/        preparação do ambiente UNIC-CASS/SKY130
├── docs/          arquitetura, guias, evidências e apresentações
├── experiments/   laboratórios anteriores e referências históricas
├── patches/       adaptações locais registradas dos IPs externos
└── build/         produtos regeneráveis, ignorados pelo Git
```

O PicoRV32 e os conversores NoX são referenciados em `../ip-candidates` nas revisões
fixadas em [references.md](docs/references.md). O ADC de referência e seu patch
estão documentados em [adc-tests.md](docs/adc-tests.md).

## Reproduzir os resultados

Para instalar o ambiente e obter os IPs, siga [docker/README.md](docker/README.md).
No WSL, prepare o gerador PeakRDL e os arquivos SystemVerilog:

```bash
make setup-peakrdl
make gen-adc-regbank
```

O ambiente Python permanece no `build/` da máquina que o criou. A geração deve
ser feita nesse ambiente antes de usar os arquivos compartilhados no Docker.

Com as ferramentas de simulação disponíveis, na raiz do projeto:

```bash
make test-all
```

Para executar uma atividade de cada vez:

| Comando | Finalidade |
| --- | --- |
| `make test` | Testes do baseline CPU + memória |
| `make test-wrapper` | Memória e wrapper nativo |
| `make test-adc-model` | Modelo SAR e testes negativos |
| `make test-adc-regbank` | Banco de registradores isolado |
| `make sim-adc-irq` | Firmware de interrupção integrado |
| `make sim-adc-filter` | Aplicação C de média móvel |
| `make sim-adc-filter SIM_ARGS=+vcd` | Aplicação com waveform opcional |
| `make synth-generic` | Síntese lógica genérica |
| `make synth` | Mapeamento SKY130 HD, dentro do Docker |

Use `make -n` seguido do alvo para inspecionar as receitas. Os resultados ficam
em `build/logs/`, `build/adc-irq/`, `build/adc-filter/` e `build/synth/`.
Os alvos e os comandos detalhados constam em [docs/commands.md](docs/commands.md).
O fluxo e as limitações da síntese estão em [flow/README.md](flow/README.md).
