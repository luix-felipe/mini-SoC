# Arquitetura e plano de integração do CHIPUS Mini-SoC

## Arquitetura integrada — 2026-12-21

O topo `picorv32_system` integra o PicoRV32, o decodificador de endereços,
memória unificada de 4 KiB, `tohost` e o periférico SAR ADC. Com `USE_ADC`,
o processador utiliza a IRQ 4 latched e o vetor de interrupção em `0x10`.

| Faixa/endereço | Destino e acesso |
| --- | --- |
| `0x00000000–0x00000FFF` | RAM, código e dados, reset PC=0 e pilha no limite superior |
| `0x10000000` | `tohost`, leitura/escrita de resultado de teste |
| `0x20000000` | SOC.START, escrita |
| `0x20000004` | EOC.DONE, leitura |
| `0x20000008` | DOUT.RESULT[9:0], leitura |
| `0x2000000C–0x2000000F` | Reservado, erros locais do regbank |

O `adc_bus_adapter` converte a interface nativa para CPUIF e reserva um ciclo
entre transações. `adc_controller` aceita SOC quando o conversor está livre,
limpa EOC e captura a conclusão no próprio regbank. O trecho da IRQ conduz
o pulso de captura ao bit 4 do PicoRV32. O modelo SAR é selecionado durante
simulação com `ADC_BEHAVIORAL_MODEL`.

O clock comum de 1 MHz e o reset ativo baixo foram usados na aplicação
integrada. A simulação utiliza a memória comportamental com preload do HEX.
Na síntese, `USE_SRAM_WRAPPER` preserva o wrapper e as declarações
`simple_memory` e `sar_10b` como blackboxes. O mapeamento SKY130 HD produziu
7.069 células digitais e área de 92.477,4432 µm², com zero problemas estruturais.

O firmware de média móvel processou oito amostras e calculou cinco médias
corretas. A maior latência observada de processamento foi de 517 ciclos.
Ficam para trabalhos futuros o período de amostragem especificado, a
otimização de desempenho e clocks, a substituição das blackboxes pelas
vistas físicas, o mecanismo de boot no chip, STA e implementação física.

Consultar [comandos](commands.md), [regbank](adc-regbank.md),
[evidências](evidence/system/README.md) e [síntese](../flow/README.md).
As próximas seções registram as decisões e propostas de etapas anteriores.

## Histórico de decisões e qualificação

> **Registro de 2026-12-12:** o [banco de registradores do ADC](adc-regbank.md)
> foi gerado a partir de SystemRDL e passou no teste isolado no Verilator. O
> modelo digital do ADC e seu capturador passaram no teste anterior. A janela
> global, o adaptador do barramento e a conexão do banco ao topo estão pendentes.

> **Registro de 2026-11-30:** integração pausada para repasse ao novo orientador.
> Além da memória, foram demonstrados três pontos do SAR no Ngspice
> (−0,9 / 0 / +0,9 V → 255 / 511 / 768, valid alto em 23,4 us) e o capturador
> digital isolado no host/WSL e Docker (PASS, exit=0, 9 us).
> Ver [testes do ADC](adc-tests.md) e [referências](references.md).
> O topo ainda não integra ADC; o regbank/RDL e o mapa de acesso são propostas.
> A base de laboratório `0x20000000` e o clock comum de 1 MHz não foram aprovados
> como contrato de integração. O teste isolado usa 1 MHz, sem qualificar CDC.
> As seções datadas abaixo são histórico; não indicam novas tarefas autorizadas.

> **Ponto de retomada — 2026-11-16:** memória comportamental encerrada como
> exercício dirigido. Luiz executou escrita/leitura inicial, 1024 posições,
> preload HEX, checker negativo, resets e handshake. O arquivo atual verifica
> somente quatro leituras e não é regressão dos exercícios anteriores.
> Evidências e limites: [memory-tests.md](memory-tests.md).
> Não houve nova validação CPU/wrapper/SRAM física nesta consolidação.
> Próxima etapa: tabela do regbank SAR ADC e esclarecimento do bloco de
> “configuração do RISC-V”, antes de avaliar SystemRDL/PeakRDL-regblock.
> Não há novo contrato ADC, bus, endereço ou RTL aprovado por esta nota.

> **Entrega revisada — 2026-10-21:** wrapper nativo com backend comportamental
> de 4 KiB e teste isolado, mais comparação do mesmo firmware direto/via wrapper.
> `make -B test-wrapper` passou na branch e na main em Docker: 57 transações,
> 21 comparações e tohost=1/386 ciclos nos dois modos. Ver
> [memory-wrapper.md](memory-wrapper.md). Não há macro física conectada, não foi
> congelado Wishbone/APB e não foram promovidos ADC/pyUVM. Luiz fará alinhamento
> com Tinoco antes das próximas decisões. Main recebe entregas pequenas escolhidas
> com Luiz; código e documentos não devem mais ser sincronizados automaticamente.

> **Organização operacional — 2026-10-19:** a branch de integração ganhou um painel
> de comandos inspirado no RV32-multicycle. Ver [commands.md](commands.md):
> `run`, `wave`, seleção de TB, grupos e regressão, preservando os alvos anteriores.
> Mudança apenas de automação/documentação, sem alterar CPU, RTL, mapa ou interfaces.

> **Checkpoint experimental — 2026-10-19:** na branch
> `feature/soc-integration-bringup`, foi implementado um `chipus_soc` adicional:
> PicoRV32 + subsystem nativo + bridge SRAM + registradores ADC, com modelos
> digitais de protocolo e ambiente pyUVM executado. O baseline foi preservado.
> Contratos, mapa proposto, referências e resultados em [integration.md](integration.md).
> Isto não congela interfaces AMS/SRAM, não integra macros reais e não resolve boot
> ou signoff. Houve compartilhamento documental com main nesse checkpoint;
> isso não estabelece sincronização automática futura. As seções abaixo preservam
> decisões e pendências da equipe.

> Atualização recebida e registrada em **2026-10-15**. A data da reunião não foi
> informada. Este alinhamento substitui a direção Croc/CVE2 + OBI registrada em
> 2026-10-12. Os experimentos anteriores permanecem como evidência histórica.

## 1 — Decisões alinhadas

| Elemento | Situação atual |
| --- | --- |
| Processador | PicoRV32, adotado conforme relato do grupo e recomendação do professor Josias |
| Principal periférico | ADC; sua integração tem prioridade |
| Base funcional existente | `rtl/picorv32_system.sv`, firmware RV32I e memória comportamental de 4 KiB |
| Estudo de integração | `picosoc/` upstream: decode, interface nativa, UART e memória |
| Barramento final | a definir após análise; interface nativa em uso no laboratório |
| SRAM física | Lucas Marcos prossegue com importação experimental de macro no OpenROAD |
| DRC/LVS da SRAM | pendentes; revisão dos logs por Daniel Ferrão e Otávio |
| Tecnologia | `sky130A`, inicialmente `sky130_fd_sc_hd` |
| Boot do laboratório | preload do HEX pelo testbench, execução a partir de zero |
| Boot do produto | pendente; SPI/XIP e Caravel são referências, não escolhas adotadas |
| Outros periféricos | UART, timer e GPIO: escopo a reavaliar frente à prioridade do ADC |

PicoRV32 é a base adotada; a validação continua por configuração e teste. Croc/CVE2
e Ibex ficam como referências históricas, sem integração ativa neste plano. OBI e
JTAG do Croc deixam de ser requisitos. Os 64 KiB são referência histórica de
capacidade; a organização final depende da macro e das necessidades de firmware.

## 2 — Evidências e limites

| Item | Evidência | Limitação |
| --- | --- | --- |
| PicoRV32 upstream | revisão `ef203c2b0a3fb793280f5114941416c425c5b461`; `ALL TESTS PASSED.` relatado no Docker em 2026-10-06 | repetir com configuração e instruções registradas; sem cobertura completa da ISA |
| Sistema local RV32I | 2026-10-13: 80 palavras, `tohost=1`, 386 ciclos, `exit=0` | caminho dirigido, M/C/IRQ desabilitados |
| Memória local | exercícios dirigidos concluídos, incluindo 1024 posições, HEX, checker negativo, resets e handshake; ver memory-tests.md | RAM comportamental de 4 KiB, não macro; TB atual executa apenas quatro leituras |
| Regressão | `make test` e `make -B test` pertencem ao baseline CPU/memória histórico | não há regressão dos sete exercícios; cenários de sistema não foram reexecutados nesta consolidação |
| Waveform | VCD de 144 KiB gerado com PASS | geração não comprova revisão visual ou cobertura |
| Síntese/layout anteriores | evidências em `experiments/picorv32-learning/` | configuração distinta; violações elétricas permanecem, sem signoff |
| SRAM OpenRAM | integração experimental autorizada pelo grupo | DRC/LVS ainda pendentes |
| SAR ADC de referência | três pontos Ngspice e valid observados por Luiz; ver adc-tests.md | não integrado à CPU; precisão, faixa completa e síntese digital pendentes |
| Capturador ADC | teste dirigido PASS no host/WSL e Docker, exit=0, 9 us | isolado, síncrono; sem CDC, bus ou controle da conversão |
| `picoRV32_caravel` | clonado e revisado em 2026-10-15; revisão `542aeb2cf1f6e0ca1b4d414eb104ac9b5b607fde` | SoC completo `UNTESTED`; dois defeitos de ACK reproduzidos no árbitro isolado |

Organização atualizada em 2026-10-19: `sw/` para firmware, `sim/` para testes,
modelos e listas, `rtl/memory/` para memória local e `flow/synth/`/`flow/pnr/`
para preparação dos fluxos. Ver [README da raiz](../README.md). O Makefile mantém
os alvos existentes; a mudança de diretórios não altera ISA, mapa ou reset.

Ambiente: `chipus/unic-cass-tools:1.1.0-riscv`, construído por `docker/Dockerfile`.
O fluxo C/assembly → ELF → HEX → simulação está em [firmware-flow.md](firmware-flow.md).

## 3 — Referências de integração

O PicoSoC upstream usa a interface nativa `mem_valid/mem_ready` para acessar SRAM,
controlador SPI e UART, e expõe `iomem` para periféricos externos. O GPIO fica nos
tops de FPGA. O firmware executa da flash; a SRAM serve de scratchpad. Seus
testbenches mostram UART e terminam por tempo, sem o autocheck do nosso sistema.

Ler, no clone `ip-candidates/riscv/picorv32`: `picosoc/README.md`, `picosoc.v`,
`simpleuart.v`, `hx8kdemo.v`, `start.s`, `sections.lds`, `hx8kdemo_tb.v`
e `Makefile`. Mapear decode, resposta e handshake antes de escolher um barramento.

A referência [picoRV32_caravel](https://github.com/dblimbrick/picoRV32_caravel)
usa `picorv32_wb`, decode Wishbone, CF_UART e DFFRAM512x32 de 2 KiB. Separa
arbitragem e memória no wrapper Caravel. Consultar
[`picorv32_soc.v`](https://github.com/dblimbrick/picoRV32_caravel/blob/main/verilog/rtl/picorv32_soc.v)
e [`memory_macro.v`](https://github.com/dblimbrick/picoRV32_caravel/blob/main/verilog/rtl/memory_macro.v).

DFFRAM é baseada em flip-flops; não equivale à macro SRAM OpenRAM. Wishbone,
Caravel e essa memória não foram adotados. Antes de reutilizar o RTL, testar
latência de leitura versus acknowledge, arbitragem CPU/acesso externo, byte
enables, reset e acesso inválido. O README não substitui evidência funcional.

### 3.1 — Revisão do clone PicoRV32 Caravel em 2026-10-15

- Origem: https://github.com/dblimbrick/picoRV32_caravel.git
- Clone: `ip-candidates/socs/picoRV32_caravel`, obtido com `git clone --depth 1`.
- Revisão: `542aeb2cf1f6e0ca1b4d414eb104ac9b5b607fde`.
- Espaço observado: aproximadamente 827 MiB, incluindo 114 MiB de `.git`,
  339 MiB de `signoff/` e 174 MiB de `spef/`. São arquivos upstream existentes;
  nenhuma run física nova foi gerada.
- Licença raiz: Apache-2.0; `picorv32.v` preserva o cabeçalho ISC.
  Conferir separadamente as licenças das dependências antes de redistribuir.
- Estado: clonado e revisado; simulação completa ainda `UNTESTED`.
  Dois problemas do árbitro foram reproduzidos em diagnóstico isolado.
- Não houve modificação do RTL upstream ou integração no top CHIPUS.

A hierarquia efetivamente lida é:

```text
user_project_wrapper
├── picorv32_soc
│   ├── picorv32_wb → CPU + adaptador Wishbone
│   ├── decode e multiplexador de respostas
│   ├── CF_UART_WB → dependência externa
│   └── gpio_data → registrador placeholder
├── memory_macro → arbitragem CPU / mestre externo Caravel
└── DFFRAM512x32 → dependência externa
```

| Área | Arquivo no clone | O que aproveitar como referência |
| --- | --- | --- |
| Barramento | `verilog/rtl/picorv32_soc.v:120` | seleção por faixa, encaminhamento de endereço/dados/strobes e retorno de dados/ack |
| Adaptador de CPU | `verilog/rtl/picorv32.v:2815` | interface `picorv32_wb`; preferir a versão upstream já presente em nosso clone oficial |
| Memória | `verilog/rtl/memory_macro.v:71` | separação da arbitragem e contrato de portas; handshake atual precisa de correção |
| Macros no top | `verilog/rtl/user_project_wrapper.v:98` | instanciar lógica, memória e SoC separadamente com conexões explícitas |
| Periférico | `verilog/rtl/picorv32_soc.v:165` | adaptar barramento ao bloco UART; caminho semelhante pode servir para um wrapper ADC |
| Registradores | `verilog/rtl/picorv32_soc.v:208` | exemplo mínimo de readback/reset; GPIO não é implementação completa |
| Fluxo físico | `openlane/user_project_wrapper/config.json` | associação de instâncias a LEF/GDS/Liberty/netlist/SPEF e conexões de alimentação |
| Testes | `verilog/dv/cocotb/user_proj_tests/dffram_programming/` | ideia de padrões, leitura de retorno e sobrescrita; código não comprova a cobertura anunciada |

O barramento é um decode simples de um mestre CPU para memória/UART/GPIO, não uma
matriz geral de interconexão. `cyc` e `stb` marcam a solicitação; `we` distingue
escrita; `sel[3:0]` seleciona bytes; `ack` confirma a transferência. A
[especificação Wishbone Classic](https://wishbone-interconnect.readthedocs.io/en/latest/03_classic.html#handshaking-protocol)
descreve a amostragem da confirmação na borda de clock. Os endereços-base são
escolhas deste projeto, não endereços impostos pela ISA RISC-V.

**Problemas e limites encontrados**

1. **Reset invertido no wrapper:** `user_project_wrapper.v:101,149` conecta
   `wb_rst_i` diretamente a `rst_n`. Os submódulos usam reset ativo baixo;
   `picorv32_soc.v:92` ainda inverte esse sinal para `picorv32_wb`, cujo reset
   é ativo alto. A cadeia atual conflita com o reset convencional ativo alto Caravel.
2. **ACK externo sem concessão:** `memory_macro.v:96` gera ACK por
   `stb && cyc`, sem exigir `ext_access`. Mesmo perdendo a memória para a CPU,
   o acesso externo recebe confirmação. Reproduzido no diagnóstico abaixo.
3. **ACK externo fora da faixa:** a mesma equação confirma endereço não mapeado
   mesmo com `mem_en=0`. Reproduzido com endereço `0x30000000`.
4. **Latência da memória não modelada no ACK da CPU:**
   `picorv32_soc.v:187` confirma memória diretamente por `mem_access`.
   Para SRAM síncrona, validar o instante do dado versus a confirmação; não há
   sinal de resposta/ready vindo da macro. As leituras externas também capturam
   `mem_rdata` na borda de clock. A macro real precisa fazer parte desse teste.
5. **GPIO parcial:** o registrador não aplica `gpio_sel` às escritas; toda a janela
   de 4 KiB retorna o mesmo registro. Ele não dirige os pinos GPIO gerais, mantidos
   como entradas. É referência de estrutura, não GPIO completo.
6. **IRQ e trap:** UART é ligada a `irq`, mas `ENABLE_IRQ` permanece no padrão
   zero; `trap` fica desconectado. A presença dos fios não comprova interrupção funcional.
7. **Endereço não mapeado da CPU:** não há ACK nem tratamento explícito de erro;
   pode aguardar indefinidamente. Definir contrato e timeout antes de integrar ADC.
8. **Testes DFFRAM inconsistentes:** usam base `0x30000000`, mas o wrapper passa
   o endereço sem tradução ao árbitro que aceita `0..0x7ff`. Chamam 512×32 bits de
   8 KiB, embora sejam 2 KiB; marcam `0x1f8` como última palavra, quando seria
   `0x7fc`; escrevem sempre `sel=0xf`, sem testar bytes como anunciado.
   Esperam borda de descida de ACK mantendo a requisição, em vez de verificar
   `cyc && stb && ack` na borda do clock. Os nomes `wb_*` usados no teste também
   precisam ser conferidos contra as portas `wbs_*` do wrapper.
9. **DV herdado do template:** testes de contador ainda constam da regressão.
   `hello_world_uart.c` configura a UART de gerenciamento Caravel, não a CF_UART
   do nosso CPU usuário. Um sucesso desse teste não comprova execução no PicoRV32 usuário.
10. **Dependências e montagem incompletas no clone:** `ip/dependencies.json` fixa
    DFFRAM512x32 v1.0.1 e CF_UART v2.0.1, mas seus arquivos não são entregues no clone.
    A configuração de síntese também referencia CF_IP_UTIL. `uprj_netlists.v`
    não inclui todos os novos módulos, e `design_info.yaml` tem caminhos da máquina
    do autor. O `make setup` instala uma infraestrutura Caravel/PDK/DV extensa;
    não foi executado nesta análise.
11. **Core diferente do nosso upstream:** comparação dos arquivos revelou alterações,
    inclusive diferenças na decodificação de FENCE. Reutilizar o core oficial já
    rastreado em `ip-candidates/riscv/picorv32`; não substituir pela cópia do exemplo.

**Diagnóstico isolado executado**

Icarus do host: 13.0 devel, `s20221226-498-g52d049b51`. Um TB temporário instanciou
apenas `memory_macro.v`, sem modelo de macro e sem ambiente Caravel. Compilação com
`iverilog -g2012 -s tb`, execução com `vvp -N`. Entradas de memória eram constantes;
o diagnóstico verifica seleção/ACK, não integridade ou timing de leitura.

```text
CPU_BUSY: ack=1 mem_en=1 mem_addr=1 ext_grant=0
UNMAPPED: ack=1 mem_en=0 ext_grant=0
DIAGNOSTIC: 2 false-ack scenarios reproduced; not a design PASS
```

O diagnóstico terminou com código zero porque reproduziu os dois defeitos esperados.
Isso não é aprovação do árbitro nem smoke do SoC.

Uma verificação de elaboração, sem gerar executável, também foi executada na raiz
do clone:

```bash
iverilog -g2012 -t null -s picorv32_soc \
  verilog/rtl/picorv32.v verilog/rtl/picorv32_soc.v
```

Resultado: `Unknown module type: CF_UART_WB`, código 2. Isso confirma que os dois
arquivos não bastam e que a dependência UART precisa ser obtida antes do smoke
integrado. A elaboração completa está bloqueada por dependências neste clone;
a simulação end-to-end permanece não executada. Nenhum setup Caravel, síntese,
DRC ou LVS foi executado nesta revisão.

**Aplicação ao CHIPUS**

- Para compreender a conexão do ADC, usar como referência a sequência
  CPU → decode → registradores do periférico → dado/ACK. O contrato AMS ainda define
  conversão, largura, clocks e controle/status; nenhum endereço ADC foi alocado.
- Comparar interface nativa atual e Wishbone com um periférico pequeno.
  Wishbone já tem adaptador no PicoRV32 oficial; não precisamos escrever outro.
- Preservar a separação wrapper/controlador/macro para a SRAM de Lucas. Capacidade,
  portas, máscaras e latência devem vir de sua macro, não da DFFRAM do exemplo.
- Estudar LEF/GDS/Liberty/SPEF e alimentação com Lucas, adaptando ao nosso fluxo
  LibreLane. As opções que desligam linter/checks no exemplo não são critérios
  aceitáveis de aprovação do CHIPUS.
- Esta análise sustenta usar a organização como referência; a cópia direta do
  conjunto fica impedida pelos problemas funcionais e dependências identificados.

## 4 — Tarefas atribuídas no alinhamento

| Responsável | Tarefa | Entregável |
| --- | --- | --- |
| Luiz Felipe Souza da Silva | investigar PicoSoC e barramentos | mapa de instâncias, decode, handshake e conexão possível do ADC |
| Luiz Felipe Souza da Silva | simular PicoRV32 e verificar instruções | testes com configuração, resultado e limites de cobertura |
| Luiz + Lucas Marcos | reunir para discutir ADC | contrato de interface e divisão de trabalho |
| Lucas Marcos | importar macro SRAM no OpenROAD e validar fluxo de síntese | vistas carregadas, wrapper e relatório |
| Lucas Marcos | conectar SRAM ao somador funcional | teste de entradas/saídas e latência |
| Lucas Marcos | enviar logs DRC/LVS a Daniel e Otávio | logs e relatórios dos erros |
| Daniel Ferrão + Otávio | revisar erros DRC/LVS | diagnóstico e ações por erro |
| Daniel Ferrão | alinhar prioridades com Lucas e Otávio | divisão de tarefas e sequência acordada |

Tarefas registradas conforme relato do usuário. Reuniões, envios e revisões externas
permanecem pendentes até o retorno dos responsáveis.

## 5 — Marcos e critérios

### Marco A — Validar a configuração PicoRV32 usada

Preservar `make test` como smoke rápido. Reproduzir o teste upstream mais amplo,
registrando sua configuração diferente; relacionar `tests/*.S` e firmware às
instruções exercitadas. Não habilitar M, C ou IRQ silenciosamente.

Adicionar incrementalmente:

1. retorno incorreto em `tohost`: FAIL e saída diferente de zero;
2. acesso não mapeado: definir contrato; hoje o sistema espera até timeout;
3. reset durante execução: reinício definido e resultado anterior limpo;
4. instrução ilegal: observar `trap` na configuração atual sem IRQ;
5. protocolo: estabilidade durante espera, confirmação, strobes e ausência de transações duplicadas.

Um teste negativo só passa se detectar a falha esperada, distinguindo-a de erro de
compilação ou ferramenta ausente. Reexecutar o smoke positivo após cada alteração.

**Porta de saída:** cenários e configuração registrados, logs curtos e término
determinístico; sem alegar conformidade completa da ISA.

### Marco B — Firmar a interface CPU–ADC

**Próxima atividade didática após a memória:** esclarecer se “configuração do
RISC-V” significa registradores do sistema ou interface de acesso; revisar a
tabela do regbank e só depois descrever em SystemRDL/avaliar PeakRDL-regblock.
O gerador não escolhe o barramento. Validar sua saída num exemplo mínimo antes
de integrá-la. Esta atividade não instala ferramentas nem implementa o regbank
automaticamente. Ver o ponto de retomada em [memory-tests.md](memory-tests.md).

Com Lucas e AMS, definir portas, largura da amostra, clocks, reset, início e fim de
conversão e leitura. `start/busy/done/data` e registradores de controle/status/dados
são itens para discussão, não um contrato já aprovado.

Escolher conexão após analisar `iomem` e Wishbone. Registrar mapa sem colisões com
RAM/`tohost`, permissões e latência. Modelo ADC e futuro macro devem compartilhar
a interface definida com AMS; não inventar temporizações ou parâmetros analógicos.

**Porta de saída:** contrato revisado e teste unitário de conversão e estados.

### Marco C — Demonstrar PicoRV32 + ADC por firmware

Conectar o ADC ao caminho real do processador. O firmware inicia conversão, espera
com limite de tempo, lê a amostra e compara com o valor esperado pelo modelo.

**Porta de saída:** C → HEX → CPU → ADC → resultado autochecking, com timeout.

### Marco D — SRAM experimental em paralelo

Lucas avança na importação OpenROAD e conexão ao somador enquanto Daniel/Otávio
revisam DRC/LVS. Registrar profundidade, largura, máscaras, latência, polaridades,
clock e vistas Verilog/Liberty/LEF/GDS/SPICE disponíveis.

Depois conectar a macro ao processador pelo wrapper, adaptando o handshake à
latência real. Testar limites, byte strobes e execução de firmware.

**Porta experimental:** macro importada e conectada com evidência funcional.
**Porta física:** DRC/LVS resolvidos ou justificativas formalmente aceitas, vistas
consistentes e timing verificado. Importação não significa qualificação.

### Marco E — Consolidar e implementar fisicamente

Regressão CPU/memória/ADC; lint/elaboração; filelist sem TB; SDC explícito; síntese
com macro preservada e zero células não mapeadas. Depois floorplan, PDN, placement,
CTS, routing, STA multicanto, antena, DRC e LVS. UPF/DFT/MBIST vêm após o baseline.

**Porta de saída:** critérios funcionais e físicos satisfeitos para o mesmo top e
configuração. A síntese histórica isolada do core não satisfaz essa porta.

## 6 — Planejamento até dezembro

Sequência proposta, sujeita ao alinhamento com Daniel e à disponibilidade dos macros:

| Janela | Foco |
| --- | --- |
| segunda quinzena de outubro | validação PicoRV32, PicoSoC e contrato ADC; SRAM experimental em paralelo |
| início de novembro | CPU + modelo ADC por firmware e conexão da memória qualificada |
| restante de novembro | regressão integrada, vistas dos macros e síntese |
| dezembro | implementação física, correções e demonstração com limitações registradas |

A prioridade confirmada é CPU + memória + ADC. Prazos detalhados e outros periféricos
dependem do próximo alinhamento; esta tabela não é compromisso assumido pela equipe.

## 7 — Método e compartilhamento

Explicar objetivo, origem, diretório, opções, entradas/saídas e critério de cada
comando. Interpretar a saída com Luiz antes de avançar. Usar comandos upstream
compreendidos e só então automatizar. Reutilizar IP e trabalho da equipe; preservar
licenças e revisões. Builds, waves e runs ficam fora do Git.

Não sincronizar código ou documentação entre branches automaticamente. Luiz
seleciona entregas pequenas e reproduzíveis; um wrapper comportamental pode ser
promovido com seus testes e limitações antes de existir macro física ou ADC.
Isso não encerra os critérios do SoC completo: ADC exercitado pela CPU, memória
real com contrato testado, regressão e síntese coerente com os macros usados.

## 8 — Referências

- [PicoRV32](https://github.com/YosysHQ/picorv32) e [PicoSoC](https://github.com/YosysHQ/picorv32/tree/main/picosoc)
- [PicoRV32 Caravel](https://github.com/dblimbrick/picoRV32_caravel) — clone revisado; simulação completa ainda `UNTESTED`, ver seção 3.1
- [OpenRAM](https://github.com/VLSIDA/OpenRAM) e [SKY130 SRAM macros](https://github.com/VLSIDA/sky130_sram_macros)
- [EnICS rtl2gds-demo](https://github.com/enics-labs/rtl2gds-demo)
- [UNIC-CASS: simulação](https://unic-cass.github.io/training/4.1-create-design-and-simulate.html) e [LibreLane](https://unic-cass.github.io/training/4.2-implementation-using-librelane.html)
- [Croc](https://github.com/pulp-platform/croc) e [Ibex](https://github.com/lowRISC/ibex) — histórico e consulta
