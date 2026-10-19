# Laboratório compacto PicoRV32 → Ibex

> Atualização recebida em 2026-10-15: PicoRV32 foi adotado como base do projeto,
> com ADC como principal periférico. Este arquivo preserva os experimentos de
> 2026-10-05/06 e a comparação com Ibex. O plano vigente está em
> [architecture.md](../../docs/architecture.md); o sistema atual com firmware
> externo está em [firmware-flow.md](../../docs/firmware-flow.md).

Este diretório concentra o estudo em cinco arquivos:

| Arquivo | Conteúdo |
| --- | --- |
| README.md | roteiro, evidências, comandos, interpretação e correspondência com o Ibex |
| picorv32_lab.v | ROM, Simple System e testbenches, selecionados por macros |
| SINTESE.md | síntese, STA, implementação física, GDSII e interpretação dos relatórios |
| config.yaml | configuração mínima da síntese oficial pelo LibreLane |
| constraints.sdc | restrições explícitas de clock, I/O e limites elétricos |

O core oficial não foi copiado nem alterado. Ele permanece em
ip-candidates/riscv/picorv32. Na execução histórica era veículo didático; a adoção
como base do projeto foi relatada posteriormente, em 2026-10-15.

### Como usar este guia

Há dois diretórios de trabalho diferentes ao longo do laboratório:

- **raiz do PicoRV32:** `ip-candidates/riscv/picorv32`, usada pelos comandos
  upstream de firmware e simulação;
- **raiz do mini-SoC:** `mini-SoC`, usada pelos comandos do laboratório e do
  LibreLane.

Dentro do contêiner UNIC-CASS, a raiz do mini-SoC é
`/home/designer/shared/chipus-soc/mini-SoC`. Os caminhos do host podem mudar entre
máquinas; por isso, antes de copiar um comando, confirme o diretório atual com
`pwd`. Leia as etapas D1–D10 deste arquivo para o caminho funcional e depois siga
S1–S17 em `SINTESE.md` para síntese e implementação física.

## 1. Origem e estado

| Campo | Valor |
| --- | --- |
| Repositório | https://github.com/YosysHQ/picorv32.git |
| Revisão | ef203c2b0a3fb793280f5114941416c425c5b461 |
| Licença upstream | ISC |
| Classificação | SMOKE-PASS didático no host e no UNIC-CASS |
| Ferramentas no UNIC-CASS | Icarus Verilog 13.0 e Yosys 0.44 |
| Toolchain instalada no contêiner | GCC/binutils RISC-V 10.2.0 |

Evidências acumuladas nas sessões de 2026-10-05/06:

| Etapa | Resultado |
| --- | --- |
| upstream test_ez | fetch/read/write observados; término normal e código 0 |
| compilação C | hello.o é ELF RV32IC; define hello e referencia print_str |
| RAM isolada | Yosys reconheceu uma célula genérica $mem_v2 |
| ROM com programa | Yosys reconheceu $dff=1 e $mem_v2=1 |
| teste da ROM | [PASS] PROGRAM_ROM: 8 palavras verificadas |
| Simple System | [PASS] PICORV32_SIMPLE_SYSTEM: contador=5 ciclos=120 |
| firmware completo | firmware.elf RV32 ligado; BIN e HEX gerados |
| teste upstream completo | interrupções exercitadas; ALL TESTS PASSED; código 0 |
| síntese LibreLane | SKY130 HD: 11.253 células, zero não mapeadas e zero erros estruturais |
| STA pré-PnR | setup passou nos três cantos; 1 hold e violações elétricas permanecem |
| validação do SDC | S8 passou: SDC explícito, clock ideal pré-CTS e sem avisos de fallback |
| floorplan | S9 passou: die 537,97 × 548,69 µm e utilização inicial de 50,21% |
| PDN | S10 passou: VPWR/VGND conectados, zero violação de grade |
| placement global | S11 passou; congestionamento ponderado 1,0602 requer acompanhamento |
| placement detalhado | S12 passou; 2.175 buffers de reparo e utilização de 59,33% |
| CTS | S13 passou: 286 buffers de árvore, 2.430 sinks e utilização de 61,37% |
| STA/reparo pós-CTS | S14 passou em TT; 2.248 buffers de hold e utilização de 69,51% |
| roteamento global | S15 passou: overflow zero e uso global de recursos de 51,56% |
| roteamento detalhado | S16 passou: DRC interno e antena zerados; 702.465 µm de fios e 128.964 vias |
| fluxo físico final | S17 gerou GDSII; setup/hold, XOR, DRC, LVS e antena passaram; slew/cap/fanout permanecem |

Limitações:

- `hello.o` isolado continua sendo apenas um objeto relocável; ele foi ligado e
  executado como parte do firmware upstream completo;
- $mem_v2 prova inferência genérica, não uma macro SRAM SKY130;
- inicialização comportamental não garante conteúdo de power-up em SRAM ASIC;
- a primeira síntese genérica do core foi executada, mas sem
  `COMPRESSED_ISA=1`; a repetição equivalente ao teste funcional está documentada
  separadamente em `SINTESE.md`;
- S5 terminou em `Yosys.Synthesis`, S8 validou o STA pré-PnR e S9 criou o
  floorplan, S10 gerou a PDN, S11 concluiu o placement global e S12 legalizou o
  placement detalhado, S13 construiu a árvore de clock, S14 limpou setup/hold no
  canto TT, S15 obteve roteamento global sem overflow e S16 terminou o roteamento
  detalhado com zero DRC interno e zero antena; S17 gerou o GDSII e aprovou
  setup/hold nos nove cantos, XOR, DRC Magic/KLayout e LVS, mas ainda encontrou
  violações elétricas de slew, capacitância e fanout;
- S6 usou o SDC genérico do LibreLane; S7 revelou um uso incorreto de clock propagado
  antes do CTS; S8 validou a correção e manteve somente a pequena violação de hold e
  as violações elétricas pré-PnR já esperadas;
- o STA intermediário de S12 voltou a propagar o clock bruto porque essa instância do
  fluxo não define `OPENLANE_SDC_IDEAL_CLOCKS`; seus números de hold não representam
  uma árvore de clock real e precisam ser substituídos pela análise pós-CTS;
- S13 construiu a árvore, mas não executou uma nova STA; os slacks e skews ainda
  exibidos naquele estágio eram herdados de S12, não medições da árvore pronta;
- S14 avaliou e reparou apenas TT; S16 comprovou a geometria no roteador interno,
  e S17 confirmou zero DRC com Magic e KLayout; os avisos `LEF58_ENCLOSURE` ficam
  registrados como limitação do detailed router, embora os verificadores finais
  tenham passado;
- o fluxo completo é um **PASS didático de RTL até GDSII**, não signoff: há violações
  de slew em todos os nove cantos, capacitância nos três cantos SS e 75 violações de
  fanout em cada canto; `Yosys.EQY` também permaneceu desabilitado;
- este resultado histórico não qualifica sozinho a CPU para o CHIPUS; a adoção
  posterior exige ampliar testes e validar integração com memória e ADC.

## 1.1 Registro da reexecução no Docker/UNIC-CASS

Esta sequência funcional foi executada no diretório compartilhado montado no
contêiner. Nessa parte, os produtos grandes ou temporários foram mantidos no
repositório upstream ou em `/tmp`; o diretório único de `runs/` surgiu somente na
etapa física posterior e permanece ignorado pelo Git.

### Etapa D1 — identificar as ferramentas do contêiner

~~~bash
command -v iverilog vvp yosys
iverilog -V 2>&1 | sed -n '1p'
yosys -V
~~~

Resultado observado:

~~~text
/opt/iverilog/25a84/bin/iverilog
/opt/iverilog/25a84/bin/vvp
/opt/yosys/yosys-0.44/bin/yosys
Icarus Verilog version 13.0 (devel)
Yosys 0.44
~~~

Esse passo prova qual instalação será usada. Estar dentro do Docker não implica que
toda ferramenta possível esteja instalada: inicialmente não havia compilador
RISC-V no contêiner.

### Etapa D2 — compilar e executar o `test_ez` upstream

Na raiz de `ip-candidates/riscv/picorv32`:

~~~bash
iverilog -o testbench_ez.vvp -DCOMPRESSED_ISA \
  testbench_ez.v picorv32.v
chmod -x testbench_ez.vvp
vvp -N testbench_ez.vvp
echo "exit=$?"
~~~

Foram observados fetches de instrução, leituras e escritas sucessivas no endereço
`0x000003fc`. A execução terminou com `exit=0`. Esse teste é simples e termina por
tempo; por isso, o código zero prova término normal, mas não é uma verificação ampla
da ISA.

### Etapa D3 — simular a ROM autochecking do laboratório

No diretório `mini-SoC/experiments/picorv32-learning`:

~~~bash
iverilog -g2012 \
  -DPICORV32_LAB_ROM \
  -DPICORV32_LAB_TB \
  -s tb_program_rom \
  -o /tmp/tb_program_rom.vvp \
  picorv32_lab.v

vvp -N /tmp/tb_program_rom.vvp
~~~

Prova obtida:

~~~text
[PASS] PROGRAM_ROM: 8 palavras verificadas
picorv32_lab.v:80: $finish called at 76000 (1ps)
~~~

Aqui o testbench compara as oito palavras lidas com valores esperados; portanto o
`PASS` é mais forte do que simplesmente aguardar o fim da simulação.

### Etapa D4 — verificar a inferência da ROM com Yosys

~~~bash
yosys -Q -p '
  read_verilog -sv -DPICORV32_LAB_ROM picorv32_lab.v;
  hierarchy -check -top picorv32_program_rom;
  proc;
  memory_collect;
  check;
  stat
'
echo "exit=$?"
~~~

Prova obtida:

~~~text
Found and reported 0 problems.
Number of cells: 2
  $dff    1
  $mem_v2 1
exit=0
~~~

O `$mem_v2` é a representação interna de uma memória no Yosys. Ainda não representa
uma SRAM física SKY130.

### Etapa D5 — simular o Simple System compacto

~~~bash
iverilog -g2012 \
  -DPICORV32_LAB_SYSTEM \
  -DPICORV32_LAB_TB \
  -s tb_picorv32_simple_system \
  -o /tmp/tb_picorv32_simple_system.vvp \
  picorv32_lab.v \
  ../../../ip-candidates/riscv/picorv32/picorv32.v

vvp -N /tmp/tb_picorv32_simple_system.vvp
~~~

Prova obtida:

~~~text
[PASS] PICORV32_SIMPLE_SYSTEM: contador=5 ciclos=120
picorv32_lab.v:203: $finish called at 1305000 (1ps)
~~~

Esse teste reúne core, clock/reset, memória de instruções/dados, programa incorporado
e uma condição determinística de término. Ele não usa ainda um ELF ou HEX externo.

### Etapa D6 — disponibilizar o compilador RISC-V

As buscas iniciais por `riscv32-unknown-elf-gcc`,
`riscv64-unknown-elf-gcc` e `clang` falharam. Como `sudo` estava disponível, foram
instalados os pacotes:

~~~bash
sudo apt update
sudo apt install -y \
  gcc-riscv64-unknown-elf \
  binutils-riscv64-unknown-elf

riscv64-unknown-elf-gcc --version | sed -n '1p'
riscv64-unknown-elf-gcc -print-multi-lib | grep rv32
~~~

O GCC 10.2.0 instalado oferece, entre outras combinações, `rv32i/ilp32` e
`rv32imac/ilp32`. O nome `riscv64-unknown-elf-gcc` descreve a toolchain; as opções
`-march=rv32... -mabi=ilp32` fazem-na gerar código de 32 bits. Se o contêiner for
efêmero, essa instalação deverá ser repetida ou incorporada à imagem.

### Etapa D7 — recompilar e inspecionar `hello.o`

~~~bash
make -B \
  TOOLCHAIN_PREFIX=riscv64-unknown-elf- \
  firmware/hello.o

riscv64-unknown-elf-nm firmware/hello.o
~~~

Saída essencial:

~~~text
00000000 T hello
         U print_str
~~~

`T hello` significa que o objeto define a função `hello`. `U print_str` significa
que essa função será resolvida apenas durante a ligação. O utilitário host `file` não
estava instalado no contêiner, mas isso não bloqueou compilação, `nm`, `objdump`,
ligação ou simulação.

### Etapa D8 — compilar e ligar o firmware completo

~~~bash
make -j1 -B \
  TOOLCHAIN_PREFIX=riscv64-unknown-elf- \
  firmware/firmware.hex

echo "exit=$?"
riscv64-unknown-elf-objdump -f firmware/firmware.elf
ls -lh firmware/firmware.elf \
       firmware/firmware.bin \
       firmware/firmware.hex
~~~

Prova obtida:

~~~text
exit=0
firmware/firmware.elf: file format elf32-littleriscv
architecture: riscv:rv32
start address 0x00000000
firmware.bin  51K
firmware.elf  79K
firmware.hex 153K
~~~

Cadeia produzida pelo Makefile:

~~~text
fontes C/assembly
  -> objetos .o
  -> firmware.elf (ligação e mapa de endereços)
  -> firmware.bin (objcopy)
  -> firmware.hex (makehex.py)
~~~

O ELF preserva estrutura e símbolos úteis para inspeção. O testbench usa o HEX para
pré-carregar o modelo de memória.

### Etapa D9 — executar o firmware completo no testbench upstream

~~~bash
make -B testbench.vvp

set -o pipefail
vvp -N testbench.vvp 2>&1 \
  | tee /tmp/picorv32-full-test.log \
  | tail -n 40

status=${PIPESTATUS[0]}
echo "exit=$status"
grep -E 'ALL TESTS PASSED\.|ERROR!|TIMEOUT' \
  /tmp/picorv32-full-test.log
~~~

Prova obtida:

~~~text
Number of fast external IRQs counted: 52
Number of slow external IRQs counted: 6
Number of timer IRQs counted: 22
TRAP after 460537 clock cycles
ALL TESTS PASSED.
testbench.v:266: $finish called at 4606470000 (1ps)
exit=0
ALL TESTS PASSED.
~~~

Hierarquia principal desse teste:

~~~text
testbench
└─ top : picorv32_wrapper
   ├─ uut : picorv32_axi
   │  └─ core PicoRV32
   └─ mem : axi4_memory
      └─ $readmemh("firmware/firmware.hex", ...)
~~~

O wrapper habilita ISA comprimida, multiplicação, divisão, interrupções e trace. A
memória sinaliza que os testes terminaram corretamente; quando o core chega ao
`trap`, o testbench imprime `ALL TESTS PASSED.` somente se esse indicador estiver
ativo. Portanto, nesse contexto, `TRAP` é o mecanismo de encerramento e não uma falha.

### Etapa D10 — encerramento do laboratório funcional

As simulações simples e completa, a inferência isolada da ROM, a construção do
firmware e o teste upstream completo passaram no UNIC-CASS. A configuração funcional
de referência é RV32IMC, com multiplicação, divisão, interrupções e trace habilitados.

A primeira síntese genérica sem `COMPRESSED_ISA` permanece documentada apenas para
mostrar o efeito dos parâmetros. A síntese equivalente ao testbench e todo o caminho
SKY130 até GDSII foram concluídos depois, nas etapas S2–S17 de `SINTESE.md`.

## 2. Conceitos mínimos

Um **comando** não é instanciado. Ele é digitado, expandido pelo shell ou executado
por Make/FuseSoC. Um **módulo RTL** é instanciado dentro de outro módulo.

Uma regra Make possui esta forma:

~~~make
alvo: dependencias
	receita
~~~

Variáveis automáticas importantes:

| Forma | Significado |
| --- | --- |
| $@ | nome do alvo |
| $^ | todas as dependências |
| $< | primeira dependência |
| $(NOME) | valor da variável NOME |

O comando abaixo mostra receitas sem executá-las:

~~~bash
make -nB alvo
~~~

- -n apenas imprime;
- -B força a exibição mesmo quando o produto já está atualizado.

## 3. De onde vem o test_ez upstream

Na raiz do PicoRV32:

~~~bash
make -nB test_ez
make test_ez
~~~

O Makefile upstream contém:

- linhas 11-12: define IVERILOG e VVP;
- linha 39: declara o alvo test_ez;
- linha 40: executa o arquivo .vvp;
- linha 69: declara as fontes testbench_ez.v e picorv32.v;
- linha 70: chama o Icarus Verilog.

Expansão essencial:

~~~bash
iverilog -o testbench_ez.vvp -DCOMPRESSED_ISA \
  testbench_ez.v picorv32.v
chmod -x testbench_ez.vvp
vvp -N testbench_ez.vvp
~~~

Função de cada parte:

| Trecho | Função |
| --- | --- |
| iverilog | analisa e elabora Verilog/SystemVerilog |
| -o arquivo.vvp | escolhe o programa de simulação gerado |
| -DCOMPRESSED_ISA | define uma macro Verilog |
| arquivos .v | fornece as definições de módulos |
| vvp | executa o programa de simulação |
| -N | trata $stop como término em vez de pausa interativa |

Os arquivos na linha de comando não definem a hierarquia por sua ordem. A hierarquia
nasce das instâncias no RTL:

~~~text
testbench                         testbench_ez.v:10
└─ uut : picorv32                 testbench_ez.v:47
   └─ implementação do core       picorv32.v:62 em diante
~~~

No testbench upstream:

- always #5 gera clock com período de 10 ns;
- resetn começa em zero e é liberado após 100 bordas;
- a memória possui 256 palavras de 32 bits, totalizando 1 KiB;
- mem_valid && mem_ready confirma uma transferência;
- mem_wstrb igual a zero representa leitura;
- mem_wstrb diferente de zero habilita bytes da escrita;
- o programa incrementa continuamente a palavra no endereço 0x3fc;
- o teste termina por tempo, sem verificar automaticamente o contador.

## 4. Arquivo compacto do laboratório

picorv32_lab.v possui duas seções de design, habilitadas separadamente:

| Macro | Bloco incluído |
| --- | --- |
| PICORV32_LAB_ROM | ROM síncrona de oito palavras |
| PICORV32_LAB_SYSTEM | core + memória unificada de 1 KiB |
| PICORV32_LAB_TB | testbench do bloco escolhido |

Isso mantém testbench e RTL logicamente separados durante compilação/síntese, mesmo
estando no mesmo arquivo para reduzir a poluição do workspace.

### 4.1 Simular a ROM

Execute a partir deste diretório:

~~~bash
iverilog -g2012 \
  -DPICORV32_LAB_ROM \
  -DPICORV32_LAB_TB \
  -s tb_program_rom \
  -o /tmp/tb_program_rom.vvp \
  picorv32_lab.v

vvp -N /tmp/tb_program_rom.vvp
~~~

Interpretação:

- -g2012 habilita SystemVerilog/IEEE 1800-2012;
- -D escolhe as seções compiladas;
- -s escolhe explicitamente o módulo raiz;
- -o grava o produto regenerável em /tmp;
- tb_program_rom instancia picorv32_program_rom como dut;
- o teste compara automaticamente as oito palavras.

Hierarquia:

~~~text
tb_program_rom
└─ dut : picorv32_program_rom
   └─ mem[0:7] com o programa incorporado
~~~

Resultado esperado:

~~~text
[PASS] PROGRAM_ROM: 8 palavras verificadas
~~~

### 4.2 Sintetizar a ROM

~~~bash
yosys -Q -p '
  read_verilog -sv -DPICORV32_LAB_ROM picorv32_lab.v;
  hierarchy -check -top picorv32_program_rom;
  proc;
  memory_collect;
  check;
  stat
'
~~~

Etapas:

1. read_verilog lê somente a seção da ROM;
2. hierarchy escolhe a raiz sintetizável;
3. proc converte initial/always para a representação interna;
4. memory_collect mantém a memória como célula genérica;
5. check e stat verificam e resumem o resultado.

O resultado esperado contém uma célula $mem_v2 e um $dff na saída síncrona.

### 4.3 Simular o Simple System

~~~bash
iverilog -g2012 \
  -DPICORV32_LAB_SYSTEM \
  -DPICORV32_LAB_TB \
  -s tb_picorv32_simple_system \
  -o /tmp/tb_picorv32_simple_system.vvp \
  picorv32_lab.v \
  ../../../ip-candidates/riscv/picorv32/picorv32.v

vvp -N /tmp/tb_picorv32_simple_system.vvp
~~~

Hierarquia:

~~~text
tb_picorv32_simple_system
└─ dut : picorv32_simple_system
   ├─ cpu : picorv32
   └─ memory[0:255]
~~~

O programa está incorporado nas primeiras oito palavras. Ele incrementa a última
palavra da memória. Quando uma escrita grava 5 em 0x3fc, o sistema ativa done_o. O
testbench também falha em trap ou timeout. Esse mecanismo impede uma simulação
infinita e cria um resultado autochecking.

Resultado esperado:

~~~text
[PASS] PICORV32_SIMPLE_SYSTEM: contador=5 ciclos=120
~~~

## 5. Compilar código C para RISC-V

Na raiz do PicoRV32:

~~~bash
make -nB \
  TOOLCHAIN_PREFIX=riscv64-unknown-elf- \
  firmware/hello.o

make \
  TOOLCHAIN_PREFIX=riscv64-unknown-elf- \
  firmware/hello.o
~~~

A regra genérica está no Makefile upstream, linha 118:

~~~make
firmware/%.o: firmware/%.c
	$(TOOLCHAIN_PREFIX)gcc ... -o $@ $<
~~~

O caractere % recebe hello. Portanto:

- entrada: firmware/hello.c;
- saída: firmware/hello.o;
- gcc -c compila sem ligar;
- -march=rv32ic escolhe RV32I com instruções comprimidas;
- -mabi=ilp32 usa int, long e ponteiros de 32 bits;
- -ffreestanding -nostdlib indica ambiente sem sistema operacional.

Quando examinado isoladamente, `hello.o` ainda referencia `print_str`, como se espera
de um objeto relocável. Na etapa D8, o linker reuniu esse objeto com `print.o`, os
demais módulos do firmware e os testes; na etapa D9, o resultado foi executado.

## 6. Portas essenciais do PicoRV32

~~~text
clk/resetn
    |
    v
+-----------+       mem_valid, mem_addr, mem_wdata, mem_wstrb
| PicoRV32  | -----------------------------------------------> memória
|           | <-----------------------------------------------
+-----------+                 mem_ready, mem_rdata
    |
    └─ trap
~~~

| Porta | Função |
| --- | --- |
| clk | relógio |
| resetn | reset ativo em zero |
| trap | exceção/trap não tratada |
| mem_valid | CPU solicita transação |
| mem_instr | diferencia fetch de acesso de dados |
| mem_ready | memória concluiu a transação |
| mem_addr | endereço em bytes |
| mem_wdata | dado de escrita |
| mem_wstrb | habilitação por byte; zero significa leitura |
| mem_rdata | dado retornado |

Interfaces mem_la, PCPI, IRQ, RVFI e trace podem ser estudadas depois. Primeiro é
suficiente compreender o handshake mem_valid/mem_ready.

## 7. Correspondência com o Ibex

No PicoRV32, o Makefile entrega diretamente testbench_ez.v e picorv32.v ao Icarus. O
Ibex possui muitos pacotes e dependências, então usa:

- FuseSoC para ler manifestos .core e resolver dependências;
- Edalize para gerar a configuração do backend;
- Verilator para elaborar SystemVerilog e gerar o simulador C++;
- GCC RISC-V para compilar e ligar o firmware.

O comando oficial está em examples/simple_system/README.md:

~~~bash
fusesoc --cores-root=. run --target=sim --setup --build \
  lowrisc:ibex:ibex_simple_system \
  $(util/ibex_config.py small fusesoc_opts)
~~~

| Trecho | Função |
| --- | --- |
| --cores-root=. | procura manifestos a partir da raiz do Ibex |
| run | processa um core FuseSoC |
| --target=sim | escolhe o alvo de simulação |
| --setup --build | prepara e compila o simulador |
| lowrisc:ibex:ibex_simple_system | identificador VLNV do sistema |
| $(...) | shell substitui pela saída de ibex_config.py |

Cadeia dos manifestos:

~~~text
ibex_simple_system.core
└─ ibex_simple_system_core.core
   ├─ ibex_top_tracing.core
   ├─ shared/sim_shared.core
   ├─ rtl/ibex_simple_system.sv
   └─ suporte C++ do Verilator
~~~

Hierarquia RTL:

~~~text
programa C++ do simulador
└─ ibex_simple_system
   ├─ u_bus : bus
   ├─ u_top : ibex_top_tracing
   │  └─ u_ibex_top : ibex_top
   │     └─ u_ibex_core : ibex_core
   ├─ u_ram : ram_2p
   │  └─ u_ram : prim_ram_2p
   ├─ u_simulator_ctrl : simulator_ctrl
   └─ u_timer : timer
~~~

Locais das instâncias:

| Instância | Arquivo e início da construção |
| --- | --- |
| u_bus | examples/simple_system/rtl/ibex_simple_system.sv:158 |
| u_top | examples/simple_system/rtl/ibex_simple_system.sv:208 |
| u_ram | examples/simple_system/rtl/ibex_simple_system.sv:319 |
| u_simulator_ctrl | examples/simple_system/rtl/ibex_simple_system.sv:344 |
| u_timer | examples/simple_system/rtl/ibex_simple_system.sv:359 |
| u_ibex_top | rtl/ibex_top_tracing.sv:223 |
| u_ibex_core | rtl/ibex_top.sv:369 |

O Simple System do Ibex usa um controlador C++ em vez de um testbench SystemVerilog
convencional:

- ibex_simple_system_main.cc cria SimpleSystem;
- ibex_simple_system.cc associa IO_CLK e IO_RST_N;
- a área de memória recebe o nome lógico ram;
- --meminit=ram,arquivo.elf carrega o programa no modelo.

## 8. Firmware, saída e término do Ibex

Para revelar a compilação sem executar:

~~~bash
make -nB -C examples/sw/simple_system/hello_test \
  CC=riscv64-unknown-elf-gcc
~~~

Para construir:

~~~bash
make -C examples/sw/simple_system/hello_test \
  CC=riscv64-unknown-elf-gcc
~~~

O Makefile de hello_test define PROGRAM=hello_test e inclui common/common.mk.
common.mk compila C/assembly, liga hello_test.elf e deriva .bin/.vmem.

Execução:

~~~bash
./build/lowrisc_ibex_ibex_simple_system_0/sim-verilator/Vibex_simple_system \
  --meminit=ram,./examples/sw/simple_system/hello_test/hello_test.elf
~~~

Caminho do término:

~~~text
hello_test.c retorna de main
  └─ crt0.S escreve 1 em 0x20008
       └─ bus seleciona simulator_ctrl
            └─ simulator_ctrl chama $finish
~~~

Mapa essencial:

| Endereço | Função |
| --- | --- |
| 0x20000 | caractere ASCII para o log |
| 0x20008 | escrever 1 encerra a simulação |
| 0x30000 | timer |
| 0x100000–0x1fffff | RAM de instruções e dados |
| 0x100080 | primeira instrução após o vetor |

O linker coloca a RAM em 0x100000 e a entrada em vetor + 0x80. O RTL usa
boot_addr_i=0x100000, portanto hardware e firmware concordam.

## 9. Próximo roteiro manual do Ibex

Na raiz do Ibex, execute uma etapa por vez:

~~~bash
# 1. Mostrar os parâmetros small.
python3 util/ibex_config.py small fusesoc_opts

# 2. Mostrar, sem executar, a construção do firmware.
make -nB -C examples/sw/simple_system/hello_test \
  CC=riscv64-unknown-elf-gcc

# 3. Construir o firmware.
make -C examples/sw/simple_system/hello_test \
  CC=riscv64-unknown-elf-gcc

# 4. Construir o simulador.
fusesoc --cores-root=. run --target=sim --setup --build \
  lowrisc:ibex:ibex_simple_system \
  $(util/ibex_config.py small fusesoc_opts)

# 5. Executar carregando o ELF.
./build/lowrisc_ibex_ibex_simple_system_0/sim-verilator/Vibex_simple_system \
  --meminit=ram,./examples/sw/simple_system/hello_test/hello_test.elf
~~~

As provas são diferentes:

- passo 3: firmware compilado e ligado;
- passo 4: hardware elaborado e simulador construído;
- passo 5: CPU executou firmware, acessou memória/periféricos e terminou.

## 10. Por que limitar max fanout

Fanout é a quantidade de entradas alimentadas por uma saída. Muitos destinos aumentam
carga capacitiva, atraso e slew. A restrição orienta síntese/reparo a inserir buffers
ou replicar lógica.

Um limite baixo demais produz buffers, área, potência e congestionamento; um limite
alto demais permite redes lentas. Clock é tratado principalmente por CTS. Reset,
enable e controle também podem exigir árvores de buffers. Portanto
MAX_FANOUT_CONSTRAINT=10 é uma meta física, não uma prova de erro funcional no RTL.

No resultado físico final, 75 redes ainda excederam esse limite em cada canto. Isso
não invalidou a simulação, DRC ou LVS, mas impede chamar o experimento de signoff
elétrico: são redes que ainda exigem investigação e reparo de implementação.

## 11. Encerramento e próximo uso

O laboratório PicoRV32 está encerrado com as seguintes provas separadas:

| Camada | Prova principal | Limitação |
| --- | --- | --- |
| RTL simples | `test_ez` terminou com código 0 | não executa firmware C |
| memória | ROM autochecking verificou 8 palavras | `$mem_v2` não é macro SRAM |
| sistema mínimo | contador chegou a 5 em 120 ciclos | programa pequeno e dirigido |
| firmware upstream | `ALL TESTS PASSED.` após 460.537 ciclos | não representa o CHIPUS |
| síntese | zero células não mapeadas e zero problemas estruturais | equivalência formal desabilitada |
| layout | GDSII, XOR, DRC, LVS e antena passaram | slew, capacitância e fanout abertos |

Para revisar o trabalho sem gerar novos arquivos:

1. leia este `README.md` até D10 para entender compilação, preload e simulação;
2. abra `picorv32_lab.v` para localizar ROM, memória, CPU e testbenches;
3. leia `SINTESE.md` de S1 a S5 para entender Yosys e células SKY130;
4. use S6–S17 para estudar STA, floorplan, PDN, placement, CTS, routing e as
   verificações finais;
5. use o mapa de artefatos no final de `SINTESE.md` para localizar cada resultado.

O próximo trabalho vigente é validar PicoRV32, estudar `picosoc/` e definir a
integração do ADC conforme `docs/architecture.md`. A seção 9 permanece como referência
histórica do Ibex. A adoção do PicoRV32 veio do alinhamento posterior do grupo, não
apenas da conclusão deste experimento físico.
