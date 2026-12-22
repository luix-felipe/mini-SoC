# AGENTS.md — CHIPUS Mini-SoC hand-off

> Contexto portátil para agentes de código. Última atualização: **2026-12-21**.

## Reorganização para entrega — 2026-12-21

Leia o `README.md` da raiz, `docs/README.md` e `docs/commands.md` para o fluxo
atual. `make setup-peakrdl` e `make gen-adc-regbank` preparam as fontes no WSL.
Os alvos `make sim-adc-irq`, `make sim-adc-filter`, `make test-adc` e
`make test-all` automatizam os testes anteriormente executados manualmente.
`make -B test-all` reproduziu todas as bancadas no WSL com retorno zero.
Os endereços usados pelo TB do filtro vêm agora dos símbolos do ELF.
Relatórios e medições pequenos foram preservados em `docs/evidence/system/`
e `docs/evidence/synthesis/`. Os VCD e as netlists regeneráveis ficam em `build/`.
Essa reorganização conserva os experimentos e apresentações anteriores.
Luiz escolheu executar pessoalmente o commit e o push da main. O relatório
final será consolidado depois do versionamento, conforme nova solicitação.

## Atualização prioritária — SoC funcional e síntese lógica

Luiz completou a integração digital com `USE_ADC`, mapa ADC em `0x20000000`
(SOC/EOC/DOUT nos offsets 0/4/8), IRQ 4 e o modelo comportamental. Os testes
`sim/tb/tb_adc_irq.sv` e `sim/tb/tb_adc_filter.sv` passaram no Verilator com
os firmwares em `sw/tests/adc_irq/` e `sw/tests/adc_filter/`. No filtro de
quatro amostras, os oito códigos produziram as médias 504/505/503/506/502;
o maior tempo da conclusão ao processamento foi 517 ciclos, com clock comum
de 1 MHz. As conversões são solicitadas pelo firmware após o processamento.
O ensaio não estabelece taxa periódica máxima nem qualifica CDC ou macros.

Por orientação recebida por Luiz, a síntese deve manter SRAM e ADC como
blackboxes. O alvo `make synth` usa `flow/synth/system.f` e o script de
síntese mapeada SKY130 HD. `make synth-generic` é a alternativa genérica no WSL.
A decisão é priorizar esse fluxo e deixar avaliações de desempenho, clocks e
melhorias como trabalhos futuros. Ver `flow/README.md` para as interfaces e
restrições da síntese. Luiz executou `make synth` no Docker em 2026-12-20;
os relatórios conferidos mostram 7.069 células SKY130 HD, área digital
92.477,4432 µm², uma blackbox de cada macro e zero problemas estruturais
na releitura da netlist. A substituição das blackboxes pelas vistas físicas,
o boot da SRAM, STA e signoff continuam pendentes.

## Atualização prioritária — passos 4 e 5 do ADC

O SystemRDL de SOC/EOC/DOUT foi compilado e gerou SystemVerilog com
`make gen-adc-regbank`. `make test-adc-regbank` passou no WSL com Verilator.
Veja `docs/adc-regbank.md` para comandos, portas, evidência e contrato local.
O banco usa CPUIF passthrough, offsets locais 0/4/8 e reset síncrono ativo em
zero. Os arquivos gerados ficam em `build/adc-regbank/` e são regeneráveis.
O Icarus do host rejeitou as structs não empacotadas do RTL gerado.

Próxima etapa autorizável: conectar o banco ao topo digital, definir o
endereço-base global e adaptar o barramento nativo, integrando o controle
de `en` e a captura de `valid/result`. Clock/CDC, IRQ, firmware e perda de
amostras não foram exercitados nessa entrega. Dedicar simulações e mudanças
de Git às atividades explicitamente autorizadas por Luiz.

## Atualizacao prioritaria — primeira entrega do modelo ADC

Luiz retomou o desenvolvimento e autorizou implementar/executar a primeira
entrega: modelo funcional de codigos variaveis, wrapper em `rtl/analog/` e TB
com o capturador existente. Ver `docs/adc-tests.md`, secoes 7 e 8.
`make test-adc-model VVP_ARGS=+vcd` passou no WSL e no Docker (reconstrucao -B),
retorno zero, 13 conversoes concluidas e uma abortada por reset, termino em
214 us. O checker rejeitou esperado errado; pedidos durante conversao,
calibracao e amostra X foram rejeitados pelos motivos esperados. `make test`
passou no host com tohost=1/386 ciclos.

`sar_adc_wrapper` instancia `sar_adc_model` com `ADC_BEHAVIORAL_MODEL`, definido
em `sim/filelists/adc.f`. A porta `sim_sample_code` pertence somente a simulacao.
O ramo fisico referencia `sar_10b`; seus 21 nomes coincidem com o LEF, mas precisa
da definicao externa da macro e das vistas AMS. Esse ramo nao foi validado.
O wrapper ainda nao esta no topo CPU nem em `rtl/files.f`.

O modelo usa clock comum, 11 ciclos apos aceitar en e valid de um ciclo, com
hipoteses explicitas para reset/aceitacao/calibracao. Interrupcao, regbank,
media movel, modelo com tensoes, CDC e macros sao proximas entregas.
Evidencias identificadas ficam em `docs/evidence/adc-model/2026-12-08/`.
Continuar acompanhado conforme as autorizacoes de Luiz. Esta entrega nao
autoriza commit/push ou integracao automatica das proximas etapas.
As notas anteriores preservam o historico e cedem a esta atualizacao.

## Atualização prioritária — repasse ao novo orientador

Luiz pausou a integração para organizar o Git e preparar uma apresentação ao novo
orientador. A autorização atual é registrar o trabalho e os links das referências
no repositório; não autoriza commit/push, mudança de branch, novas simulações,
instalações ou criação da apresentação sem as próximas instruções dele.

Ler primeiro `README.md`, `docs/adc-tests.md` e `docs/references.md`.
A CPU adotada permanece PicoRV32; Croc/Ibex são histórico. O estado atual é:

- memória comportamental: exercícios dirigidos concluídos; o TB atual executa
  quatro leituras, não todos os cenários anteriores;
- SAR de `efabless/sky130_cw_ip`, revisão
  `9f21b1c5f3ec63a3006bba63fbe757b25f3bd55b`: Luiz executou o teste Ngspice
  adaptado ao UNIC-CASS. Para −0,9 / 0 / +0,9 V diferenciais observou
  códigos 255 / 511 / 768 e valid alto em 23,4 us. É smoke dirigido de três
  pontos, não caracterização analógica, síntese ou integração ao processador;
- capturador `rtl/peripherals/adc_ctrl/adc_result_capture.sv` e TB
  `sim/tb/tb_adc_result_capture.sv`: PASS no host/WSL e Docker,
  `exit=0`, término em 9 us. Testados reset, valid, retenção, clear e prioridade.
  Entradas síncronas ao mesmo clock; não há CDC qualificado;
- os modelos SPICE/XSPICE e `verilog/sarlogic/sarlogic.v` não têm equivalência
  demonstrada: no teste elétrico valid foi pulso; o Verilog consultado retém valid;
- o topo `picorv32_system` ainda contém somente CPU, memória e tohost.
  Não há controle/conversão ADC por firmware nem macro SRAM real integrada;
- tabela/RDL de registradores são rascunhos. A base `0x20000000`, os três offsets,
  o clock comum de 1 MHz e a política de pedidos foram propostos em conversa,
  mas a integração foi pausada antes de sua aprovação. Não implementá-los como
  contratos já decididos. A frequência de 1 MHz foi usada nos testes isolados;
- adaptações do clone ADC externo estão preservadas em
  `patches/sky130_cw_ip-uniccass.patch`. O patch foi aplicado a uma cópia temporária
  da revisão original e reproduziu os nove arquivos do clone, sem nova simulação.

As evidências de execução acima foram enviadas por Luiz. A consolidação documental
de 2026-11-30 não reexecutou os testes. Preservar suas edições de RTL/TB.
Trabalhar acompanhado; “prossiga” orienta o próximo passo, não autoriza todo o lab.
João responde por sua própria verificação; não recriar pyUVM na trilha de Luiz.
As notas datadas abaixo preservam o histórico e cedem a esta atualização.

## Atualização prioritária — fechamento didático da memória

Leia `docs/memory-tests.md` antes de retomar o laboratório. Luiz executou e enviou
resultados de cinco palavras, 1024 posições, preload de 80 palavras HEX, erro
proposital do checker, reset entre transações, reset durante leitura e handshake.
A etapa da memória comportamental está encerrada como `SMOKE-PASS` dirigido,
não como qualificação de SRAM física, ISA ou SoC.

O arquivo atual `sim/tb/tb_simple_memory.sv` executa **somente quatro leituras**
com contador/monitor de handshake e watchdog de 200 ciclos. Precisa do HEX
existente e usa `FW_WORD_COUNT=80`. Os cenários foram substituídos, não há uma
regressão automática de todas as versões. O log final local coincide com o enviado:
quatro pedidos/quatro conclusões, PASS e $finish em 210 ns. O trecho não registra
o exit do shell. Não inventar código de saída, versões ou novas execuções.

Próxima atividade acordada: regbank para o SAR ADC. Primeiro esclarecer o sentido
de “configuração do RISC-V”, confirmar interface do Carlos e descrever a tabela
de campos/offsets/acesso/reset/efeitos; depois avaliar SystemRDL/PeakRDL-regblock
com exemplo mínimo e suporte do simulador. Não congelar bus, mapa, calibração,
clock ou protocolo ADC a partir do modelo experimental antigo.
Não implementar regbank ou instalar PeakRDL por causa desta atualização.

Luiz quer escrever e executar acompanhado. “Prossiga” significa orientar o próximo
passo, não executar todo o laboratório. Alterações, testes, commit/push e mudanças
de branch exigem autorização explícita. João trabalha em arquivos próprios:
pyUVM/cocotb e cobertura DV não fazem parte da trilha de Luiz; menções abaixo
pertencem ao histórico, não são tarefas a recriar para ele.

A consolidação foi autorizada para documentação no workspace atual, que está na
`main`; não houve troca de branch, sincronização com outra branch, commit/push,
alteração de RTL/TB/receitas ou nova simulação. Preservar as alterações do usuário.
As seções datadas anteriores abaixo permanecem como histórico quando conflitarem
com este ponto de retomada.

## 1. Missão

O CHIPUS é um Mini-SoC RISC-V de 32 bits para `sky130A`, inicialmente usando
`sky130_fd_sc_hd`, SRAM on-chip e ADC como periférico prioritário. UART, timer e GPIO
permanecem no escopo histórico, sujeitos ao alinhamento atual.
O projeto termina em dezembro de 2026; a prioridade agora é integração funcional e
física, não continuar avaliando CPUs indefinidamente.

Antes de modificar o projeto, leia:

- `README.md` — estrutura atual e entrada única dos comandos;
- `docs/architecture.md` — decisão arquitetural, marcos e critérios de merge;
- `docs/memory-tests.md` — fechamento da memória, evidências e cenário atual;
- `docs/firmware-flow.md` — aula do fluxo de firmware aprendida com PicoRV32;
- `docs/memory-wrapper.md` — entrega nativa comportamental e evidência para alinhamento;
- `experiments/picorv32-learning/README.md` e `SINTESE.md` — evidência do laboratório.

## 2. Decisão oficial desta etapa

| Elemento | Escolha |
| --- | --- |
| CPU | PicoRV32, conforme atualização do grupo recebida em 2026-10-15 |
| Base de integração | sistema local PicoRV32 e exemplos upstream; estudar `picosoc/` |
| Interconexão | interface nativa no laboratório; barramento final pendente |
| Memória lógica | 4 KiB comportamentais atuais; capacidade final depende da macro e do firmware |
| Simulação da memória | modelo comportamental |
| Memória física | macro SRAM em integração experimental por Lucas Marcos; DRC/LVS pendentes |
| Boot/bring-up inicial | HEX por preload no laboratório; boot do produto pendente |
| Periférico prioritário | ADC; contrato digital a alinhar com Lucas e AMS |
| Tecnologia | `sky130A` + `sky130_fd_sc_hd` |

Este alinhamento substitui Croc/CVE2 + OBI de 2026-10-12, seguindo a recomendação do
professor Josias relatada pelo usuário. Não impor OBI/JTAG nem adotar Wishbone/Caravel
apenas pela existência de um exemplo.

- PicoRV32 é a base adotada; preservar o laboratório e ampliar testes incrementalmente.
- Croc/CVE2 e Ibex ficam como referências históricas, sem integração ativa neste plano.
- `picoRV32_caravel` foi clonado em `ip-candidates/socs/picoRV32_caravel`, revisão
  `542aeb2cf1f6e0ca1b4d414eb104ac9b5b607fde`; não integrado ao CHIPUS.
  SoC completo `UNTESTED`; revisão e dois defeitos de ACK reproduzidos no árbitro
  isolado estão em `docs/architecture.md`, seção 3.1. Há também conflito de reset,
  testes inconsistentes e dependências ausentes; não copiar o conjunto diretamente.
- Os 64 KiB permanecem como referência histórica, não capacidade final já integrada.

## 3. Estado e cautelas

| Item | Revisão/estado |
| --- | --- |
| Croc | `968bab17b37e88d9200a0899cb9181e42850ec87` |
| CVE2 incluído | `53076d64c97685b1d2f5d07cd7f5cc439cf1f351` |
| Ibex | `8b8ee086aef72e0833b7f0493d9d33f1e4d3c8e2` |
| PicoRV32 | `ef203c2b0a3fb793280f5114941416c425c5b461` |
| PicoRV32 didático | regressão limpa e reproduzível: memória + firmware + CPU; síntese/LibreLane demonstrados |
| Ibex Simple System | `SMOKE-PASS` com firmware e halt |
| Croc histórico local | `BLOCKED` na terminação do `helloworld` |
| Croc de João | `Hello World from Croc!` relatado; reprodução pendente |
| OpenRAM/SRAM | importação OpenROAD e conexão ao somador atribuídas a Lucas; DRC/LVS pendentes |
| ADC | prioridade confirmada; reunião Luiz/Lucas e contrato AMS pendentes |

Não transforme relatos externos em `SMOKE-PASS` sem revisão, comando, configuração,
log e critério. Reutilize o trabalho de DV da equipe quando aplicável. O teste upstream
PicoRV32 relatado em 2026-10-06 difere da configuração RV32I local, sem M/C/IRQ;
nenhum dos dois demonstra cobertura completa da ISA.

Resultados físicos anteriores são `CANDIDATE`, não signoff. Não regenere várias runs
por etapa: elas já consumiram cerca de 10 GiB anteriormente.

## 4. Objetivo imediato

### Entrega pequena aprovada por Luiz — 2026-10-21

Wrapper `rtl/memory/sram_wrapper.sv`, backend `simple_memory` de 4 KiB e teste
isolado foram promovidos separadamente. `make -B test-wrapper` passou no Docker
na branch e na main isolada: memória original, 57 transações/21 comparações no
wrapper, firmware direto e via wrapper com tohost=1 em 386 ciclos. O mesmo
checker rejeitou um esperado errado; lint Verilator do wrapper passou.
O baseline continua sendo `make test`; o modo adicional usa `-DUSE_SRAM_WRAPPER`.
Nenhum mapa, ISA, programa ou política de endereço inválido foi alterado.

Não existe macro SRAM real integrada: Lucas ainda fornece os arquivos; pinos,
latência, máscaras, preload e futura adaptação precisam de revisão. A versão
atual só conecta portas ao modelo, não define um novo backend físico. ADC/pyUVM,
painel amplo e aulas da branch não foram promovidos nesta entrega. Documento:
`docs/memory-wrapper.md`. Luiz marcará reunião com Tinoco para alinhar bus,
próximos entregáveis, boot e prioridade enquanto a SRAM é finalizada.

Diretriz mais recente: branch é bancada de estudo; main recebe entregas pequenas
escolhidas com Luiz. Não sincronizar código ou documentação automaticamente.
A promoção/publicação desta entrega e dos cinco commits pendentes foi autorizada
explicitamente. Isso não autoriza futuras promoções sem revisão.

### Painel de comandos — 2026-10-19

Organização inspirada em `https://github.com/cmosuea-arch/RV32-multicycle`, sem
importar seu RTL/ISA/instalador. Na branch de integração: Makefile com ajuda `##`,
`doctor`, `list`, `tb TB=...`, `unit`, `integration`, `smoke`, `run`, `wave`,
`regression`, `lint` e `synth`. Catálogo em `sim/tests.json`, painel em
`sim/manage.py`; receitas antigas continuam em sw/ e sim/. Guia: docs/commands.md.
`make` continua mostrando ajuda; `make test` continua APENAS o baseline.
`regression` inclui SV + pyUVM + lint, sem síntese/P&R; `setup-dv` é explícito.
`REBUILD=1` reconstrói as etapas selecionadas; usar ao trocar host/Docker.
Logs completos por etapa e resumo da última rodada em build/, sem novas runs
por comando. O executor exige retorno zero e marcadores específicos; interrompe
na primeira falha. `make clean` remove somente build/, inclusive pacotes DV.
Este painel é específico da branch até promoção do código. O compartilhamento
documental desse checkpoint foi anterior à nova política de entregas pequenas;
não presumir esses alvos em main. Nenhum contrato SRAM/ADC foi congelado.
Painel validado no Docker: oito testes de automação, doctor/all e regressão 7/7
etapas PASS; comandos unit/integration/smoke/run/wave/synth passaram. Testes
negativos comprovaram falha propagada, ferramenta ausente e bancada desconhecida.
Não houve alteração de RTL, firmware ou TB nesta reorganização.

### Checkpoint experimental — 2026-10-19

Luiz autorizou executar e organizar a integração nesta rodada. Na branch
`feature/soc-integration-bringup` há um novo `chipus_soc` separado do laboratório:
CPU upstream RV32I, decode nativo, bridge de memória req/rsp e registradores ADC
**propostos**. Ver `docs/integration.md` (contratos, proveniência e evidências).
O documento pode estar em main antes do código; não presumir alvos novos em main.
`rtl/integration_map.json` gera constantes C/SV e linker em build/integration/.
Não tratar o mapa experimental, os 10 bits/sinais ADC ou o backend SRAM como
especificações aprovadas pela equipe. Interfaces reais ainda precisam de revisão.

Docker: `make -B test-all` passou (baseline 386 ciclos; integração 8516 ciclos,
4 amostras). Passaram reset em SRAM/ADC, instrução ilegal, acesso inválido,
timeout ADC e rejeição de firmware com retorno incorreto. `make test-pyuvm`
passou nos modos bus (58 transações) e CPU (1280 transações/4 amostras).
`make setup-dv` instala versões fixadas somente em build/dv-python; pacotes são
específicos do Python do Docker. Verilator lint e Yosys synth-check genérico passaram.
Nenhuma macro real foi integrada, nenhum P&R novo foi iniciado e nenhum boot
de silício foi implementado. Modelos de protocolo ficam exclusivamente em sim/.
O teste pyUVM de CPU verifica X/Z e estabilidade do bus; não é cobertura completa ISA.

Entregas: Lucas adapta backend aos pinos/latência/máscaras da sua SRAM; Carlos
revisa/substitui o contrato/modelo ADC e CDC se necessário; João amplia o harness,
driver/scoreboard e monitores pyUVM. Os testes não encerram atividades externas
DRC/LVS, AMS nem revisões de equipe.

### Baseline preservado e histórico

Estrutura organizada em 2026-10-19 conforme os PDFs recebidos em docs/:
`sw/common/` e `sw/tests/` contêm software; `rtl/` contém fontes digitais locais;
`sim/tb/`, `sim/models/` e `sim/filelists/` organizam a simulação; `flow/synth/`
e `flow/pnr/` reservam síntese lógica e física. A raiz inclui as receitas de
`sw/Makefile` e `sim/Makefile`. `sim/run.sh` salva logs sem esconder falhas.
IPs permanecem nos clones upstream; `IP_CANDIDATES_DIR` pode apontar para outro
workspace/worktree. Builds e ondas permanecem exclusivamente em `build/`.
A memória de 4 KiB ainda é `rtl/memory/simple_memory.sv`; não há macro integrada
nem alvo de síntese do SoC com macros. Não confundir pastas reservadas com RTL pronto.

O laboratório atingiu `SMOKE-PASS didático` e é a base de avanço PicoRV32 atual.
Sua regressão completa é `make test`; a reconstrução de auditoria é `make -B test`.
O ambiente usa `docker/Dockerfile`, que deriva
`chipus/unic-cass-tools:1.1.0-riscv` da imagem oficial e adiciona GCC/binutils
RISC-V. Em 2026-10-13: 80 palavras, `tohost=1`, 386 ciclos, sem aviso de preload e
`exit=0`. Um VCD de 144 KiB também foi gerado.

Próximas atividades de Luiz:

1. mapear `picosoc/`: CPU, decode, interface nativa, SRAM, SPI, UART e `iomem`;
2. reproduzir testes upstream de instruções e registrar parâmetros/flags;
3. usar o fechamento da memória em `docs/memory-tests.md`; manter acesso não mapeado,
   reset/instrução ilegal com CPU e protocolo integrado como atividades de sistema distintas;
4. discutir com Lucas e AMS o contrato digital do ADC e a escolha de conexão;
5. demonstrar CPU + modelo ADC por firmware com autocheck e timeout.

Lucas Marcos deve importar a macro SRAM no OpenROAD e ligá-la ao somador funcional,
mesmo com pendências DRC/LVS, como experimento. Enviará logs a Daniel Ferrão e
Otávio; ambos revisarão os erros. Daniel alinhará prioridades com Lucas e Otávio.
Não considerar reuniões, envios ou revisões concluídos sem evidência.

Importação experimental não significa SRAM fisicamente qualificada. DFFRAM do
Caravel não substitui automaticamente a macro OpenRAM. Adaptar o wrapper à latência
real e testar byte enables. UPF/DFT/MBIST vêm após baseline funcional.

## 5. Equipe

| Responsável | Trilha |
| --- | --- |
| Luiz | liderança técnica, RTL, arquitetura, síntese e integração |
| João | DV, monitor, scoreboard, timeout, UART e regressão |
| Lucas Marcos | SRAM, importação OpenROAD, conexão ao somador e logs DRC/LVS |
| Carlos | AMS, ADC, modelo, caracterização e macro |
| Daniel Ferrão + Otávio | revisão DRC/LVS; Daniel alinha prioridades com Lucas e Otávio |
| não atribuído | DFT, adiado até o baseline funcional |

Não invente sinais, registradores, tensão, LDO ou level shifters do ADC sem acordo com
AMS. IHP130 e SKY130 não são tecnologias intercambiáveis.

## 6. Regras de execução

- Trabalhe incrementalmente e envolva o usuário; um comando significativo por vez.
- Este é um projeto didático profissional conduzido por um aluno de microeletrônica.
  Nunca entregue uma sequência de comandos para simples cópia sem explicar antes:
  objetivo, origem da ferramenta/receita, diretório de execução, significado das
  opções, arquivos consumidos/produzidos, resultado esperado e critério de sucesso.
- Depois de cada comando executado pelo usuário, interprete a saída e relacione-a ao
  hardware/software antes de apresentar o comando seguinte. O usuário deve conseguir
  explicar o procedimento em uma reunião, não apenas reproduzi-lo.
- Só agrupe comandos quando forem inspeções pequenas e diretamente relacionadas; se
  introduzirem conceitos diferentes, ensine e execute um de cada vez.
- Comece pelo comando upstream direto antes de escondê-lo em script/Makefile.
- Use `make -n <alvo>` para revelar recipes desconhecidas.
- Pare no primeiro erro relevante e investigue a evidência.
- Separe RTL sintetizável, testbench, firmware e produtos gerados.
- Mantenha terceiros próximos do upstream e preserve licenças.
- Prefira wrappers a edições invasivas.
- Procure todas as instanciações antes de mudar uma interface.
- Não altere silenciosamente clocks, reset, ISA, bus, larguras ou endereços.
- Não infira 64 KiB de SRAM como flip-flops.
- Separe modelo comportamental e macro físico por contrato comum.
- Testes precisam de autocheck e timeout; texto de UART sozinho não prova PASS.
- Builds, waves, logs extensos, bancos EDA e runs ficam fora do Git.
- Use uma tag por experimento físico coerente, não uma tag por estágio.
- Não rode P&R para responder uma dúvida de compilação ou simulação.
- Não esconda violações relaxando constraints.

## 7. Critério de conclusão

Para qualquer mudança, informe o que e por que mudou, comando/teste, resultado e
código de saída, o que permanece sem verificação e hipóteses arquiteturais.

Use `UNTESTED`, `SMOKE-PASS`, `CANDIDATE`, `INTEGRATED`, `BLOCKED` e `REJECTED`.
Compilação não é simulação; simulação não é síntese; GDS não é signoff sem STA, DRC,
LVS, antena e demais critérios aplicáveis.

## 8. Política entre branch e `main`

Main recebe somente entregas revisadas e autorizadas por Luiz, com comandos,
resultados e limitações. Não sincronizar branches nem documentos automaticamente,
inclusive este arquivo e `docs/architecture.md`. A antiga exigência de identidade
entre os documentos foi substituída. Não promover o conjunto experimental de
uma vez nem desfazer promoções anteriores sem pedido explícito.
