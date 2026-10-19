# Arquitetura e plano de integração do CHIPUS Mini-SoC

> Documento de decisão e execução atualizado em **2026-10-12**.
>
> Este é o roteiro técnico oficial desta branch. O laboratório PicoRV32 permanece
> preservado como evidência didática, mas não define a arquitetura do produto.

## 1 — Decisão arquitetural firmada

O projeto não seguirá mais com PicoRV32, Ibex e Croc como três alternativas sendo
desenvolvidas em paralelo. A linha ativa de integração é:

| Elemento | Decisão atual |
| --- | --- |
| CPU | CVE2 incluído no Croc |
| Base do SoC | Croc, reutilizando sua integração existente |
| Interconexão | OBI nativo do Croc |
| Memória lógica | SRAM de 64 KiB atrás de um wrapper tecnológico |
| Memória para RTL/DV | modelo comportamental, com byte enables e latência definida |
| Memória física | um ou mais macros OpenRAM/SKY130, organizados em bancos |
| Carga inicial de firmware | JTAG/debug do Croc carregando a SRAM |
| Software | firmware bare-metal compilado para ELF e convertido para HEX |
| Periféricos iniciais | `soc_ctrl`, UART, timer/CLINT e GPIO existentes no Croc |
| ADC | registradores digitais e modelo comportamental antes do macro AMS |
| Tecnologia | `sky130A`, inicialmente com `sky130_fd_sc_hd` |
| Verificação | teste autochecking, timeout, UART e código explícito de término |
| Implementação física | somente após a regressão funcional integrada passar |

Essa decisão substitui a proposta anterior de manter CPU, OBI e boot indefinidamente
abertos. Uma mudança futura exige um bloqueio técnico reproduzível, uma alternativa
testada e uma decisão registrada.

### 1.1 Arquitetura usada

```text
                         +----------------------+
                         |      CVE2 / RV32     |
                         |  dentro do Croc SoC  |
                         +----+------------+----+
                              | instr.     | dados
                              +------+-----+
                                     |
                              interconexão OBI
                                     |
             +-----------------------+-----------------------+
             |                       |                       |
      +------v-------+       +-------v--------+       +------v-------+
      | SRAM 64 KiB  |       | periféricos   |       | user_domain |
      | via wrapper  |       | Croc          |       | ADC regs +  |
      | tecnológico  |       | ctrl/UART/    |       | modelo AMS  |
      +--------------+       | timer/GPIO    |       +--------------+
                             +----------------+

   desenvolvimento/bring-up: JTAG -> SRAM -> CVE2 -> firmware -> EOC/UART
```

O CHIPUS adapta o Croc por wrappers e parâmetros. O RTL de terceiros não será copiado
para `mini-SoC/rtl/` nem reescrito para parecer mais simples. A fonte oficial continua
em `ip-candidates/socs/croc`, com URL, revisão e licença preservadas.

### 1.2 Papel dos demais núcleos

- **PicoRV32:** laboratório didático concluído e preservado; não é a CPU do CHIPUS.
- **Ibex:** referência técnica e contingência; não terá integração paralela.
- **CVE2/Croc:** único caminho de produto ativo nesta etapa.

## 2 — Estado das evidências

| Projeto | Revisão registrada |
| --- | --- |
| Croc | `968bab17b37e88d9200a0899cb9181e42850ec87` |
| CVE2 incluído pelo Croc | `53076d64c97685b1d2f5d07cd7f5cc439cf1f351` |
| Ibex | `8b8ee086aef72e0833b7f0493d9d33f1e4d3c8e2` |
| PicoRV32 | `ef203c2b0a3fb793280f5114941416c425c5b461` |
| NoX | `bb724edabec71ce1db125da53c98c1deed7e8a08` |

| Item | Estado de trabalho | Observação |
| --- | --- | --- |
| PicoRV32 didático | `SMOKE-PASS` | firmware RV32I executou e terminou com `tohost=1` |
| Ibex Simple System | `SMOKE-PASS` | firmware, mensagem e halt determinístico reproduzidos |
| Croc no histórico local | `BLOCKED` | houve atividade de JTAG/SRAM/UART, mas o teste não terminou corretamente |
| Croc executado por João | reprodução pendente | foi relatado `Hello World from Croc!`; faltam importar comando, revisão, firmware e log |
| SRAM OpenRAM | `CANDIDATE` | geração avançou; DRC, LVS, vistas e integração ainda precisam ser comprovados |
| ADC | `CANDIDATE` AMS | fluxo avançou; PSRR e line regulation estão em caracterização |

O relato de sucesso do Croc só muda para `SMOKE-PASS` nesta branch depois que o mesmo
ambiente for identificado e reproduzido. Não deve ser criado um segundo ambiente DV
concorrente antes de obter o trabalho já realizado por João.

O Croc já fornece CVE2, OBI, bancos de SRAM via `tc_sram_impl`, boot ROM, JTAG,
`soc_ctrl`, UART, GPIO, CLINT, timer, `user_domain`, testbench e infraestrutura de
firmware. Sua configuração padrão possui apenas 4 KiB de SRAM; o aumento para 64 KiB
será feito depois do fluxo original passar.

## 3 — Boot e término da simulação

O primeiro sistema integrado usa o mecanismo existente:

```text
fontes C/assembly -> ELF/map -> HEX -> JTAG -> SRAM em 0x1000_0000
                                      |
                                      v
                       boot ROM -> CVE2 -> firmware
                                      |
                                      v
                              UART + CORESTATUS
```

JTAG é o mecanismo de desenvolvimento e bring-up desta entrega. Não será iniciado
agora um bootloader novo. Um boot autônomo pode ser decidido depois do marco
CPU + SRAM + periférico, sem bloquear a integração atual.

O teste só passa quando há simultaneamente:

1. ausência de timeout;
2. mensagem ou atividade esperada na UART;
3. fim de execução no `CORESTATUS`;
4. código de retorno zero;
5. processo de simulação retornando `exit=0` somente no sucesso.

## 4 — Método didático de execução

Cada marco ensina apenas o necessário para produzir um entregável:

```text
comando direto compreendido
          -> execução manual aprovada
          -> alvo Makefile curto
          -> regressão autochecking
          -> documentação/evidência
```

Antes de executar qualquer comando novo, registrar e explicar:

1. **por que ele é necessário** no fluxo do SoC;
2. **de onde ele vem**: ferramenta GNU, receita upstream, script Croc ou código local;
3. **onde deve ser executado** e por que o diretório importa;
4. **o significado de cada opção relevante**;
5. **quais arquivos entram e quais produtos saem**;
6. **se ele apenas lê ou também modifica o workspace**;
7. **qual saída comprova sucesso ou indica falha**;
8. **como resumir o resultado tecnicamente em uma apresentação**.

Após a execução, interpretar a saída antes do próximo passo. O objetivo não é fazer o
aluno copiar uma receita: é permitir que ele reconstrua, depure e apresente o fluxo.
Comandos diferentes só devem ser agrupados quando formarem uma única inspeção curta.

Regras:

1. usar primeiro o fluxo Croc original;
2. reutilizar monitor, scoreboard, timeout e UART decoder de João;
3. preferir wrappers e parâmetros a alterações invasivas;
4. não criar um barramento AHB/APB novo;
5. não inferir 64 KiB como flip-flops;
6. separar modelo comportamental de memória e macro físico;
7. terminar toda simulação por autocheck ou timeout;
8. não executar P&R para diagnosticar RTL ou firmware;
9. usar uma tag por experimento físico coerente, não uma tag por etapa;
10. classificar warnings em vez de relaxar constraints para escondê-los.

## 5 — Plano de avanço por marcos

### Marco 0 — Preservar o laboratório PicoRV32

**Situação:** concluído.

O laboratório demonstra memória, `valid/ready`, byte strobes, testbenches unitários,
CPU + memória, startup assembly, programa C, linker, ELF/BIN/HEX, `tohost`, Makefile,
Yosys e uma run LibreLane de referência. Ele permanece apresentável em
`experiments/picorv32-learning/`; não deve ser apagado nem transformado no SoC oficial.

### Marco 1 — Reproduzir hoje o Croc com firmware

**Objetivo de hoje:** alcançar no Croc, no mínimo, a cadeia funcional demonstrada no
PicoRV32.

#### 1.1 Inventário

- confirmar revisão Croc/CVE2;
- localizar top RTL, testbench, VIP, linker, firmware e filelist;
- registrar Bender, simulador e toolchain RISC-V;
- obter do João o comando e os arquivos exatos do teste que passou.

#### 1.2 Firmware

- compilar um programa C conhecido;
- verificar ISA e ABI;
- gerar ELF, map e HEX;
- confirmar que a imagem cabe na SRAM e começa em `0x1000_0000`;
- localizar entrada e mecanismo de EOC.

#### 1.3 Simulação

- elaborar o top original;
- carregar o HEX pela tarefa JTAG existente;
- liberar o CVE2;
- observar execução, UART e `CORESTATUS`;
- terminar automaticamente com PASS/FAIL/timeout.

#### 1.4 Automação mínima

Somente depois do comando direto passar:

- criar ou adaptar um alvo Makefile curto;
- manter build e logs fora do Git;
- retornar código diferente de zero em falha;
- registrar apenas a evidência essencial.

**Porta de saída de hoje:** um comando reproduzível executa firmware C no CVE2,
apresenta a saída esperada, recebe EOC com retorno zero e termina com `exit=0`.

Não fazem parte deste marco: aumentar SRAM, mudar OBI, criar periféricos, modificar o
ADC ou executar LibreLane.

### Marco 2 — Consolidar o ambiente de DV

- incorporar o ambiente já desenvolvido por João;
- comparar a execução que passou com o histórico de instrução ilegal;
- documentar a causa da diferença;
- executar `helloworld` e testes Croc individualmente;
- testar reset, falha deliberada e acesso não mapeado;
- manter um smoke rápido e uma regressão completa.

**Porta de saída:** Croc `SMOKE-PASS` com revisão, comando, firmware, critério e log
reproduzíveis em outra máquina.

### Marco 3 — Integrar SRAM lógica de 64 KiB

- definir largura, profundidade, byte enables, latência e bancos;
- implementar `soc_sram_wrapper` com modelo comportamental;
- atualizar mapa, linker e parâmetros a partir da mesma decisão;
- testar bordas dos bancos, colisões, backpressure e endereço inválido;
- provar que o firmware continua terminando corretamente.

**Porta de saída:** firmware executa pelo OBI real usando 64 KiB lógicos, com testes
determinísticos da memória.

### Marco 4 — Exercitar os periféricos

Ordem: `soc_ctrl`/EOC, UART, timer/CLINT, GPIO e depois registradores do ADC. Para
cada bloco, testar reset, reads, writes, byte enables, status, interrupções e endereço
inválido, primeiro no bloco e depois por firmware no top.

**Porta de saída:** firmware usa SRAM, UART e pelo menos mais um periférico; o mesmo
padrão é então aplicado ao ADC digital.

### Marco 5 — Integrar SRAM física

- selecionar/gerar bancos OpenRAM/SKY130;
- validar Verilog, SPICE, Liberty, LEF e GDS;
- concluir DRC e LVS dos cortes usados;
- conectar macros somente pelo wrapper;
- verificar máscara, latência e portas;
- provar que a SRAM não virou flip-flops;
- preservar pontos para MBIST futuro sem implementar DFT agora.

**Porta de saída:** modelo funcional e macro físico possuem o mesmo contrato e todas
as vistas exigidas pelo fluxo.

### Marco 6 — Regressão e síntese

- lint/elaboração;
- testes unitários, OBI, memória e software-driven;
- reset, timeout, erros e interrupções;
- top/filelist sem testbench;
- clocks, reset e SDC explícitos;
- zero células não mapeadas e latches inesperados;
- warnings classificados e síntese SKY130 reproduzível.

**Porta de saída:** regressão retorna PASS/FAIL e a síntese gera netlist, SDC e
relatório explicáveis.

### Marco 7 — Integração física

- fixar UNIC-CASS, LibreLane, PDK e biblioteca;
- integrar SRAM, ADC e pads com vistas corretas;
- floorplan, macros, PDN, placement, CTS e routing;
- STA multicanto e extração parasitária;
- antena, Magic/KLayout DRC, XOR e Netgen LVS;
- fechar setup, hold, slew, capacitância e fanout.

**Porta de saída:** GDS reproduzível com verificações funcionais, temporais, elétricas
e físicas aprovadas nos critérios definidos.

### Marco 8 — Recursos posteriores

Somente após o baseline: boot autônomo se necessário, UPF, isolamento, retenção,
power/clock gating, scan, ATPG, DFT, MBIST e análises finais de potência/IR drop. DFT
está sem responsável ativo e não bloqueia os marcos anteriores.

## 6 — Cronograma até dezembro

| Período | Entrega principal |
| --- | --- |
| 12–16 de outubro | Croc executando firmware com PASS reproduzível |
| 19–30 de outubro | DV consolidado e SRAM lógica de 64 KiB |
| 2–13 de novembro | UART, timer/GPIO e contrato digital do ADC |
| 16–27 de novembro | SRAM física qualificada e integrada |
| 30 de novembro–11 de dezembro | regressão, síntese e integração física |
| restante de dezembro | correções, evidências e demonstração final |

Se houver atraso, reduzir escopo periférico é preferível a trocar novamente CPU,
barramento ou metodologia. O mínimo demonstrável permanece CPU + SRAM + firmware +
OBI + periférico + teste autochecking.

## 7 — Equipe e hand-offs

| Responsável | Trilha |
| --- | --- |
| Luiz | liderança técnica, RTL, síntese, arquitetura e integração |
| João | DV, monitor, scoreboard, timeout, UART e regressão |
| Luccas | PD, SRAM, macros e implementação física |
| Carlos | AMS, ADC, modelo, caracterização e macro |
| não atribuído | DFT, adiado até o baseline funcional |

Nenhuma trilha deve manter uma cópia incompatível do mapa, parâmetros da SRAM ou
protocolo de PASS/FAIL.

## 8 — Critério para subir à `main`

A integração pode ser proposta quando:

1. revisão Croc/CVE2 está registrada;
2. firmware C é construído de forma reproduzível;
3. JTAG carrega SRAM e CVE2 executa;
4. UART e outro periférico são acessados pelo OBI real;
5. EOC e timeout produzem PASS/FAIL determinístico;
6. SRAM de 64 KiB possui testes próprios;
7. regressão passa no UNIC-CASS;
8. síntese não tem células não mapeadas, latches inesperados ou SRAM em FFs;
9. comandos, versões, limitações e evidências estão documentados;
10. o laboratório PicoRV32 permanece preservado.

## 9 — Política entre branches

`AGENTS.md` e este arquivo são direção global do projeto. Devem manter o mesmo
conteúdo nesta branch e na `main`. A atualização será um commit documental isolado,
levado à outra branch por merge ou `cherry-pick`, evitando duas arquiteturas.

Resultados específicos do PicoRV32 permanecem em seu laboratório. Resultados Croc
devem registrar entrada, comando, saída essencial, resultado e limitação sem versionar
builds ou logs volumosos.

## 10 — Referências principais

- [Croc](https://github.com/pulp-platform/croc)
- [CVE2](https://github.com/openhwgroup/cve2)
- [OBI](https://github.com/openhwgroup/obi)
- [Ibex](https://github.com/lowRISC/ibex)
- [PicoRV32](https://github.com/YosysHQ/picorv32)
- [OpenRAM](https://github.com/VLSIDA/OpenRAM)
- [SKY130 SRAM macros](https://github.com/VLSIDA/sky130_sram_macros)
- [cocotb](https://docs.cocotb.org/)
- [UNIC-CASS — criar e simular](https://unic-cass.github.io/training/4.1-create-design-and-simulate.html)
- [UNIC-CASS — LibreLane](https://unic-cass.github.io/training/4.2-implementation-using-librelane.html)
- [EnICS rtl2gds-demo](https://github.com/enics-labs/rtl2gds-demo)

O fluxo didático do PicoRV32 permanece em [`firmware-flow.md`](firmware-flow.md).
