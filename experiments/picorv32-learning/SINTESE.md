# Síntese e implementação física didática do PicoRV32

Este documento registra o caminho do RTL sintetizável até GDSII. A simulação, o
firmware e os conceitos de testbench permanecem no `README.md` do laboratório.

## 1. Objetivo e limites

O objetivo começa com a transformação do RTL `picorv32.v` em uma netlist lógica com
Yosys e avança, de forma incremental, por mapeamento SKY130, STA, floorplan, PDN,
placement, CTS, roteamento e verificações finais. Cada etapa registra comando,
resultado, prova e limitação.

Mesmo tendo chegado a GDSII, este experimento não é:

- síntese da memória ou do testbench;
- equivalência formal RTL versus netlist, pois `Yosys.EQY` ficou desabilitado;
- fechamento elétrico, pois ainda há violações de slew, capacitância e fanout;
- qualificação automática do PicoRV32 como CPU do CHIPUS.

### Mapa rápido das execuções

| Passo | Destino ou objetivo | O que se aprende | Estado |
| --- | --- | --- | --- |
| S1 | síntese Yosys RV32IM | elaborar e contar lógica genérica | PASS |
| S2 | síntese Yosys RV32IMC | reproduzir os parâmetros do teste funcional | PASS |
| S3 | simulação da netlist genérica | separar síntese de equivalência prática | PASS |
| S4 | mapeamento SKY130 manual | Liberty, células e falsos avisos sem contexto | PASS didático |
| S5 | `Yosys.Synthesis` | usar as políticas oficiais do PDK no LibreLane | PASS |
| S6 | `OpenROAD.STAPrePNR` | ler setup, hold e limites elétricos antes do P&R | PASS com pendências |
| S7 | STA com primeiro SDC | detectar clock propagado incorretamente antes do CTS | FAIL controlado |
| S8 | STA com SDC corrigido | validar clock ideal pré-CTS | PASS |
| S9 | `OpenROAD.Floorplan` | criar die, core, rows e tracks | PASS |
| S10 | `OpenROAD.GeneratePDN` | inserir taps e rede de alimentação | PASS |
| S11 | `OpenROAD.GlobalPlacement` | distribuir células e estimar congestionamento | PASS |
| S12 | `OpenROAD.DetailedPlacement` | reparar e legalizar células | PASS |
| S13 | `OpenROAD.CTS` | construir a árvore física de clock | PASS |
| S14 | `OpenROAD.STAMidPNR-2` | analisar e reparar timing pós-CTS | PASS em TT |
| S15 | `OpenROAD.GlobalRouting` | reservar caminhos e medir overflow | PASS |
| S16 | `OpenROAD.DetailedRouting` | criar fios/vias e verificar DRC interno | PASS |
| S17 | fluxo restante até GDSII | RCX, STA multicorner, stream-out, DRC e LVS | PASS geométrico; elétrica aberta |

`PASS com pendências` significa que a ferramenta concluiu e o objetivo daquela etapa
foi atingido, mas o relatório contém itens que as etapas físicas seguintes ainda
precisam tratar. O `FAIL controlado` de S7 foi mantido porque ensinou a distinguir erro
de restrição de erro funcional no RTL.

## 2. Configuração funcional usada como referência

O testbench upstream instancia `picorv32_axi` com:

| Parâmetro | Valor |
| --- | ---: |
| `COMPRESSED_ISA` | 1 |
| `ENABLE_MUL` | 1 |
| `ENABLE_DIV` | 1 |
| `ENABLE_IRQ` | 1 |
| `ENABLE_TRACE` | 1 |

Uma síntese comparável à simulação completa precisa repetir esses cinco parâmetros.
O firmware usa RV32IMC: base RV32I, multiplicação/divisão e instruções comprimidas.

## 3. Execução S1 — síntese genérica sem ISA comprimida

### 3.1 Comando executado

Na raiz de `ip-candidates/riscv/picorv32` foi executado:

~~~bash
yosys \
  -l /tmp/picorv32-axi-synth.log \
  -p 'read_verilog picorv32.v; hierarchy -check -top picorv32_axi -chparam ENABLE_MUL 1 -chparam ENABLE_DIV 1 -chparam ENABLE_IRQ 1 -chparam ENABLE_TRACE 1; synth -top picorv32_axi; check; stat; write_json /tmp/picorv32_axi.json'

status=$?
echo "exit=$status"

grep -E \
  '=== picorv32_axi ===|Number of wires:|Number of cells:|Found and reported' \
  /tmp/picorv32-axi-synth.log

ls -lh /tmp/picorv32_axi.json
~~~

O comando não contém `-chparam COMPRESSED_ISA 1`. Portanto, o valor padrão zero foi
usado. Essa execução representa uma configuração RV32IM com AXI, interrupções e
trace, e não a configuração RV32IMC do teste funcional.

### 3.2 Função de cada comando Yosys

| Trecho | Função |
| --- | --- |
| `read_verilog picorv32.v` | lê e analisa o RTL upstream |
| `hierarchy -check` | verifica referências e instanciações |
| `-top picorv32_axi` | escolhe o wrapper AXI como raiz |
| `-chparam` | substitui parâmetros antes da elaboração |
| `synth` | converte processos e expressões em células lógicas genéricas |
| `check` | procura problemas estruturais na netlist |
| `stat` | mostra estatísticas por módulo e da hierarquia completa |
| `write_json` | grava uma representação regenerável da netlist |
| `-l` | salva o log completo fora do workspace, em `/tmp` |

### 3.3 Resultado observado no UNIC-CASS

~~~text
Executing JSON backend.
CPU: user 3.36 s, system 0.16 s
Memória máxima: 89.59 MB
Yosys 0.44
exit=0
Found and reported 0 problems.

Núcleo PicoRV32 parametrizado:
  Number of wires:  8459
  Number of cells: 10689

Módulo picorv32_axi:
  Number of wires:    39
  Number of cells:     2

Hierarquia completa:
  Number of wires: 10117
  Number of cells: 12805

/tmp/picorv32_axi.json: 7.2 MB
~~~

Classificação da etapa: **PASS de síntese genérica da configuração S1**.

### 3.4 Por que aparecem vários números

O `stat` apresenta cada módulo separadamente e depois expande a árvore inteira:

~~~text
picorv32_axi
├─ PicoRV32 parametrizado
│  ├─ picorv32_pcpi_mul
│  └─ picorv32_pcpi_div
└─ picorv32_axi_adapter
~~~

Os dois elementos informados diretamente em `picorv32_axi` são duas **instâncias de
submódulos**, não apenas duas portas lógicas. Depois de expandir esses submódulos, a
hierarquia completa contém 12.805 células genéricas.

O resumo intermediário de 10.689 células pertence ao núcleo PicoRV32 parametrizado.
Os resumos de 24, 1.201 e 893 células pertencem ao adaptador AXI, divisor e
multiplicador. Não se deve somar todos os números literalmente: o núcleo ainda conta
as instâncias do multiplicador e divisor, que o resumo hierárquico substitui pelo
conteúdo interno.

### 3.5 O que o resultado prova

- `picorv32.v` foi aceito pelo frontend do Yosys;
- a hierarquia `picorv32_axi` foi resolvida;
- multiplicador, divisor, interrupções e trace foram elaborados;
- a netlist genérica passou pelo `check` sem problemas estruturais;
- o trabalho consumiu menos de 90 MB de RAM e poucos segundos;
- um JSON de 7,2 MB foi produzido em `/tmp`.

O resultado não prova comportamento funcional pós-síntese nem adequação a SKY130.
Também não é diretamente comparável ao teste upstream completo porque a ISA
comprimida não foi habilitada.

## 4. Execução S2 — configuração equivalente ao teste funcional

S2 repetiu S1 acrescentando `COMPRESSED_ISA=1` e usou nomes de saída distintos para
preservar as duas configurações:

~~~bash
yosys \
  -l /tmp/picorv32-axi-rv32imc-synth.log \
  -p 'read_verilog picorv32.v; hierarchy -check -top picorv32_axi -chparam COMPRESSED_ISA 1 -chparam ENABLE_MUL 1 -chparam ENABLE_DIV 1 -chparam ENABLE_IRQ 1 -chparam ENABLE_TRACE 1; synth -top picorv32_axi; check; stat; write_json /tmp/picorv32_axi_rv32imc.json'

status=$?
echo "exit=$status"

grep -n -A25 '^=== design hierarchy ===' \
  /tmp/picorv32-axi-rv32imc-synth.log \
  | tail -n 27

ls -lh /tmp/picorv32_axi_rv32imc.json
~~~

Critérios de sucesso:

1. `exit=0`;
2. `Found and reported 0 problems.` no log;
3. presença de `picorv32_axi`, do core parametrizado, multiplicador, divisor e
   adaptador AXI na hierarquia;
4. JSON criado em `/tmp`;
5. números registrados sem confundir estatística modular com total hierárquico.

### 4.1 Resultado observado no UNIC-CASS

~~~text
Executing JSON backend.
CPU: user 3.13 s, system 0.10 s
Memória máxima: 97.32 MB
Yosys 0.44
exit=0

Hierarquia completa:
  Number of wires:        11361
  Number of wire bits:    15923
  Number of public wires:   315
  Number of public bits:   4354
  Number of ports:          105
  Number of port bits:     1314
  Number of memories:         0
  Number of memory bits:      0
  Number of processes:        0
  Number of cells:        14078

Células mostradas no trecho capturado:
  $_ANDNOT_   2451
  $_AND_       666
  $_DFFE_PN_     7
  $_DFFE_PP_  1698
  $_DFF_P_     181
  $_MUX_      3922
  $_NAND_      538
  $_NOR_       441

/tmp/picorv32_axi_rv32imc.json: 7.9 MB
~~~

O hash do módulo parametrizado mudou de `c314...` em S1 para `f97d...` em S2. Isso
confirma que o Yosys elaborou outra combinação de parâmetros. A hierarquia continua
contendo `picorv32_axi`, o núcleo parametrizado, `picorv32_pcpi_div`,
`picorv32_pcpi_mul` e `picorv32_axi_adapter`.

O comando terminou com código zero. A consulta posterior ao log mostrou três linhas
`Found and reported 0 problems.`. A repetição é normal porque a sequência de síntese
e o comando explícito `check` executam verificações em mais de um ponto do fluxo.

Classificação da etapa: **PASS de síntese genérica equivalente à configuração
simulada**.

### 4.2 Comparação S1 × S2

| Métrica | S1 sem C | S2 com C | Diferença |
| --- | ---: | ---: | ---: |
| wires | 10.117 | 11.361 | +1.244 (+12,30%) |
| wire bits | 14.697 | 15.923 | +1.226 (+8,34%) |
| células genéricas | 12.805 | 14.078 | +1.273 (+9,94%) |
| pico de memória do Yosys | 89,59 MB | 97,32 MB | +7,73 MB (+8,63%) |
| JSON | 7,2 MB | 7,9 MB | +0,7 MB (aprox. +9,72%) |

Nesse experimento, habilitar as instruções comprimidas acrescentou lógica de
decodificação e controle e elevou em aproximadamente 9,94% a quantidade de células
genéricas. Isso não significa aumento idêntico de área, potência ou atraso após
mapeamento para SKY130; essas grandezas dependem da biblioteca e das otimizações da
síntese tecnológica.

### 4.3 Resultado do `check`

~~~text
Found and reported 0 problems.
Found and reported 0 problems.
Found and reported 0 problems.
~~~

S2 está encerrada. O JSON continua sendo um artefato temporário em `/tmp`; o
repositório guarda o comando e as métricas, não a netlist regenerável de 7,9 MB.

## 5. Execução S3 — simulação da netlist genérica

O próprio PicoRV32 fornece um fluxo pós-síntese em
`scripts/yosys/synth_sim.ys`. Ele:

1. lê `picorv32.v`;
2. aplica os mesmos cinco parâmetros de S2;
3. sintetiza `picorv32_axi`;
4. escreve `synth.v`;
5. compila `testbench.v` com `SYNTH_TEST`, substituindo o RTL do core pela netlist;
6. executa o mesmo firmware e exige `ALL TESTS PASSED.`.

O alvo upstream correspondente é:

~~~bash
make -j1 \
  TOOLCHAIN_PREFIX=riscv64-unknown-elf- \
  test_synth
~~~

Esse teste não é equivalência formal, mas verifica empiricamente que a netlist
genérica continua executando o firmware de regressão. Ele cria `synth.v`, `synth.log`
e `testbench_synth.vvp` na raiz do PicoRV32; são produtos regeneráveis e não devem ser
adicionados ao Git.

### 5.1 Resultado observado no UNIC-CASS

~~~text
Number of fast external IRQs counted: 52
Number of slow external IRQs counted: 6
Number of timer IRQs counted: 22
TRAP after 460537 clock cycles
ALL TESTS PASSED.
testbench.v:266: $finish called at 4606470000 (1ps)
~~~

Classificação da etapa: **PASS de simulação pós-síntese genérica**.

Os valores observados são iguais aos da simulação RTL completa:

| Evidência observável | RTL | Netlist genérica |
| --- | ---: | ---: |
| IRQs externas rápidas | 52 | 52 |
| IRQs externas lentas | 6 | 6 |
| IRQs de timer | 22 | 22 |
| ciclo do `TRAP` | 460.537 | 460.537 |
| marcador final | `ALL TESTS PASSED.` | `ALL TESTS PASSED.` |

Isso fornece uma forte evidência de equivalência funcional para o firmware exercitado,
mas não substitui equivalência formal nem cobre todos os estados possíveis do core.

## 6. Entrada tecnológica SKY130 confirmada

S1 e S2 usaram células genéricas do Yosys. Antes do mapeamento tecnológico, deve-se
confirmar a biblioteca Liberty oficial escolhida pelo projeto:

~~~text
/opt/pdks/sky130A/libs.ref/sky130_fd_sc_hd/lib/
  sky130_fd_sc_hd__tt_025C_1v80.lib
~~~

Verificação executada no UNIC-CASS:

~~~bash
LIB=/opt/pdks/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

test -r "$LIB"
echo "readable=$?"
ls -lh "$LIB"
grep -m1 '^library' "$LIB"
~~~

Resultado:

~~~text
readable=0
-rw-r--r-- 1 root root 13M Mar 17 2026 ...sky130_fd_sc_hd__tt_025C_1v80.lib
library ("sky130_fd_sc_hd__tt_025C_1v80") {
~~~

`readable=0` é sucesso no padrão de códigos de saída Unix. O arquivo é a descrição
Liberty da biblioteca `sky130_fd_sc_hd` no canto típico, temperatura de 25 °C e
tensão de 1,80 V. Ele contém funções lógicas, atrasos, restrições e áreas usadas pelas
ferramentas de síntese e STA.

## 7. Execução S4 — mapeamento direto para células SKY130

S4 usou a mesma configuração RV32IMC de S2, mas acrescentou:

- `dfflibmap` para mapear flip-flops;
- `abc -liberty` para mapear lógica combinacional;
- `stat -liberty` para calcular estatísticas com a biblioteca;
- uma netlist Verilog tecnológica em `/tmp`.

Na raiz de `ip-candidates/riscv/picorv32`:

~~~bash
LIB=/opt/pdks/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib

yosys \
  -l /tmp/picorv32-axi-sky130-synth.log \
  -p "read_verilog picorv32.v; hierarchy -check -top picorv32_axi -chparam COMPRESSED_ISA 1 -chparam ENABLE_MUL 1 -chparam ENABLE_DIV 1 -chparam ENABLE_IRQ 1 -chparam ENABLE_TRACE 1; synth -top picorv32_axi; dfflibmap -liberty $LIB; abc -liberty $LIB; clean; check; stat -liberty $LIB; write_verilog -noattr -noexpr /tmp/picorv32_axi_sky130.v"

status=$?
echo "exit=$status"

grep -E \
  'Found and reported|Number of cells:|Chip area|sky130_fd_sc_hd__' \
  /tmp/picorv32-axi-sky130-synth.log \
  | tail -n 60

ls -lh /tmp/picorv32_axi_sky130.v
~~~

Critérios de sucesso:

1. `exit=0`;
2. `Found and reported 0 problems.`;
3. células com prefixo `sky130_fd_sc_hd__` no relatório e na netlist;
4. ausência de células internas não mapeadas na hierarquia final;
5. netlist criada em `/tmp`.

Não há restrição de clock nessa execução. Logo, S4 ensina o mapeamento tecnológico e
fornece uma estimativa de área de células, mas não demonstra fechamento de timing. A
netlist também ainda não possui placement, CTS, roteamento ou parasitas.

### 7.1 Resultado observado

~~~text
Chip area for top module '\picorv32_axi': 115922.428800
/tmp/picorv32_axi_sky130.v: 1.6 MB
errors=0
warnings=610
sky130_instances=12945
Found and reported 368 problems.
~~~

A estimativa corresponde a aproximadamente `0,1159 mm²` de área somada das células.
Ela não representa área de die ou core, pois não contém utilização, espaços, fios,
PDN, taps, fillers, CTS ou roteamento.

A busca na netlist não encontrou células internas `$_...`, e foram encontradas 12.945
instâncias com prefixo `sky130_fd_sc_hd__`. Entre os tipos mais frequentes estavam:

~~~text
2430 sky130_fd_sc_hd__dfxtp_1
1651 sky130_fd_sc_hd__nor2_1
1636 sky130_fd_sc_hd__nand2_1
1597 sky130_fd_sc_hd__o21ai_0
1255 sky130_fd_sc_hd__a21oi_1
 563 sky130_fd_sc_hd__mux4_2
 165 sky130_fd_sc_hd__lpflow_isobufsrc_1
~~~

### 7.2 Classificação inicial e cautela

A primeira chamada de `check` **não podia ser classificada como PASS**. `errors=0`
significava apenas que não apareceu uma linha com prefixo `ERROR:`. O comando
`check`, entretanto, encontrou 368 problemas. Yosys pode reportar problemas
estruturais como warnings e ainda encerrar o processo com código zero, portanto
`exit=0` e uma netlist existente não bastam como critério.

As 165 células `lpflow_isobufsrc_1` também mostram que o ABC recebeu a Liberty
completa e selecionou células especiais de isolamento de potência. Um fluxo físico
normal aplica uma lista de células excluídas (`dont_use`) antes do mapeamento.

O mapeamento direto fica preservado como experimento diagnóstico. Antes de atribuir a
causa dos 368 problemas, é necessário capturar as mensagens imediatamente anteriores
ao resumo do `check`.

### 7.3 Padrão dos 368 problemas

As mensagens capturadas são do tipo:

~~~text
Warning: Wire picorv32_pcpi_div.\pcpi_rd [...] is used but has no driver.
Warning: Wire picorv32_pcpi_mul.\pcpi_wait is used but has no driver.
Warning: Wire picorv32_pcpi_mul.\pcpi_wr is used but has no driver.
Warning: Wire picorv32_pcpi_mul.\pcpi_rd [...] is used but has no driver.
Found and reported 368 problems.
~~~

O RTL upstream realmente dirige esses sinais em blocos sequenciais. Além disso, a
mesma configuração passou na síntese genérica e na simulação pós-síntese. Portanto,
não há evidência de que os drivers estejam ausentes no RTL.

A hipótese a verificar é de contexto incompleto no Yosys: `dfflibmap` e `abc` usaram
a Liberty para selecionar células, mas a execução não fez `read_liberty -lib`. Sem as
definições de módulos e direções de pinos, o `check` pode não reconhecer as saídas das
células mapeadas como drivers.

Essa hipótese pode ser testada sem repetir o mapeamento: basta reler a netlist já
gerada depois de carregar a Liberty como biblioteca e executar `check` novamente.

~~~bash
LIB=/opt/pdks/sky130A/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
NL=/tmp/picorv32_axi_sky130.v

yosys -Q \
  -l /tmp/picorv32-axi-sky130-recheck.log \
  -p "read_liberty -lib -ignore_miss_func $LIB; read_verilog $NL; hierarchy -check -top picorv32_axi; check"

status=$?
echo "exit=$status"
grep -E 'ERROR:|Warning:|Found and reported' \
  /tmp/picorv32-axi-sky130-recheck.log \
  | tail -n 30
~~~

### 7.4 Resultado da releitura com a biblioteca carregada

~~~text
Imported 428 cell types from liberty file.
Successfully finished Verilog frontend.
Top module: picorv32_axi
Removed 0 unused modules.
Found and reported 0 problems.
CPU: user 0.71 s, system 0.07 s
Memória máxima: 162.70 MB
exit=0
~~~

A hipótese foi confirmada. Os 368 avisos eram um falso diagnóstico causado pela
ausência das definições Liberty na primeira chamada de `check`; eles não indicavam
drivers ausentes no RTL ou na netlist. Ao conhecer as direções dos pinos das 428
células, o Yosys reconheceu corretamente os drivers.

Classificação final de S4: **PASS didático de mapeamento tecnológico e verificação
estrutural com contexto Liberty**.

Essa classificação ainda não significa que a netlist esteja pronta para P&R. A
seleção das 165 células especiais `lpflow_isobufsrc_1` permanece como limitação
separada. Antes de refazer o mapeamento, deve-se localizar a lista oficial de células
excluídas fornecida pelo PDK ou pelo LibreLane, em vez de inventar uma lista apenas a
partir deste primeiro sintoma.

## 8. Collateral oficial de exclusão de células

Foram encontrados os arquivos específicos da biblioteca `sky130_fd_sc_hd`:

~~~text
/opt/pdks/sky130A/libs.tech/openlane/sky130_fd_sc_hd/no_synth.cells
/opt/pdks/sky130A/libs.tech/openlane/sky130_fd_sc_hd/drc_exclude.cells
~~~

| Arquivo | Linhas | Finalidade |
| --- | ---: | --- |
| `no_synth.cells` | 199 | células que não devem ser escolhidas pela síntese |
| `drc_exclude.cells` | 53 | células que devem ser evitadas por restrições físicas/DRC |

O conteúdo explica o resultado da S4:

- `lpflow_isobufsrc_1` aparece em `drc_exclude.cells`;
- `dfxtp_1`, `nor2_1`, `nand2_1`, `o21ai_1` e outras células frequentes da S4
  aparecem em `no_synth.cells`;
- portanto, não basta retirar somente a célula `lpflow` identificada visualmente;
- o próximo mapeamento deve aplicar as políticas completas fornecidas pelo PDK.

As outras listas encontradas (`hdll`, `hs`, `ls` e `ms`) pertencem a bibliotecas
diferentes e não devem ser misturadas com `sky130_fd_sc_hd`.

Os comandos Yosys `dfflibmap` e `abc` aceitam repetidamente a opção
`-dont_use <cell_name>`. Antes de gerar automaticamente essas opções a partir dos
arquivos, falta confirmar no `config.tcl` do PDK quais listas o fluxo oficial aplica
na síntese e quais reserva para P&R.

### 8.1 Conteúdo do `config.tcl` da biblioteca

O arquivo abaixo existe, possui 67 linhas e foi lido com sucesso:

~~~text
/opt/pdks/sky130A/libs.tech/openlane/sky130_fd_sc_hd/config.tcl
~~~

Ele confirma, entre outros dados:

- Liberty típica `sky130_fd_sc_hd__tt_025C_1v80.lib`;
- Liberty rápida `ff_n40C_1v95` e lenta `ss_100C_1v60`;
- mapas tecnológicos específicos para MUX2 e MUX4;
- célula de entrada assumida `inv_2`;
- buffer mínimo `buf_2`;
- células de tie high/low `conb_1`;
- buffers de CTS e parâmetros de placement;
- `MAX_TRANSITION_CONSTRAINT=0.75`;
- `MAX_FANOUT_CONSTRAINT=10`;
- `MAX_CAPACITANCE_CONSTRAINT=0.2`.

O arquivo não referencia diretamente `no_synth.cells`, `drc_exclude.cells`,
`SYNTH_EXCLUDED_CELL_FILE` ou `PNR_EXCLUDED_CELL_FILE`. Portanto, a associação dessas
listas é feita por uma camada comum do OpenLane/LibreLane ou por convenção de nomes,
e não pelo `config.tcl` específico da biblioteca.

Uma tentativa de importar `openlane` pelo `python3` padrão falhou com
`ModuleNotFoundError`. Isso não é uma falha do LibreLane: o CLI instalado usa um
ambiente isolado que não está no `sys.path` do Python comum. Em vez de depender de
detalhes internos dessa instalação, S5 entrega a configuração ao próprio LibreLane e
observa os arquivos e comandos efetivamente resolvidos por ele.

## 9. Configuração mínima do LibreLane

O arquivo `config.yaml` deste laboratório seleciona:

- top `picorv32_axi`;
- RTL upstream sem cópia ou modificação;
- os mesmos cinco parâmetros RV32IMC da simulação e da S2;
- clock `clk` com período de 50 ns (20 MHz);
- PDK `sky130A` e biblioteca `sky130_fd_sc_hd`.

Não foram definidos `DIE_AREA`, pin order ou parâmetros de P&R porque a execução S5
termina em `Yosys.Synthesis`. O limite de fanout também não foi sobrescrito:
o valor oficial `MAX_FANOUT_CONSTRAINT=10` continua vindo do PDK.

Os resultados serão gravados em `runs/picorv32-study`, que está ignorado pelo Git.
Será usada uma única tag de propósito geral para este estudo, em vez de uma tag por
subetapa.

## 10. Execução S5 — síntese oficial com LibreLane

S5 entregou o mesmo RTL e os mesmos cinco parâmetros funcionais de S2 ao fluxo
oficial. A execução foi limitada a `Yosys.Synthesis`; portanto, não realizou
floorplan, placement, CTS, roteamento, STA pós-layout, DRC ou LVS.

Na raiz de `mini-SoC`, dentro do UNIC-CASS:

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --to Yosys.Synthesis \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-librelane-synth-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

O propósito das opções é:

| Trecho | Função |
| --- | --- |
| `--run-tag picorv32-study` | reutiliza um único nome de execução para o laboratório |
| `--to Yosys.Synthesis` | encerra o fluxo imediatamente após a síntese tecnológica |
| `config.yaml` | define top, RTL, parâmetros, clock, PDK e biblioteca |
| `time -v` | mede tempo, memória, CPU, I/O e código de saída |
| `tee` | mostra o console e preserva uma cópia temporária do log |
| `set -o pipefail` | impede que um sucesso do `tee` esconda uma falha do LibreLane |

### 10.1 Resultado observado

~~~text
User time:                  22.70 s
System time:                 0.98 s
CPU:                          106%
Wall clock:                 22.27 s
Maximum resident set size: 109184 KiB (aprox. 106,6 MiB)
Swaps:                           0
Exit status:                     0
Tamanho total do run:          24 MiB
~~~

As métricas finais do estágio de síntese foram:

~~~text
design__lint_error__count:          0
design__lint_timing_construct__count: 0
design__lint_warning__count:      484
design__inferred_latch__count:      0
design__instance__count:        11253
design__instance__area:     138828.1472 um²
design__instance_unmapped__count:   0
synthesis__check_error__count:      0
~~~

O relatório `chk.rpt` confirma `Found and reported 0 problems.`. O relatório de
latches contém somente mensagens `No latch inferred`; o contador final de latches é
zero. A área equivale a aproximadamente `0,1388 mm²` de soma das áreas das células,
e ainda não é a área final do core ou do die.

### 10.2 Interpretação dos 484 avisos

O resumo `484 Lint warnings found` não equivale a 484 erros funcionais. A inspeção
do log do Verilator produziu:

| Categoria | Quantidade | Interpretação neste run |
| --- | ---: | --- |
| `TIMESCALEMOD` | 441 | modelos temporários das células não declaram `timescale`, enquanto o RTL declara |
| `BLKSEQ` | 21 | uso de atribuição bloqueante em lógica sequencial do RTL upstream |
| `UNUSEDSIGNAL` | 15 | sinais de depuração ou caminhos parametrizados não utilizados nesta configuração |
| `GENUNNAMED` | 7 | blocos `generate` upstream sem nome explícito |

Não apareceram erros de lint, construções temporais não sintetizáveis, latches ou
problemas no `check`. Os avisos continuam registrados para análise, mas não anulam o
PASS desta etapa de síntese.

### 10.3 Política de células confirmada

O `resolved.json` demonstra que o LibreLane resolveu automaticamente:

~~~text
SYNTH_EXCLUDED_CELL_FILE = .../sky130_fd_sc_hd/no_synth.cells
PNR_EXCLUDED_CELL_FILE   = .../sky130_fd_sc_hd/drc_exclude.cells
MAX_FANOUT_CONSTRAINT    = 10
CLOCK_PERIOD             = 50 ns
~~~

Também preservou os cinco valores de `SYNTH_PARAMETERS` do `config.yaml`. A netlist
final não contém `lpflow_isobufsrc_1` nem as variantes proibidas que dominaram o
mapeamento manual inadequado. O sufixo `_1`, isoladamente, não significa que uma
célula é proibida; por exemplo, `mux2_1` continua sendo uma escolha válida. Os tipos
mais frequentes incluem:

~~~text
2430 sky130_fd_sc_hd__dfxtp_2
1855 sky130_fd_sc_hd__mux2_1
 527 sky130_fd_sc_hd__a22o_2
 526 sky130_fd_sc_hd__nor2_2
 399 sky130_fd_sc_hd__or2_2
 386 sky130_fd_sc_hd__a21o_2
 381 sky130_fd_sc_hd__mux4_2
 379 sky130_fd_sc_hd__nand2_2
~~~

Isso responde à investigação iniciada em S4: as listas oficiais não precisavam ser
convertidas manualmente para opções do ABC. O próprio LibreLane as aplicou ao montar
a Liberty filtrada usada na síntese.

### 10.4 Comparação S4 manual × S5 oficial

| Métrica | S4 direta | S5 LibreLane | Leitura |
| --- | ---: | ---: | --- |
| instâncias SKY130 | 12.945 | 11.253 | S5 usa 1.692 células a menos |
| soma de áreas | 115.922,4288 um² | 138.828,1472 um² | S5 usa células permitidas e, em geral, mais fortes/maiores |
| `lpflow_isobufsrc_1` | 165 | 0 | célula especial excluída corretamente |
| células não mapeadas | 0 | 0 | ambos concluíram o mapeamento |
| `check` com Liberty carregada | 0 problemas | 0 problemas | integridade estrutural confirmada |

Menos instâncias não implica automaticamente menor área: a política do PDK retirou
células pequenas proibidas e o fluxo oficial escolheu majoritariamente variantes
com força `_2`. S5 possui cerca de 13,1% menos instâncias, mas aproximadamente 19,8%
mais área somada de células do que S4.

Classificação de S5: **PASS de síntese tecnológica oficial até
`Yosys.Synthesis`**. Ainda não é um PASS de timing ou implementação física.

### 10.5 Artefatos que comprovam a etapa

Dentro do run regenerável:

~~~text
runs/picorv32-study/
├── resolved.json
├── 01-verilator-lint/verilator-lint.log
├── 06-yosys-synthesis/reports/chk.rpt
├── 06-yosys-synthesis/reports/latch.rpt
├── 06-yosys-synthesis/reports/stat.rpt
├── final/metrics.json
└── final/nl/picorv32_axi.nl.v
~~~

Após S5, o diretório ocupava 24 MiB e estava ignorado pelo Git. A documentação
registra a prova concisa; a netlist e os logs podem ser regenerados com a mesma tag
quando necessário.

## 11. Execução S6 — STA pré-PnR

S6 reutilizou a tag geral `picorv32-study` com `--overwrite`, refez as etapas
anteriores e avançou até `OpenROAD.STAPrePNR`:

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.STAPrePNR \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-sta-prepnr-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

`--overwrite` exclui o conteúdo regenerável da tag existente antes de reconstruí-la.
Isso evita acumular uma pasta de run para cada estágio, mas significa que a evidência
concisa deve estar documentada antes da próxima extensão do fluxo.

### 11.1 Recursos e término

~~~text
User time:                  44.79 s
System time:                 1.25 s
CPU:                          157%
Wall clock:                 29.22 s
Maximum resident set size: 109156 KiB (aprox. 106,6 MiB)
Swaps:                           0
Exit status:                     0
Tamanho total do run:          96 MiB
~~~

O código zero prova que as ferramentas concluíram. Ele não prova, sozinho, que todas
as restrições foram satisfeitas; para isso é necessário ler `summary.rpt` e
`final/metrics.json`.

### 11.2 Setup e hold nos três cantos

| Canto | Setup worst slack | Violações setup | Hold worst slack | Violações hold |
| --- | ---: | ---: | ---: | ---: |
| `nom_tt_025C_1v80` | +27,9093 ns | 0 | +0,1201 ns | 0 |
| `nom_ss_100C_1v60` | +18,6088 ns | 0 | +0,4717 ns | 0 |
| `nom_ff_n40C_1v95` | +32,1034 ns | 0 | -0,004539 ns | 1 |

Todos os cantos atendem setup para o período de 50 ns. O canto rápido possui uma
violação de hold de aproximadamente 4,54 ps. O caminho curto é:

~~~text
_17564_/Q -> _17563_/D
picorv32_core.genblk1.genblk1.pcpi_mul.pcpi_wait
~~~

Ele liga diretamente dois flip-flops `sky130_fd_sc_hd__dfxtp_2` no multiplicador.
Nesta etapa o clock ainda é ideal, não existe CTS e não houve reparo físico de hold.
Portanto, a violação é um item para o fluxo corrigir e reavaliar depois de placement
e CTS; ela não deve ser escondida nem tratada como fechamento de timing.

### 11.3 Violações elétricas pré-PnR

| Canto | Max slew | Max fanout | Max capacitance |
| --- | ---: | ---: | ---: |
| `nom_tt_025C_1v80` | 5.191 | 285 | 23 |
| `nom_ss_100C_1v60` | 7.114 | 285 | 50 |
| `nom_ff_n40C_1v95` | 4.438 | 285 | 19 |

O limite de fanout é 10. Os maiores fanouts observados foram 472, 364, 346 e 330;
`resetn` possui fanout 230. A lista também contém sinais funcionais internos, como
bits de `decoded_rs1` e caminhos do multiplicador. Portanto, não se trata somente da
rede de clock ou do reset.

Esses números são grandes porque o relatório foi produzido antes de placement,
bufferização/reparo de design, CTS e roteamento. O valor
`MAX_FANOUT_CONSTRAINT=10` define o limite usado para diagnosticar as redes; ele não
garante que a netlist recém-sintetizada já esteja reparada. As etapas físicas devem
inserir/redimensionar buffers e os relatórios posteriores mostrarão se as contagens
diminuíram.

### 11.4 Limitação do SDC genérico

O run terminou com dois avisos:

~~~text
'PNR_SDC_FILE' is not defined. Using generic fallback SDC for OpenROAD PnR steps.
'SIGNOFF_SDC_FILE' is not defined. Using generic fallback SDC for OpenROAD PnR steps.
~~~

O arquivo genérico resolveu, entre outros valores:

~~~text
CLOCK_PERIOD=50 ns
CLOCK_UNCERTAINTY_CONSTRAINT=0.25 ns
CLOCK_TRANSITION_CONSTRAINT=0.15 ns
IO_DELAY_CONSTRAINT=20% do período = 10 ns
~~~

Assim, os números são úteis como diagnóstico inicial, mas ainda dependem de uma
hipótese genérica de 20% do período, ou 10 ns, para o ambiente externo. Antes do
floorplan, o laboratório deve criar um `constraints.sdc` explícito para as portas
AXI, PCPI, IRQ, trace, `resetn` e `clk`, e referenciá-lo como `PNR_SDC_FILE` e
`SIGNOFF_SDC_FILE`.

Classificação de S6: **PASS de execução do STA pré-PnR, mas timing/elétrica ainda não
estão limpos**. Setup passa; resta uma violação de hold, milhares de violações de slew,
285 de fanout, até 50 de capacitância e a substituição do SDC genérico.

## 12. Execuções S7 e S8 — criação e validação do SDC explícito

Foi criado `constraints.sdc` e `config.yaml` passou a referenciá-lo em:

~~~yaml
PNR_SDC_FILE: dir::constraints.sdc
SIGNOFF_SDC_FILE: dir::constraints.sdc
~~~

Para isolar a variável em estudo, o arquivo preserva as hipóteses efetivas de S6:

| Restrição | Valor inicial |
| --- | ---: |
| período de `clk` | 50 ns |
| frequência correspondente | 20 MHz |
| incerteza de clock | 0,25 ns |
| transição de clock | 0,15 ns |
| atraso externo máximo de entrada | 10 ns |
| atraso externo máximo de saída | 10 ns |
| driver externo das entradas | `sky130_fd_sc_hd__inv_2/Y` |
| carga por saída | 0,033442 pF |
| max transition | 0,75 ns |
| max capacitance | 0,20 pF |
| max fanout | 10 |
| derating early/late | 0,95 / 1,05 |

As portas de entrada são listadas explicitamente: respostas AXI, respostas PCPI,
`irq` e `resetn`. Como o reset do PicoRV32 é verificado dentro de blocos
`always @(posedge clk)`, ele é síncrono e não foi escondido com `set_false_path`.
Todas as saídas recebem a mesma hipótese inicial de ambiente externo. O driver das
entradas e o derating de 5% também reproduzem o fallback, evitando atribuir ao novo
arquivo diferenças que seriam apenas mudanças simultâneas nas restrições.

S7 deve repetir exatamente o destino de S6, sobrescrevendo a tag geral. Os critérios
de comparação são:

1. ausência dos avisos sobre `PNR_SDC_FILE` e `SIGNOFF_SDC_FILE`;
2. código de saída zero;
3. métricas de setup/hold próximas às de S6;
4. mesmas ordens de grandeza para slew, fanout e capacitância;
5. nenhum aviso de porta inexistente no SDC.

### 12.1 Resultado de S7 — divergência encontrada

S7 concluiu com código zero e leu `constraints.sdc` nos três cantos. Os avisos sobre
SDC ausente desapareceram e nenhuma porta foi rejeitada. Recursos observados:

~~~text
User time:                  52.94 s
System time:                 1.41 s
CPU:                          172%
Wall clock:                 31.56 s
Maximum resident set size: 174516 KiB (aprox. 170,4 MiB)
Swaps:                           0
Exit status:                     0
Tamanho total do run:         105 MiB
~~~

Entretanto, o critério de métricas próximas falhou:

| Métrica geral | S6 fallback | S7 SDC inicial |
| --- | ---: | ---: |
| worst setup slack | +18,6088 ns | +8,5677 ns |
| worst hold slack | -0,004539 ns | -15,6529 ns |
| violações de hold | 1 | 7.127 |
| max slew | 7.114 | 9.545 |
| max fanout | 285 | 286 |
| max capacitance | 50 | 51 |

O caminho de pior hold revelou a causa:

~~~text
clock network delay (propagated)
clk fanout = 2430
clk slew   = 29,170555 ns
clk delay  = 21,727303 ns
~~~

S7 forçou `set_propagated_clock` antes de existir CTS. Desse modo, o STA tratou o
clock bruto, ligado diretamente a 2.430 flip-flops, como uma rede física pronta. O
próprio estágio informa `OPENLANE_SDC_IDEAL_CLOCKS=1`, que exige clock ideal nesse
ponto. As 7.127 violações são consequência da modelagem incorreta do clock em S7 e
não evidência de uma regressão no RTL.

Classificação de S7: **PASS de execução e leitura do SDC, FAIL no critério de
equivalência com o fallback**. O run cumpriu sua função de validação ao expor um erro
no arquivo antes do floorplan.

### 12.2 Correção preparada para S8

O final de `constraints.sdc` passou a obedecer à variável do estágio:

~~~tcl
if { [info exists ::env(OPENLANE_SDC_IDEAL_CLOCKS)] && \
     $::env(OPENLANE_SDC_IDEAL_CLOCKS) } {
  unset_propagated_clock [all_clocks]
} else {
  set_propagated_clock [all_clocks]
}
~~~

Assim, o STA pré-PnR usa clock ideal; depois do CTS, quando a árvore existir, o mesmo
SDC permite clock propagado. S8 deve repetir `OpenROAD.STAPrePNR` e recuperar métricas
próximas às de S6, mantendo ausentes os avisos de SDC genérico.

### 12.3 Resultado de S8 — SDC corrigido e validado

S8 repetiu o STA pré-PnR com a mesma tag geral, sobrescrevendo o run anterior. A
execução terminou normalmente:

~~~text
User time:                   43.67 s
System time:                  1.15 s
CPU:                           154%
Wall clock:                  28.94 s
Maximum resident set size: 109100 KiB (aprox. 106,5 MiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:          96 MiB
~~~

O `warning.log` contém apenas o resumo das 484 advertências de lint já conhecidas.
Os avisos de fallback para `PNR_SDC_FILE` e `SIGNOFF_SDC_FILE` desapareceram. Nos
três cantos, o relatório do OpenSTA registra:

~~~text
clock network delay (ideal)
~~~

Isso prova que a condição baseada em `OPENLANE_SDC_IDEAL_CLOCKS` selecionou o modelo
correto para a fase anterior ao CTS.

| Canto | Setup worst slack | Violações setup | Hold worst slack | Violações hold |
| --- | ---: | ---: | ---: | ---: |
| `nom_tt_025C_1v80` | +27,3218 ns | 0 | +0,1025 ns | 0 |
| `nom_ss_100C_1v60` | +17,5650 ns | 0 | +0,4390 ns | 0 |
| `nom_ff_n40C_1v95` | +31,7241 ns | 0 | -0,016057 ns | 1 |

As contagens elétricas voltaram exatamente às de S6: máximo de 7.114 violações de
slew, 285 de fanout e 50 de capacitância. A pequena diferença entre os slacks de S6
e S8 não altera a conclusão: setup passa nos três cantos e persiste uma única
violação curta de hold no canto rápido. Como S8 usa um arquivo explícito e S6 usava
um fallback gerado pela versão instalada do fluxo, não se exige identidade bit a
bit; exige-se a mesma modelagem e a mesma conclusão de engenharia.

Classificação de S8: **PASS da validação do SDC explícito**. O arquivo é lido, o
clock permanece ideal antes do CTS e a regressão artificial de S7 desapareceu. Isso
autoriza avançar ao floorplan, sem confundir esse resultado com fechamento de timing:
as violações elétricas e o hold ainda precisam ser tratados nas etapas físicas.

## 13. Execução S9 — floorplan

O `resolved.json` de S8 mostra os valores atualmente herdados do LibreLane:

~~~text
FP_SIZING          = relative
FP_CORE_UTIL       = 50%
FP_ASPECT_RATIO    = 1
DIE_AREA           = null
CORE_AREA          = null
BOTTOM/TOP_MARGIN  = 4 vezes a altura do site
LEFT/RIGHT_MARGIN  = 12 vezes a largura do site
~~~

Com `FP_SIZING=relative`, o fluxo calcula a área a partir das células sintetizadas,
da utilização-alvo de 50% e das margens. Portanto, não é necessário inventar agora
um `DIE_AREA` absoluto. Essa escolha é apropriada para o primeiro floorplan didático;
o tamanho obtido deverá ser registrado e avaliado antes de placement e roteamento.

S9 deve manter a tag única e avançar somente até `OpenROAD.Floorplan`:

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.Floorplan \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-floorplan-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

O objetivo de S9 é criar die, core, rows e tracks — ainda não colocar as células.
Depois da execução devem ser verificados `exit=0`, dimensões calculadas, utilização,
área disponível e ausência de sobreposição/erro de inicialização do floorplan.

### 13.1 Resultado de S9 — floorplan criado

S9 terminou com código zero, sem swap e sem erro no `error.log`:

~~~text
User time:                   45.15 s
System time:                  1.64 s
CPU:                           151%
Wall clock:                  30.84 s
Maximum resident set size: 160556 KiB (aprox. 156,8 MiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:         120 MiB
~~~

O OpenROAD calculou a geometria a partir da área de células e da utilização-alvo:

| Item | Resultado |
| --- | ---: |
| die | 537,97 × 548,69 µm |
| core | `(5,52; 10,88)` a `(532,22; 535,84)` µm |
| área do core | 276.496,432 µm² |
| área das células | 138.828 µm² |
| utilização efetiva | 50,21% |
| rows | 193 |
| sites | 220.985 |

Foram produzidos DEF e ODB, além das netlists e do SDC associados ao estado do
floorplan. As células ainda não foram posicionadas. O log interno contém apenas o
aviso de compatibilidade `NOWIREEXTENSIONATPIN`, vindo da leitura do LEF do PDK; ele
não impediu a criação da geometria e não apareceu como warning final do fluxo.

Classificação de S9: **PASS do floorplan inicial**. A utilização de 50% é aceitável
como ponto de partida didático, mas sua roteabilidade só poderá ser avaliada após
placement e roteamento. Se houver congestionamento, reduzir `FP_CORE_UTIL` será uma
hipótese controlada para um run posterior.

## 14. Execução S10 — tapcells, pinos e PDN

O próximo destino é `OpenROAD.GeneratePDN`. Ao alcançá-lo, o fluxo também executa as
etapas intermediárias necessárias, como conexões globais de alimentação e inserção
de tap/endcap. A inspeção posterior mostrou que a colocação de pinos não faz parte
deste trecho na versão instalada; ela ocorre ao avançar ao placement global.

Os valores herdados do PDK para a rede de alimentação são:

~~~text
alimentação lógica: VPWR / VGND
rails das células:  met1, largura 0,48 µm
straps verticais:   met4, largura 1,6 µm, pitch 153,6 µm
straps horizontais: met5, largura 1,6 µm, pitch 153,18 µm
PDN multilayer:     habilitada
core ring:          desabilitado
~~~

Comando de S10, mantendo e sobrescrevendo a tag única:

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.GeneratePDN \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-pdn-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Após S10 devem ser verificados continuidade de `VPWR`/`VGND`, violações da grade,
quantidade de tapcells/endcaps e utilização resultante. Uma PDN gerada sem erro
ainda não equivale a uma análise de IR drop com fontes reais.

### 14.1 Resultado de S10 — PDN conectada

S10 terminou com código zero e sem erro final:

~~~text
User time:                   49.41 s
System time:                  2.14 s
CPU:                           148%
Wall clock:                  34.74 s
Maximum resident set size: 180500 KiB (aprox. 176,3 MiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:         172 MiB
~~~

O estágio de tap/endcap inseriu:

| Célula física | Quantidade | Área adicionada |
| --- | ---: | ---: |
| endcaps `sky130_fd_sc_hd__decap_3` | 386 | 1.448,89 µm² |
| tapcells `sky130_fd_sc_hd__tapvpwrvgnd_1` | 3.900 | 4.879,68 µm² |

Essas células não implementam a função lógica do processador. Os endcaps fecham as
extremidades das linhas de células; os tapcells conectam poços/substrato às redes de
alimentação, ajudando a manter os corpos dos transistores em potenciais definidos.

Depois da inserção, a contagem de instâncias passou de 11.253 para 15.153, a área
total de 138.828 para 143.708 µm² e a utilização para 51,97%. O gerador da PDN
reportou:

~~~text
All shapes on net VPWR are connected.
All shapes on net VGND are connected.
design__power_grid_violation__count = 0
~~~

Os relatórios `VPWR-grid-errors.rpt` e `VGND-grid-errors.rpt` ficaram vazios. A
mensagem de zero novas conexões durante `GeneratePDN` não indica falha: as conexões
globais já tinham sido aplicadas pelo estágio anterior e a verificação final confirmou
a continuidade das formas metálicas.

Classificação de S10: **PASS da geração estrutural da PDN**. Isso comprova
conectividade geométrica de `VPWR`/`VGND`, mas não IR drop, electromigration ou
adequação das fontes de alimentação de um chip completo.

## 15. Execução S11 — pinos e placement global

O destino seguinte é `OpenROAD.GlobalPlacement`. Nesta versão ele alcança a
colocação automática dos pinos e distribui as células lógicas no core. O modo de
pinos é `matching`, sem `IO_PIN_ORDER_CFG`; portanto, o arranjo será provisório para
o laboratório. O placement está configurado como orientado à roteabilidade
(`PL_ROUTABILITY_DRIVEN=true`) e não orientado a timing
(`PL_TIMING_DRIVEN=false`).

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.GlobalPlacement \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-global-placement-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Depois de S11 devem ser inspecionados distribuição dos pinos, densidade, overflow,
congestionamento estimado, wirelength e redes de alto fanout. Placement global não
legaliza definitivamente cada célula; isso é responsabilidade do placement
detalhado posterior.

### 15.1 Resultado de S11 — placement global concluído com atenção à congestão

S11 terminou com código zero, sem swap e sem erro final:

~~~text
User time:                   57.66 s
System time:                  2.15 s
CPU:                           135%
Wall clock:                  44.20 s
Maximum resident set size: 296316 KiB (aprox. 289,4 MiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:         220 MiB
~~~

O placement de I/O distribuiu 384 pinos de sinal automaticamente:

| Borda | Pinos de sinal |
| --- | ---: |
| oeste | 6 |
| leste | 140 |
| sul | 129 |
| norte | 109 |

Somando `VPWR` e `VGND`, o DEF contém 386 pinos. Os sinais nas bordas norte/sul
usam `met2`, e os das bordas leste/oeste usam `met3`. Essa distribuição é uma saída
automática do laboratório, não um pinout aprovado para integração.

O placement final usou densidade-alvo de 0,619746 e terminou após 1.327 iterações:

~~~text
HPWL final                         = 339.565,5 µm
overflow final do Nesterov         = 0,0988
congestionamento ponderado final  = 1,0602
inflação artificial para rotas    = 8.588,13 µm² (+5,46%)
área final considerada            = 167.981,61 µm² (+6,82%)
~~~

O modo orientado à roteabilidade melhorou substancialmente o congestionamento, mas
terminou com a mensagem `could not reach target`. Portanto, S11 passou como etapa de
placement, porém a densidade de 50% do floorplan deve permanecer sob observação no
global/detailed routing. Ainda não há razão para redimensionar o die antes de tentar
as próximas etapas e obter uma medida mais forte.

O único warning novo foi:

~~~text
[GRT-0281] Net clk has a large fanout of 2431 terminals.
~~~

Isso é esperado antes do CTS: o clock bruto ainda alimenta os registradores sem uma
árvore de buffers. As 285 violações de fanout e os slacks presentes em
`final/metrics.json` continuam herdados do STA pré-PnR; S11 não executou uma nova
análise completa de timing.

Classificação de S11: **PASS do placement global, com risco de congestão a
monitorar**.

## 16. Execução S12 — reparos e placement detalhado

O destino seguinte é `OpenROAD.DetailedPlacement`. No caminho até ele, o fluxo
executará reparos pós-placement global, podendo inserir/redimensionar buffers para
slew, capacitância, fanout e portas de I/O. Em seguida, o placement detalhado
legaliza as células nas rows e remove sobreposições.

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.DetailedPlacement \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-detailed-placement-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Depois de S12 devem ser comparados o número de instâncias, buffers inseridos,
utilização, deslocamentos, legalidade do placement e warnings. Mesmo que S12 passe,
o fanout do clock só será tratado estruturalmente pelo CTS posterior.

### 16.1 Resultado de S12 — placement legal, timing ainda pré-CTS

S12 terminou com código zero, sem swap e sem erro final:

~~~text
User time:                   84.35 s
System time:                  2.98 s
CPU:                           122%
Wall clock:                  71.17 s
Maximum resident set size: 495680 KiB (aprox. 484,1 MiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:         272 MiB
~~~

O reparo pós-placement global executou:

| Operação | Resultado |
| --- | ---: |
| buffers nas entradas | 70 |
| buffers nas saídas | 268 |
| buffers internos | 1.837 em 350 redes |
| total classificado como timing-repair buffer | 2.175 |
| instâncias redimensionadas | 13 |
| tie cells inseridas | 10 |

A contagem lógica/física usada pelas métricas passou de 15.153 para 17.328
instâncias, a área de 143.708 para 164.054 µm² e a utilização de 51,97% para
59,33%. O relatório completo do OpenROAD conta ainda os 386 endcaps e chega a
17.714 objetos colocados.

O detailed placement terminou sem deslocamentos adicionais, pois o reparo anterior
já havia legalizado as novas células. A otimização de orientação espelhou 4.652
instâncias e reduziu o HPWL de 538.137,9 para 528.993,4 µm, sem erro de placement.

O warning `RSZ-0020` identifica duas redes flutuantes, `VPWR` e `VGND`, na visão
lógica do resizer. Elas não são sinais funcionais desconectados: a continuidade
física de ambas já havia sido comprovada pela verificação da PDN em S10. Os avisos
`STA-1140` indicam bibliotecas Liberty carregadas mais de uma vez e não impediram o
estágio.

#### Por que o hold aparece como -12,133 ns

Antes do reparo, `OpenROAD.STAMidPNR` executou no canto TT e o SDC selecionou clock
propagado, pois essa instância não definiu `OPENLANE_SDC_IDEAL_CLOCKS`. Como o CTS
ainda não existe, o OpenSTA propagou o clock diretamente pelos 2.430 sinks:

~~~text
clock fanout              = 2430
clock input slew          = aproximadamente 27,25 ns
clock network delay       = aproximadamente 19,97 ns
worst hold slack          = -12,133 ns
hold violations           = 2.398
reg-to-reg hold violations = 162
worst setup slack         = +15,388 ns
setup violations          = 0
~~~

Os piores caminhos são entradas AXI/IRQ até registradores: o dado usa a hipótese de
10 ns de input delay enquanto o clock bruto chega perto de 20 ns. Portanto, esse
hold é um artefato da rede pré-CTS, não uma regressão funcional nem um resultado de
timing fechado. As métricas finais de S12 vêm desse STA anterior aos reparos; o
destino `DetailedPlacement` não executa uma nova STA depois das inserções.

Classificação de S12: **PASS dos reparos e da legalização física; timing pré-CTS não
qualificado**. A utilização de 59,33% e o congestionamento observado em S11 também
devem continuar sob acompanhamento.

## 17. Execução S13 — Clock Tree Synthesis

O destino seguinte é `OpenROAD.CTS`. O CTS substitui a ligação única de `clk` por uma
árvore balanceada de buffers, buscando controlar slew, capacitância e diferença de
chegada do clock aos registradores. O PDK fornece:

~~~text
buffer raiz: sky130_fd_sc_hd__clkbuf_16
buffers da árvore: clkbuf_8, clkbuf_4 e clkbuf_2
sink clustering: habilitado
non-default routing rule: half
~~~

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.CTS \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-cts-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Depois de S13 devem ser verificados quantidade e níveis de buffers de clock, sinks,
latência, skew, slew, utilização e legalização. CTS concluído ainda não prova timing
fechado; a análise e os reparos pós-CTS serão um estágio separado.

### 17.1 Resultado de S13 — árvore de clock construída

S13 terminou com código zero, sem swap e sem erro final:

~~~text
User time:                  102.07 s
System time:                  5.58 s
CPU:                           117%
Wall clock:                  91.61 s
Maximum resident set size: 495628 KiB (aprox. 484,0 MiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:         290 MiB
~~~

O TritonCTS encontrou uma rede de clock e construiu a árvore:

| Métrica CTS | Resultado |
| --- | ---: |
| sinks funcionais originais | 2.430 |
| sinks após clustering | 249 |
| buffers da árvore inseridos | 286 |
| clock subnets | 286 |
| leaf buffers | 249 |
| buffers por caminho | 4 mínimo / 4 máximo |
| nível máximo da árvore | 5 |
| cargas artificiais para balanceamento | 127 |
| sinks contabilizados com cargas artificiais | 2.557 |

Os 286 buffers estruturais foram 253 `sky130_fd_sc_hd__clkbuf_8` e 33
`sky130_fd_sc_hd__clkbuf_16`. Com as 127 cargas artificiais, o banco de dados passou
a conter 377 clock buffers e 36 clock inverters, ou 413 novas células relacionadas
ao clock. O fanout das ramificações ficou principalmente entre 6 e 12, substituindo
a ligação única de fanout 2.430 observada antes do CTS.

Após inserir a árvore, o fluxo conectou 1.652 pinos de alimentação das novas células
sem conflitos e legalizou novamente o placement:

~~~text
deslocamento total       = 5.019,9 µm
deslocamento médio       = 0,3 µm
deslocamento máximo      = 22,0 µm
HPWL após espelhamento   = 554.297,2 µm
violações de placement   = 0
~~~

A área passou para 171.142 µm² e a utilização para 61,37%. Esse valor ainda permitiu
legalizar a árvore, mas deixa menos espaço para buffers de hold e setup no reparo
pós-CTS; deve ser acompanhado antes de decidir se o floorplan precisa ser ampliado.

Os seis warnings novos são repetições de `STA-1140` sobre bibliotecas Liberty já
carregadas. Não houve erro do CTS. As métricas de setup, hold e skew ainda presentes
em `final/metrics.json` são herdadas do STA de S12: o destino `OpenROAD.CTS` não
executou STA após construir a árvore. Portanto, elas não devem ser usadas para
avaliar o CTS.

Classificação de S13: **PASS estrutural do CTS; timing pós-CTS ainda não avaliado**.

## 18. Execução S14 — STA e reparos pós-CTS

O destino `OpenROAD.STAMidPNR-2` executa a análise com a árvore real, os reparos de
timing pós-CTS e uma nova STA. Agora o clock propagado no `constraints.sdc` passa a
ser apropriado porque existem buffers e sub-redes físicas de clock.

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.STAMidPNR-2 \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-postcts-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Depois de S14 devem ser comparados setup, hold, slew, capacitância e fanout antes e
depois dos reparos, além de buffers inseridos e nova utilização. Esta instância de
STA normalmente usa o canto TT; os demais cantos continuarão dependendo das análises
multi-corner posteriores do fluxo.

### 18.1 Resultado de S14 — timing TT limpo, densidade elevada

S14 terminou com código zero, sem swap e sem erro final:

~~~text
User time:                  224.46 s
System time:                  7.34 s
CPU:                           111%
Wall clock:                 207.72 s
Maximum resident set size: 663684 KiB (aprox. 648,1 MiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:         365 MiB
~~~

A primeira STA pós-CTS, no canto TT, já mostrou a diferença entre a árvore real e o
clock bruto observado em S12:

| Métrica TT | Antes do reparo | Depois do reparo |
| --- | ---: | ---: |
| setup worst slack | +30,4621 ns | +30,5309 ns |
| violações de setup | 0 | 0 |
| hold worst slack | +0,097078 ns | +0,295394 ns |
| violações de hold | 0 | 0 |
| TNS setup/hold | 0 / 0 | 0 / 0 |
| max slew | 0 | 0 |
| max capacitance | 0 | 0 |
| max fanout | 70 | 70 |

O skew reportado em TT foi -0,451097 ns para hold e +0,337636 ns para setup. Esses
valores são agora derivados da árvore propagada, embora ainda usem parasitas
estimados, pois o roteamento não foi executado.

O comando de reparo não encontrou violação de setup. Para hold, porém, o fluxo exige
uma margem adicional de 0,1 ns. Por isso a mensagem `Found 2139 endpoints with hold
violations` refere-se à meta preventiva de margem, não ao limite funcional de zero:
o pior slack normal antes do reparo já era +0,097078 ns. Para aumentar essa reserva,
foram inseridos 2.248 buffers de hold.

Depois do reparo:

~~~text
instâncias totais       = 20.375
área                    = 193.643 µm²
utilização std-cell     = 69,51%
deslocamento total      = 27.902 µm
deslocamento médio      = 1,4 µm
deslocamento máximo     = 49,9 µm
~~~

As 70 violações restantes são folhas da árvore com fanout 11 ou 12 diante do limite
global 10. Não existem violações de slew ou capacitância nessas folhas, e o CTS havia
escolhido deliberadamente essa distribuição; o reparo de timing não reestrutura a
árvore de clock para eliminar esse relatório.

A utilização de 69,51% é alta em comparação ao floorplan inicial de 50%. Ela surgiu
principalmente porque os reparos adicionaram 4.423 timing-repair buffers no total
(2.175 antes do CTS e 2.248 depois). Isso não invalida S14, mas aumenta o risco de
congestionamento. Em vez de alterar o die sem uma medida de roteamento, S15 será usado
como diagnóstico: se o global routing não conseguir eliminar overflow, a hipótese
seguinte será repetir o fluxo com `FP_CORE_UTIL` menor.

Classificação de S14: **PASS de setup/hold, slew e capacitância no canto TT; fanout e
roteabilidade pendentes**. Os cantos SS e FF ainda não foram reavaliados pós-CTS.

## 19. Execução S15 — roteamento global

`OpenROAD.GlobalRouting` estima e atribui caminhos pelas camadas metálicas sem criar
a geometria detalhada de cada segmento/via. Ele mede demanda versus capacidade por
região e é a primeira evidência forte para decidir se o core de 69,51% está apertado
demais.

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.GlobalRouting \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-global-routing-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Após S15 devem ser verificados overflow total e por camada, congestionamento,
wirelength estimado, vias, reparos adicionais, antena preliminar e utilização. Se o
estágio falhar por congestionamento, não se deve mascarar o problema com
`GRT_ALLOW_CONGESTION`; o primeiro ajuste será ampliar o core por meio de uma
utilização inicial menor.

### 19.1 Resultado de S15 — roteamento global sem overflow

S15 terminou com código zero, sem swap e sem warning novo do estágio:

~~~text
User time:                  177.72 s
System time:                  5.43 s
CPU:                           109%
Wall clock:                 167.72 s
Maximum resident set size: 664212 KiB (aprox. 648,6 MiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:         394 MiB
~~~

O FastRoute precisou de quatro iterações adicionais para remover overflow e terminou
com os seguintes valores:

| Camada | Direção | Recursos disponíveis | Demanda | Uso | Overflow |
| --- | --- | ---: | ---: | ---: | ---: |
| `met1` | horizontal | 53.431 | 32.896 | 61,57% | 0 |
| `met2` | vertical | 58.992 | 39.999 | 67,80% | 0 |
| `met3` | horizontal | 41.586 | 11.840 | 28,47% | 0 |
| `met4` | vertical | 26.609 | 11.241 | 42,25% | 0 |
| `met5` | horizontal | 5.928 | 207 | 3,49% | 0 |
| total | — | 186.546 | 96.183 | 51,56% | 0 |

Outras métricas do estágio:

~~~text
redes roteadas globalmente = 16.033
redes de clock             = 287
wirelength global          = 961.107 µm
vias estimadas             = 126.226
blockages considerados     = 40.490
~~~

Não foram adicionadas células nem alterada a utilização de 69,51%. O valor
`route__wirelength__estimated` acumulado no `final/metrics.json` pertence à
legalização anterior; para este estágio, as métricas autoritativas são
`global_route__wirelength=961107` e `global_route__vias=126226` do relatório próprio.

O overflow zero mostra que a área atual possui capacidade global suficiente apesar
da densidade elevada. Portanto, não há evidência para ampliar o floorplan agora. Isso
ainda não garante DRC: o global router produz guides abstratos, enquanto o detailed
router precisa escolher trilhas, segmentos e vias exatos.

Classificação de S15: **PASS do roteamento global; geometria detalhada e DRC
pendentes**.

## 20. Execução S16 — roteamento detalhado

`OpenROAD.DetailedRouting` converte os guides globais em fios e vias reais nas
trilhas do PDK. No caminho até esse destino, o fluxo pode executar reparos adicionais
baseados em roteamento e tratamento preliminar de antena. Esta tende a ser uma das
etapas mais pesadas do fluxo.

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  --to OpenROAD.DetailedRouting \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-detailed-routing-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Depois de S16 devem ser verificados DRC do router, shorts, espaçamento, vias,
wirelength real, redes não roteadas, antena e eventuais diodos inseridos. Um
`exit=0` sem ler esses relatórios não basta para afirmar que o layout está limpo.

### 20.1 Resultado de S16 — geometria roteada e antena reparada

S16 terminou com código zero e sem swap. Foi a etapa mais pesada do laboratório até
este ponto:

~~~text
User time:                 3804,51 s
System time:                 13,06 s
CPU:                           318%
Wall clock:                  1198,39 s (19 min 58,39 s)
Maximum resident set size: 1643808 KiB (aprox. 1,57 GiB)
Swaps:                            0
Exit status:                      0
Tamanho total do run:         576 MiB
~~~

O `detailed_route` partiu de milhares de conflitos provisórios e os eliminou por
iterações. Esses valores intermediários não são falhas finais: o resultado que deve
ser usado é o último relatório de cada rodada. Como a colocação de diodos modifica a
geometria, o roteador foi chamado novamente após cada reparo de antena:

| Rodada | Resultado DRC da rodada | Wirelength | Vias | Antena após rotear |
| --- | ---: | ---: | ---: | ---: |
| inicial | 0 | 702.261 µm | 128.667 | 32 redes / 34 pinos |
| após reparo 1 | 0 | 702.451 µm | 128.929 | 3 redes / 3 pinos |
| após reparo 2 | 0 | 702.465 µm | 128.964 | 0 redes / 0 pinos |

Antes do detalhamento, o checker do roteamento global havia encontrado 94 redes e
106 pinos com antena. O reparo global usou jumpers e inseriu 47 diodos. Já durante o
roteamento detalhado, a primeira iteração inseriu 58 diodos e a segunda inseriu mais
5. O layout final contém, portanto, 110 células de antena:

~~~text
route__drc_errors          = 0
antenna__violating__nets   = 0
antenna__violating__pins   = 0
antenna cells              = 110
route__wirelength          = 702465 µm
route__vias                = 128964
instance count             = 20485
std-cell utilization       = 69,6102%
power-grid violations      = 0
~~~

Os quatro arquivos `.drc` — um para cada uma das três rodadas e o resultado
consolidado — ficaram vazios. Isso confirma **zero DRC segundo o detailed router do
OpenROAD**. Ainda não é o DRC de signoff.

Dois grupos de avisos precisam permanecer explícitos:

- `GRT-0243 Unable to repair antennas on net with diodes` ocorreu numa tentativa
  intermediária. Jumpers, novos diodos e as rodadas posteriores levaram o resultado
  final a zero redes e zero pinos violadores;
- `DRT-0349 LEF58_ENCLOSURE with no CUTCLASS is not supported` foi emitido para
  `mcon`, `via`, `via2`, `via3` e `via4`. Algumas regras LEF58 foram ignoradas pelo
  roteador; por isso Magic e KLayout ainda precisam verificar o GDS de forma
  independente.

As métricas de timing ainda são as do estágio 43, anterior ao detailed routing e à
extração de parasitas. Em TT elas mostram setup `+30,2073 ns`, hold `+0,306616 ns`,
zero violações de setup/hold e capacitância, mas 22 violações de slew e 71 de
fanout. Elas não devem ser apresentadas como STA pós-layout.

Classificação de S16: **PASS do roteamento detalhado e do checker de antena interno;
STA pós-RCX, GDSII, DRC independente e LVS pendentes**.

## 21. Execução S17 — conclusão do fluxo a partir do estado salvo

O run existente já contém um `state_out.json` válido de S16. O LibreLane permite
retomar um fluxo sequencial com `--from`, carregando o estado mais recente da mesma
tag. Assim, S17 deve omitir `--overwrite`: ele começa em `OpenROAD.FillInsertion` e
executa somente o restante do fluxo, sem repetir síntese, placement, CTS ou routing.

~~~bash
LL=/home/designer/shared/bin/librelane-local

set -o pipefail
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --from OpenROAD.FillInsertion \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-signoff-console.log

status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Este comando deve executar preenchimento físico, extração RCX/SPEF, STA pós-layout
multicorner, geração de GDSII e as verificações finais habilitadas pelo fluxo Classic,
incluindo Magic, KLayout e Netgen. Como não há `--to`, o destino é o fim do fluxo.

Depois de S17, não basta observar `Flow complete`. Devem ser conferidos:

1. slacks, TNS e contagens de setup/hold em todos os cantos;
2. violações de slew, capacitância e fanout pós-extração;
3. DRC do Magic e do KLayout;
4. XOR entre os stream-outs, quando habilitado;
5. LVS do Netgen e a mensagem `Circuits match uniquely`;
6. arquivos finais DEF, GDS, LEF, netlists, SPEF/SPICE, SDC e métricas;
7. tamanho final do único run antes de decidir o que preservar como evidência.

### 21.1 Resultado de S17 — GDSII e verificações finais concluídos

S17 retomou corretamente o run no estágio 45, sem repetir S1–S16, e completou o
fluxo no estágio 69. O custo da continuação foi:

~~~text
User time:                  410,89 s
System time:                 24,63 s
CPU:                           146%
Wall clock:                   296,94 s (4 min 56,94 s)
Maximum resident set size: 1171632 KiB (aprox. 1,12 GiB)
Swaps:                            0
Exit status:                      0
Tamanho final do run:         1,4 GiB
~~~

Isso confirma que `--from OpenROAD.FillInsertion` reaproveitou o snapshot de S16.
O run único agora contém S1–S69, em vez de uma coleção de tags independentes.

#### Resultado geométrico e de conectividade

| Verificação | Resultado | Interpretação |
| --- | ---: | --- |
| DRC do detailed router | 0 | geometria aceita pelo OpenROAD |
| antena | 0 redes / 0 pinos | 110 diodos presentes no layout |
| XOR Magic × KLayout | 0 | os dois stream-outs representam a mesma geometria |
| Magic DRC | 0 | regras verificadas pelo Magic passaram |
| KLayout DRC | 0 | regras verificadas pelo KLayout passaram |
| LVS Netgen | 0 | layout extraído corresponde à netlist entregue ao LVS |
| grade de alimentação | 0 violações | VPWR e VGND permaneceram conectados |

O relatório do Netgen termina explicitamente com:

~~~text
Cell pin lists are equivalent.
Device classes picorv32_axi and picorv32_axi are equivalent.
Final result: Circuits match uniquely.
~~~

O preenchimento físico elevou a contagem total de 20.485 para 34.694 instâncias.
Isso não significa crescimento equivalente da lógica: existem 14.595 fill cells, que
ocupam vazios das linhas para continuidade de poços e camadas. A lógica continua com
20.099 standard cells e 69,6102% de utilização funcional.

#### STA pós-RCX multicorner

O estágio 47 extraiu três arquivos SPEF (`min`, `nom` e `max`). O estágio 48 combinou
esses parasitas com TT, SS e FF, produzindo nove análises:

| Canto | Setup WS | Hold WS | Setup/Hold | Slew | Cap | Fanout |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `nom_tt_025C_1v80` | +28,4745 ns | +0,3040 ns | 0 / 0 | 1.224 | 0 | 75 |
| `nom_ss_100C_1v60` | +17,5098 ns | +0,8529 ns | 0 / 0 | 5.510 | 40 | 75 |
| `nom_ff_n40C_1v95` | +32,5969 ns | +0,1092 ns | 0 / 0 | 281 | 0 | 75 |
| `min_tt_025C_1v80` | +28,9104 ns | +0,3019 ns | 0 / 0 | 852 | 0 | 75 |
| `min_ss_100C_1v60` | +18,1759 ns | +0,8488 ns | 0 / 0 | 4.740 | 27 | 75 |
| `min_ff_n40C_1v95` | +32,9005 ns | +0,1075 ns | 0 / 0 | 167 | 0 | 75 |
| `max_tt_025C_1v80` | +28,0238 ns | +0,3070 ns | 0 / 0 | 1.577 | 0 | 75 |
| `max_ss_100C_1v60` | +16,8906 ns | +0,8585 ns | 0 / 0 | 6.253 | 61 | 75 |
| `max_ff_n40C_1v95` | +32,2941 ns | +0,1111 ns | 0 / 0 | 397 | 0 | 75 |

Para a meta didática de 20 MHz, setup e hold passaram nos nove cantos, ambos com TNS
zero. O pior setup foi `+16,8906 ns` em `max_ss`; o pior hold foi `+0,1075 ns` em
`min_ff`. Isso não encerra timing porque as design-rule constraints elétricas também
fazem parte da implementação:

- slew viola o limite de 0,75 ns nos nove cantos, chegando a 6.253 violações em
  `max_ss`;
- capacitância viola o limite de 0,20 pF nos três cantos SS, chegando a 61 em
  `max_ss`;
- fanout excede o limite 10 em 75 redes em todos os cantos.

#### Limitações que permanecem abertas

- o aviso de IR drop informa que `VSRC_LOC_FILES` não foi definido. Os valores
  calculados (`0,258 mV` no pior caso) não devem ser usados como validação de
  alimentação de um chip;
- 35 entradas não possuem informação de gate de antena e 10 saídas não possuem
  informação de difusão no abstract do bloco;
- `Yosys.EQY` estava desabilitado. LVS comprova layout contra netlist, não equivalência
  formal entre RTL e netlist sintetizada;
- a potência estimada de aproximadamente 8,37 mW depende da atividade assumida pelo
  fluxo e não substitui uma análise com estímulos representativos;
- passar DRC/LVS não corrige automaticamente slew, capacitância ou fanout.

Classificação final: **PASS didático do fluxo RTL até GDSII e das verificações
geométricas/conectividade; não é signoff elétrico e não altera a prioridade oficial
Croc/CVE2 do projeto CHIPUS**.

## 22. Inspeção visual opcional — abrir o GDSII

Para uma evidência visual, abra o GDS final no KLayout e
confira contorno, pinos, linhas de células, malha de alimentação e densidade de
roteamento:

~~~bash
klayout \
  experiments/picorv32-learning/runs/picorv32-study/final/gds/picorv32_axi.gds
~~~

Essa inspeção produz evidência para apresentação, mas não substitui os resultados
automatizados de DRC, XOR e LVS registrados acima.

## 23. Como repetir o fluxo sem multiplicar runs

Use esta seção somente quando for necessário regenerar o experimento. A execução
completa consome cerca de 1,4 GiB em disco e pode levar vários minutos. Na raiz de
`mini-SoC`, dentro do UNIC-CASS:

~~~bash
# Executável local que entra no ambiente correto do LibreLane.
LL=/home/designer/shared/bin/librelane-local

# Faz a falha do LibreLane atravessar o pipe usado por tee.
set -o pipefail

# --overwrite substitui somente a tag picorv32-study.
# Sem --to, o fluxo segue até o último estágio habilitado.
/usr/bin/time -v "$LL" \
  --run-tag picorv32-study \
  --overwrite \
  experiments/picorv32-learning/config.yaml \
  2>&1 | tee /tmp/picorv32-full-console.log

# PIPESTATUS[0] é o código do LibreLane, não o código do tee.
status=${PIPESTATUS[0]}
echo "exit=$status"
~~~

Anatomia do comando:

| Trecho | Como interpretar |
| --- | --- |
| `LL=...` | guarda o caminho do launcher sem alterar o sistema |
| `/usr/bin/time -v` | mede recursos do processo executado em seguida |
| `--run-tag picorv32-study` | concentra os resultados em uma única pasta |
| `--overwrite` | apaga e recria essa tag; não usar ao retomar um snapshot |
| ausência de `--to` | solicita todos os estágios até o fim do fluxo |
| `config.yaml` | fornece RTL, top, parâmetros, clock, PDK e biblioteca |
| `2>&1` | une mensagens normais e erros no mesmo fluxo de texto |
| `tee` | mostra o log e salva uma cópia temporária |
| `PIPESTATUS[0]` | recupera o término real do primeiro comando do pipe |

Para estudar só um marco, acrescente por exemplo `--to OpenROAD.CTS`. Como o fluxo
sequencial reconstrói os estágios anteriores, use a mesma tag e `--overwrite`, como
nas etapas S6–S16. Para continuar um run interrompido a partir de um estado já salvo,
use `--from <etapa>` **sem** `--overwrite`, como em S17.

Não retome um snapshot depois de alterar RTL, parâmetros, SDC ou configuração física.
Nesse caso, o estado anterior ficou incompatível e o correto é iniciar uma execução
limpa com `--overwrite`.

## 24. Como conferir o resultado sem rerodar

O bloco abaixo apenas lê os arquivos existentes. Ele não executa síntese nem P&R:

~~~bash
RUN_DIR=experiments/picorv32-learning/runs/picorv32-study

# Resumo de STA pós-layout nos nove cantos.
sed -n '1,220p' "$RUN_DIR/48-openroad-stapostpnr/summary.rpt"

# Contagens dos verificadores físicos independentes.
cat "$RUN_DIR/57-magic-drc/reports/drc.magic.rpt"
cat "$RUN_DIR/58-klayout-drc/reports/drc.klayout.json"

# A linha final deve informar que os circuitos correspondem unicamente.
tail -n 30 "$RUN_DIR/63-netgen-lvs/netgen-lvs.log"

# Lista dos produtos entregues e espaço consumido pelo run.
find "$RUN_DIR/final" -maxdepth 2 -type f | sort
du -sh "$RUN_DIR"
~~~

Mapa dos artefatos finais:

| Caminho sob `final/` | Uso principal |
| --- | --- |
| `gds/picorv32_axi.gds` | layout final para fabricação/verificação |
| `klayout_gds/*.gds` e `mag_gds/*.gds` | stream-outs usados no XOR |
| `def/*.def` | geometria física editável pelo fluxo digital |
| `lef/*.lef` | abstract físico para integrar o bloco em nível superior |
| `odb/*.odb` | banco de dados do OpenROAD |
| `nl/*.nl.v` | netlist lógica sintetizada |
| `pnl/*.pnl.v` | netlist física com células inseridas pelo P&R |
| `sdc/*.sdc` | restrições finais de timing |
| `spef/*/*.spef` | parasitas extraídos para STA |
| `sdf/*/*.sdf` | atrasos anotáveis em simulação gate-level |
| `spice/*.spice` | netlist extraída usada no caminho de LVS |
| `metrics.json` e `metrics.csv` | métricas consolidadas e automatizáveis |
| `render/*.png` | imagem rápida; não substitui inspeção do GDS |

## 25. Preservação e limpeza

O diretório `runs/` é regenerável e está ignorado pelo Git. A evidência portátil é
este documento, acompanhado do `config.yaml`, do `constraints.sdc` e do RTL didático.
Antes de remover o run local, confirme que os números necessários foram registrados e
que qualquer captura desejada foi salva fora de `runs/`.

Este experimento termina como **SMOKE-PASS didático de RTL até GDSII**, com
geometria e conectividade aprovadas. As violações elétricas documentadas impedem a
classificação de signoff, e o resultado não transforma o PicoRV32 em candidato
oficial do CHIPUS.
