# CHIPUS Mini-SoC — base PicoRV32

Para preparar o computador de um colega, veja o [guia de instalação do ambiente
do zero](docker/README.md): Ubuntu/WSL2, Docker, UNIC-CASS/SKY130 e toolchain RISC-V.
O guia separa instalação, diagnóstico e execução dos testes do projeto.

PicoRV32 é a CPU adotada; a prioridade seguinte é integrar o ADC por firmware.
Este repositório organiza compilação, simulação e preparação da síntese lógica,
seguindo os documentos recebidos em 2026-10-15.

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
│   ├── peripherals/adc_ctrl/ reservado ao controlador ADC
│   └── analog/              reservado à interface do macro AMS
├── sim/
│   ├── Makefile             compilação Icarus e seleção dos testes
│   ├── run.sh               execução vvp, log e propagação de falhas
│   ├── filelists/           entradas .f de cada testbench
│   ├── tb/                  testes de memória e CPU + firmware
│   └── models/              reservado aos modelos ADC/SRAM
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
| `make sim-memory` | testar palavra completa, strobes e última palavra da RAM |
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
Os testes negativos e o contrato ADC estão no plano de avanço.

## Ler e avançar

1. [Arquitetura e plano](docs/architecture.md): decisões, macros, testes pendentes
   e análise do exemplo Caravel.
2. [Aula de firmware](docs/firmware-flow.md): como comandos e instâncias se ligam.
3. [Preparação da síntese](flow/README.md): quais entradas mudam entre simulação e síntese.
4. [Experimento físico histórico](experiments/picorv32-learning/README.md): outro
   top/configuração, preservado para consulta e apresentação.

Barramento, interface ADC e boot do produto continuam em discussão. Não executar
`make setup` de terceiros como parte deste baseline. Clocks, reset, ISA e mapa
devem mudar em alterações funcionais próprias, acompanhadas de testes.
