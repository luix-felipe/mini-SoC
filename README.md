# CHIPUS Mini-SoC — base PicoRV32

Para preparar o computador de um colega, veja o [guia de instalação do ambiente
do zero](docker/README.md): Ubuntu/WSL2, Docker, UNIC-CASS/SKY130 e toolchain RISC-V.
O guia separa instalação, diagnóstico e execução dos testes do projeto.

PicoRV32 é a CPU adotada; a prioridade seguinte é integrar o ADC por firmware.
Este repositório organiza compilação, simulação e preparação da síntese lógica,
seguindo os documentos recebidos em 2026-10-15.

## Banco de registradores do ADC — 2026-12-12

O mapa SystemRDL de SOC, EOC e DOUT foi compilado. `make gen-adc-regbank`
gera o SystemVerilog e `make test-adc-regbank` verifica o bloco isolado no
Verilator. Veja [mapa, comandos e evidência](docs/adc-regbank.md).
O próximo passo é conectar banco, ADC e PicoRV32 no topo digital.

## Modelo ADC — primeira entrega de 2026-12-08

Modelo de codigos variaveis de dez bits, wrapper em `rtl/analog/` e testbench
com o capturador passaram no WSL e no Docker. `make test-adc-model` verifica
treze conversoes, reset e quatro falhas intencionais. Para gerar waveform,
use `make sim-adc-model VVP_ARGS=+vcd`. Contrato, comandos, fontes e evidencias
estao em [testes do ADC, secao 8](docs/adc-tests.md#8-primeira-entrega-do-modelo-funcional--2026-12-08).
O topo CPU e a macro fisica ainda aguardam integracao.

## Estado registrado em 2026-11-30

Naquele checkpoint, a integração foi pausada para apresentar o trabalho ao novo orientador e alinhar
os próximos passos. Os resultados atuais são de blocos e caminhos dirigidos;
o ADC ainda não está conectado ao processador.

| Parte | Resultado demonstrado | Limite atual |
| --- | --- | --- |
| PicoRV32 + firmware | baseline histórico com `tohost=1`, 386 ciclos e 80 palavras HEX | não é cobertura completa da ISA; não reexecutado nesta atualização |
| Memória comportamental | escrita/leitura, 1024 posições, HEX, checker negativo, reset e handshake | não qualifica macro SRAM; o TB atual contém somente o último cenário |
| SAR ADC de referência | simulação Ngspice: entradas diferenciais de −0,9 / 0 / +0,9 V produziram 255 / 511 / 768, com `valid` alto em 23,4 us | três pontos dirigidos; não caracterização completa nem integração CPU/ADC |
| Capturador digital ADC | reset, captura, retenção, limpeza e prioridade passaram no host/WSL e Docker, `exit=0` | bloco isolado; pressupõe entradas no mesmo domínio de clock |
| Acesso do firmware ao ADC | tabela e SystemRDL em rascunho | endereços, clock e políticas ainda não aprovados ou implementados |

Comece pelo [registro dos testes do ADC](docs/adc-tests.md) e pelo
[catálogo de referências e revisões](docs/references.md). O código local atual
inclui `rtl/peripherals/adc_ctrl/adc_result_capture.sv` e
`sim/tb/tb_adc_result_capture.sv`. O capturador é executado pelos comandos diretos
documentados; não foi acrescentado ao alvo `make test`.

As alterações do SAR estão em um clone externo a este repositório. Para não
perdê-las no repasse, foi preservado o
[patch de adaptação ao UNIC-CASS](patches/sky130_cw_ip-uniccass.patch), com origem,
revisão e instruções de aplicação em `docs/adc-tests.md`. Clonar somente
`mini-SoC` não obtém automaticamente os IPs de `../ip-candidates`.

## Memória comportamental — etapa encerrada em 2026-11-16

Os exercícios dirigidos de cinco palavras, 1024 posições, preload HEX, checker
negativo, reset entre transações, reset durante leitura e handshake foram
executados por Luiz e tiveram resultados registrados. Veja o
[fechamento dos testes de memória](docs/memory-tests.md), com evidências e limites.

**O TB atual executa somente quatro leituras com monitor de handshake.**
`make sim-memory` não repete todos os exercícios anteriores: eles foram
substituídos durante o estudo. Ele também depende do HEX existente de 80 palavras.
O resultado não qualifica uma SRAM física, uma CPU ou o SoC completo.

A interface externa do SAR já foi identificada e exercitada separadamente.
Naquele checkpoint, a tabela e o RDL ainda eram rascunhos. O mapa local
implementado posteriormente e o estado da integração estão no
[guia do regbank](docs/adc-regbank.md).

## Entrega para alinhamento — wrapper nativo

O [guia do wrapper](docs/memory-wrapper.md) explica os sinais, as instâncias,
os comandos e as limitações da entrega validada em 2026-10-21. Dentro do Docker,
na raiz de mini-SoC, primeiro inspecione `make -nB test-wrapper`; depois execute:

```bash
make -B test-wrapper
```

Esse alvo recompila o firmware e verifica memória original, wrapper isolado e
CPU executando o mesmo HEX diretamente e via wrapper. Os dois caminhos passaram
com `tohost=1` em 386 ciclos; o wrapper completou 57 transações e 21 comparações.
O backend ainda é `simple_memory` de 4 KiB, **não uma macro física SRAM**.
Pinos, latência e máscaras da macro de Lucas continuam pendentes. Esta entrega
usa o protocolo nativo existente; não congela o barramento final do SoC.
Os experimentos ADC/pyUVM da branch não foram incluídos nessa promoção.

## Estrutura e responsabilidades

```text
mini-SoC/
├── Makefile                 entrada única; inclui receitas de sw/ e sim/
├── sw/
│   ├── Makefile             C/assembly → ELF → BIN → HEX → ROM de referência
│   ├── common/              start.S e link.ld
│   ├── tests/operations/    teste C atual
│   ├── drivers/             reservado aos drivers dos periféricos
│   └── scripts/             indicação dos conversores upstream utilizados
├── rtl/
│   ├── files.f              fontes digitais locais em ordem explícita
│   ├── picorv32_system.sv   top atual: CPU, decode, RAM e tohost
│   ├── memory/              memória baseline e wrapper nativo comportamental
│   ├── core/                integração; core oficial permanece em ip-candidates
│   ├── bus/                 reservado à interconexão definida pelo projeto
│   ├── peripherals/adc_ctrl/ capturador testado e RDL proposto; sem controle CPU/ADC
│   └── analog/              wrapper SAR; modelo selecionado na bancada ADC
├── sim/
│   ├── Makefile             compilação Icarus e seleção dos testes
│   ├── run.sh               execução vvp, log e propagação de falhas
│   ├── filelists/           entradas .f de cada testbench
│   ├── tb/                  testes de memória, CPU + firmware e capturador ADC
│   └── models/              modelo funcional SAR e referencias dos modelos
├── flow/
│   ├── synth/               preparação da síntese lógica com macros
│   └── pnr/                 preparação da implementação física
├── docker/Dockerfile        imagem UNIC-CASS com toolchain RISC-V
├── docs/                    plano, aula de firmware e orientações recebidas
├── experiments/             experimentos anteriores e suas evidências
└── build/                   produtos regeneráveis, ignorados pelo Git
```

Os diretórios reservados não representam blocos implementados. O firmware continua
em uma RAM unificada de 4 KiB, endereço inicial zero, tohost em `0x10000000`.
A memória atual é comportamental e sintetizável; não é a macro física SRAM.
A ROM gerada é referência e ainda não é instanciada na simulação.

Os IPs ficam ao lado do repositório, em `../ip-candidates`. Não são copiados:
PicoRV32 oficial em `riscv/picorv32`; conversores já utilizados em
`socs/nox/sw/bootloader/scripts`. Para outra disposição de diretórios, passar
`IP_CANDIDATES_DIR=/caminho/ip-candidates` ao Make.

## Executar o baseline

Dentro da imagem `chipus/unic-cass-tools:1.1.0-riscv`, na raiz de mini-SoC:

```bash
make test
```

Esse comando verifica as ferramentas, testa a memória, prepara firmware e executa
CPU + RAM. `make -nB test` apenas revela as receitas; `make -B test` força uma
reconstrução para auditoria. As mesmas etapas podem ser chamadas separadamente:

| Comando | Finalidade |
| --- | --- |
| `make firmware` | preparar o software |
| `make sim-memory` | cenário atual: quatro leituras do HEX e monitor de handshake; ver fechamento acima |
| `make sim-system` | executar o firmware na CPU e verificar tohost/trap/timeout |
| `make sim-system VVP_ARGS=+vcd` | também gerar waveform |
| `make clean` | apagar somente build/, que pode ser reconstruído |

`make -C sw firmware` e `make -C sim test` encaminham para a mesma raiz; não há
outro fluxo. Logs de runtime: `build/logs/memory.log` e `build/logs/system.log`.
A compilação aparece no terminal. Waveform opcional:
`build/tb_picorv32_system.vcd`.

Validação da reorganização em 2026-10-19: `make -B test` passou na branch de
desenvolvimento e na `main`, dentro da imagem Docker indicada acima. Resultado:
memória PASS e sistema `tohost=1`, 386 ciclos, 80 palavras, exit zero.
Isso é smoke funcional, não validação completa da ISA.
Os cenários de sistema e o contrato ADC continuam no plano de avanço. O checker
negativo e os resets da memória isolada já foram exercitados separadamente;
ver [memory-tests.md](docs/memory-tests.md). Não houve nova execução do baseline
CPU/wrapper nesta consolidação.

## Ler e avançar

1. [Testes do ADC](docs/adc-tests.md): simulação elétrica, captura digital e repasse das adaptações.
2. [Referências](docs/references.md): links, finalidade e revisões dos clones.
3. [Fechamento da memória](docs/memory-tests.md): resultados e cenário atual.
4. [Arquitetura e plano](docs/architecture.md): decisões, macros, testes pendentes
   e análise do exemplo Caravel.
5. [Aula de firmware](docs/firmware-flow.md): como comandos e instâncias se ligam.
6. [Preparação da síntese](flow/README.md): quais entradas mudam entre simulação e síntese.
7. [Experimento físico histórico](experiments/picorv32-learning/README.md): outro
   top/configuração, preservado para consulta e apresentação.

Barramento, interface ADC e boot do produto continuam em discussão. Não executar
`make setup` de terceiros como parte deste baseline. Clocks, reset, ISA e mapa
devem mudar em alterações funcionais próprias, acompanhadas de testes.
