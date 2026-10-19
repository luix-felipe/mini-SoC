# Integração PicoRV32, memória e ADC — guia de bancada

> 2026-10-19. Implementação experimental na branch `feature/soc-integration-bringup`.
> Interfaces e mapa abaixo são **PROPOSTAS**, não contratos aprovados de SRAM/AMS.
> Documentação pode ser compartilhada com main antes da promoção do código.

## 1. O que está implementado

O laboratório `picorv32_system` permanece intacto. O novo `chipus_soc` usa a CPU
oficial RV32I e um subsystem pequeno, sem SPI, UART, matriz ou infraestrutura Caravel.
Não reescrevemos ALU, decoder ou registradores da CPU.

```text
sw/common/integration_start.S + sw/tests/integration/test.c
                  + mapa gerado/link.ld -> ELF -> BIN -> HEX
                                                        |
sim/tb/chipus_sim_harness (preload SOMENTE na simulação)   |
├── chipus_soc                                           |
│   ├── picorv32 upstream                                |
│   └── chipus_subsystem                                 |
│       ├── native_sram_bridge ── req/rsp ── sram_protocol_model
│       ├── adc_registers ── start/done/data ── adc_protocol_model
│       └── tohost e diagnóstico bus_fault
└── clock/reset dirigidos pelo TB SV OU pelo pyUVM, não pelos dois
```

`chipus_soc` é o top DIGITAL com portas externas para os adaptadores SRAM/ADC.
Os dois modelos não entram em `rtl/integration.f` nem na síntese.
Não existe ainda top físico instanciando os macros reais de Lucas/Carlos.

## 2. Referências e proveniência

| Origem fixa | Uso neste trabalho |
| --- | --- |
| [PicoRV32 ef203c2](https://github.com/YosysHQ/picorv32/tree/ef203c2b0a3fb793280f5114941416c425c5b461) | `picorv32.v` referenciado diretamente, licença ISC e cabeçalho preservados |
| [PicoSoC/picosoc.v](https://github.com/YosysHQ/picorv32/blob/ef203c2b0a3fb793280f5114941416c425c5b461/picosoc/picosoc.v) | referência conceitual para decode nativo, multiplexação de resposta e separação CPU/memória/periféricos |
| PicoSoC `simpleuart.v`, `start.s`, `sections.lds`, `firmware.c` na mesma revisão | referências para MMIO e coerência entre boot, software e mapa; não adotamos seu boot SPI/FPGA |
| [Caravel 542aeb2](https://github.com/dblimbrick/picoRV32_caravel/tree/542aeb2cf1f6e0ca1b4d414eb104ac9b5b607fde) | `picorv32_soc.v`, `memory_macro.v`, `user_project_wrapper.v`: referência de separação; NÃO copiamos ACK defeituoso, reset conflitante, DFFRAM nem seu core modificado |
| NoX revisão `bb724edabec71ce1db125da53c98c1deed7e8a08`, `sw/bootloader/scripts/freedom-bin2hex.py` | conversor externo já usado no laboratório, sem cópia; não é uma dependência do RTL |
| [pyUVM](https://github.com/pyuvm/pyuvm), pacote 3.0.0 | API de sequencer/driver/analysis FIFO/scoreboard, exemplo TinyALU como referência metodológica |
| [cocotb 1.9.2 Runner](https://docs.cocotb.org/en/v1.9.2/runner.html) | compilar e executar o harness com Icarus |

Todo novo glue RTL, firmware, gerador e teste é implementação local CHIPUS, com
comentários breves de origem nos arquivos. Não houve alteração dos clones upstream.
O repositório Caravel tem licença raiz Apache-2.0 e dependências com licenças próprias;
como não importamos seu RTL, não agregamos essas dependências ao projeto.
Não confundir referências estudadas com subsistemas upstream já qualificados.

## 3. Mapa de bancada, não mapa final do produto

A fonte é `rtl/integration_map.json`. `sw/scripts/prepare_integration.py` gera
`build/integration/map.vh`, `map.h` e `link.ld`, evitando três mapas independentes.
Alterar esse JSON requer revisar o contrato, os testes e o tamanho do firmware.

| Região/endereço | Contrato experimental |
| --- | --- |
| `0x00000000..0x00000fff` | RAM unificada 4 KiB; código/dados/pilha; reset PC=0 |
| últimos 512 bytes da RAM | reservados no linker para pilha descendente; não mede uso dinâmico |
| `0x10000000` | tohost R/W, strobes por byte; escrita marca conclusão do teste |
| `0x20000000` | ADC CONTROL: bit0 START, bit1 CLEAR, leitura zero |
| `0x20000004` | ADC STATUS RO: bit0 busy, bit1 done sticky, bit2 overrun sticky |
| `0x20000008` | ADC DATA RO: última amostra, zero-extend para 32 bits |
| `0x2000000c` | reservado, retorna erro |
| demais regiões | resposta com dado zero, `bus_error` e `bus_fault` sticky |

Endereços na interface são bytes, alinhados em palavras; strobes selecionam os
bytes. A CPU faz o alinhamento dos acessos byte/halfword. Bus de teste desalinhado
gera erro. Buscas de instrução em MMIO não são permitidas.

O PicoRV32 nativo não tem entrada de erro de bus: este diagnóstico **não é uma
exceção RISC-V**. O TB reprova fault inesperado. A política do produto (trap,
interrupção, reset, registro de erro) precisa ser acordada. O baseline antigo ainda
espera até timeout em endereço não mapeado; somente o novo subsystem tem esta política.

## 4. Entrega para Lucas: memória

`native_sram_bridge.sv` mantém uma transação pendente. Do lado da CPU:
`valid/ready`, endereço, dado e strobes nativos. Do lado do backend proposto:

| Sinal | Significado na borda de subida |
| --- | --- |
| `sram_req` | pulso de requisição; o backend deve aceitar nesta borda |
| `sram_addr` | índice de palavra, 10 bits nesta configuração |
| `sram_wdata`, `sram_wstrb` | dados e máscara de bytes; máscara zero = leitura |
| `sram_rsp_valid` | resposta em ciclo posterior, uma vez por pedido, também para escrita |
| `sram_rsp_data` | dado válido da leitura; escrita pode retornar dado ignorado |

Não há ready de requisição: se a macro não puder aceitar quando solicitada,
o adaptador deverá armazenar o pedido ou o contrato precisará mudar.
`mem_ready` só aparece DEPOIS de receber a resposta. O reset síncrono ativo baixo
limpa o controlador e deve descartar respostas pendentes no backend. Não apaga RAM.
Uma escrita já aceita não tem garantia de rollback por reset.

O modelo artificial responde com latência configurável, preserva dados e implementa
byte strobes. Ele envenena RAM inicialmente com `deadbeef` e carrega só o firmware.
Isso revela dependências indevidas de RAM inicialmente zerada.

**Lucas precisa fornecer:** revisão/origem, módulo/pinos, largura/profundidade,
clock/polaridades, latências, quantidade de portas, máscaras, modelo Verilog,
Liberty/cantos, LEF/GDS e conexões de alimentação. Criar então um adaptador para
esses pinos reais, testar com o modelo real e instanciar o macro no top físico.
Sem byte enables, read-modify-write exige controle adicional; não ligar strobes
diretamente a uma máscara de significado diferente.

Importação OpenROAD e pendências DRC/LVS continuam sendo atividades externas em
andamento, não resolvidas por estes testes.

## 5. Entrega para Carlos: proposta ADC

`adc_registers.sv` emite START por um ciclo e espera DONE. Durante busy, novo START
é ignorado e marca overrun. START aceito limpa done; CLEAR limpa done/overrun sem
cancelar conversão. Conclusão tem prioridade sobre CLEAR, captura a amostra e
limpa busy. DATA permanece até a próxima conclusão. Só o strobe do byte baixo
atinge START/CLEAR; escrita em STATUS/DATA e offset reservado gera erro.

Proposta atual: 10 bits e clock único; DONE/DATA já sincronizados e coerentes.
DONE é um pulso de um ciclo em resposta ao START, com DATA válido nesse ciclo.
Não há CDC implementado. Se Carlos usar outro clock, handshake de dados/CDC deve
ser acordado; sincronizar bits de uma amostra independentemente não resolve isso.
Reset reinicia controlador e modelo. Não há IRQ, calibração, tensão ou LDO inventados.

O modelo captura `sample_in` e responde após seis ciclos artificiais. **Não são seis
ciclos SAR reais nem uma simulação analógica.** A fixture `0x155` é digital.
Carlos deve confirmar/substituir portas, largura, clocks, reset, aceitação,
disponibilidade da amostra e semântica dos estados antes de promover esta proposta.

## 6. Entrega para João: testes e pyUVM

`chipus_sim_harness.sv` não gera clock/reset nem encerra a simulação. `WITH_CPU=0`
conecta o driver diretamente ao MESMO subsystem; `WITH_CPU=1` usa a CPU real.
Monitores expostos pelo harness são instrumentação de simulação, não portas de chip.

| Teste | O que verifica |
| --- | --- |
| `tb_chipus_bus.sv` | memória, máscaras, limites, erros, MMIO não executável, RO, ADC busy/overrun/clear, dado estável, stall sem ACK antecipado/duplicado e reset pendente |
| `tb_chipus_soc.sv` | firmware real, monitor de estabilidade do bus, trap/fault, quatro amostras, timeout |
| cenários `reset`, `reset_adc` | reinício com leitura SRAM pendente ou conversão ADC em andamento |
| `illegal` | instrução injetada ilegal deve gerar trap na configuração sem IRQ |
| `unmapped` | programa injeta leitura inválida; deve produzir bus_fault |
| `adc_timeout` | ADC não responde; firmware deve retornar exatamente código 20 |
| `checker_fail` | firmware mutado escreve 2; MESMO checker positivo deve falhar; script exige diagnóstico específico e saída não zero |
| pyUVM `BusTest` | sequencer, driver e scoreboard TLM: 58 transações verificadas, seed local fixa, strobes/limites/ADC/erros |
| pyUVM `FirmwareTest` | CPU executa firmware; monitora controle conhecido, estabilidade durante espera, transações e quatro conversões |

Isso é uma base para João ampliar. Não há cobertura completa RV32I, cobertura
funcional fechada, regressão analógica, formal ou teste com macro física.

## 7. Comandos: origem, entradas, resultado

Entrada didática preferida: `make doctor`, `make list`, `make run`, `make wave`
e `make regression`. Ver [guia do painel](commands.md). O catálogo
`sim/tests.json` aponta para as MESMAS receitas abaixo; os alvos antigos continuam
válidos. `make test` permanece somente o baseline, não a regressão completa nova.
O painel acrescenta logs de compilação/runtime e `build/summary.json` com hashes
locais e resultado por etapa. Não altera arquitetura nem critérios dos testbenches.

Executar na raiz de `mini-SoC`, no Docker `chipus/unic-cass-tools:1.1.0-riscv`.
Receitas em `sim/integration.mk`, incluídas pelo Makefile raiz. `make -nB <alvo>`
mostra os comandos sem executar. Trocar host/Docker exige reconstruir com `-B`:
arquivos vvp podem embutir caminhos de bibliotecas específicos do ambiente.

| Comando | Entradas e resultado esperado |
| --- | --- |
| `make sim-upstream-ez` | TB e CPU oficiais -> vvp em build/; log de fetch/read/write, sem autocheck |
| `make firmware-integration` | startup + teste C + JSON -> ELF/BIN/HEX em build/integration/ |
| `make sim-bus` | subsystem + modelos + TB -> PASS unitário |
| `make sim-integration` | firmware + CPU/subsystem/modelos -> tohost=1 e quatro conversões |
| `make sim-integration VVP_ARGS=+vcd` | mesmo teste e waveform build/integration/soc.vcd |
| `make test-integration` | bus + CPU + cenários, incluindo FAIL deliberado verificado |
| `make -B test-all` | reconstrói baseline preservado e integração, sem instalar dependências |
| `make setup-dv` | pip instala versões fixadas SOMENTE em build/dv-python/; requer rede |
| `make test-pyuvm` | cocotb/Icarus + dois testes pyUVM; XML em build/pyuvm-{bus,cpu}/ |
| `make lint-integration` | Verilator lê RTL digital; deve terminar sem avisos/erros locais |
| `make synth-check` | Yosys lê a mesma lista digital, exclui modelos/TB, verifica hierarquia e gera netlist JSON genérica |

O Docker existente não traz pyUVM/cocotb nem ensurepip. `setup-dv` usa instalação
local pip, sem sudo; os pacotes persistem no diretório compartilhado ao reabrir o
container. Não reutilizar seus binários Python em outra versão de Python/máquina;
usar um build novo/reinstalar os requisitos. `make clean` também remove esses pacotes.

Logs de runtime em `build/logs/`. `sim/run.sh` usa pipefail; falha não é escondida
por tee. O runner pyUVM confere o XML e falha se faltar teste ou houver reprovação.
Se quiser gravar toda a compilação e o runtime, usar `make test-all > build/logs/regression.log 2>&1`.

## 8. Firmware e boot: limitação importante

O novo startup configura a pilha, inicializa s0 (frame pointer salvo pelo C -O0),
zera .bss, chama main e envia o retorno a tohost.
.data vem do HEX já carregado na RAM pelo TB. O teste verifica .data/.bss, padrões,
strobes de byte, gravação de amostras e polling ADC limitado. Compilação RV32I/ILP32,
sem bibliotecas C e sem extensões M/C/IRQ; código não foi otimizado para performance.
O novo firmware não exige gerar ROM para executar. A referência `gen_rom.py` segue
disponível no laboratório original, mas sua ROM não está instanciada neste top.

**Preload não é boot de silício.** Antes de produto, escolher ROM/loader/acesso
externo, adaptar linker/startup (inclusive cópia de .data se ROM/RAM separadas),
e testar o mesmo caminho que será utilizado no chip.

## 9. Critério de promoção

Agora: integração funcional **experimental com modelos**, sem congelar arquitetura.
Para promover ao produto: revisão de mapa e contrato, modelos reais SRAM/ADC,
adaptadores/top físico, boot definido e regressão pela mesma configuração.

`synth-check` usa portas externas para memória e ADC. Não infere uma SRAM grande,
não conta área/timing dos macros e não é síntese tecnológica SKY130. Não produz
P&R, STA multicanto, DRC, LVS, antena, DFT ou signoff.

## 10. Evidência executada em 2026-10-19

Ambiente: Docker derivado UNIC-CASS, GCC RISC-V 10.2.0, Icarus 13.0 devel,
Verilator 5.026, Yosys 0.44. pyUVM 3.0.0, cocotb 1.9.2 e find-libpython 0.5.1
instalados localmente, não globalmente. Todos os comandos finais abaixo saíram zero.

| Execução | Resultado |
| --- | --- |
| `make -B test-all` | baseline 386 ciclos; bus unitário PASS; novo firmware tohost=1, 4 conversões, 8516 ciclos |
| reset durante acesso SRAM / ADC | ambos reiniciaram e concluíram o firmware |
| instrução ilegal / acesso inválido | trap em 9 ciclos / bus_fault em 22 ciclos |
| ADC sem resposta | firmware retornou exatamente 20 em 23237 ciclos |
| checker com firmware mutado | simulador falhou com `tohost=2`; runner reconheceu o motivo esperado |
| `make test-pyuvm` | BusTest: 58 transações; FirmwareTest: 11037 ciclos, 1280 transações, 4 conversões; 2 testes PASS |
| `make lint-integration` | elaboração/lint do top digital, sem erro ou warning nessa invocação |
| `make synth-check` | hierarquia e check genérico: zero problemas; netlist JSON em build/synth/ |
| `make sim-upstream-ez` | fonte oficial intocada, log de fetch/read/write e término normal; sem autocheck |
| `make sim-integration VVP_ARGS=+vcd` | PASS; waveform das fronteiras de integração, aproximadamente 634 KiB |

Os ciclos diferem porque o TB SV usa backend SRAM LATENCY=2 e pyUVM usa 4.
Firmware novo: 736 bytes de text + 4 de data, 80 de bss; imagem BIN 740 bytes,
HEX 185 palavras. Um monitor estrito detectou um spill de s0 ainda indefinido
na pilha; o novo startup passou a inicializar s0 explicitamente para tornar esse
dado determinístico, sem exigir reset de todos os registradores da CPU.
O detector X/Z usa lógica de quatro estados no SV e resolvibilidade no pyUVM;
as verificações não foram desligadas para obter aprovação.

Classificação: **SMOKE-PASS experimental da integração com modelos**.
Macro SRAM real, ADC analógico, boot de produto, cobertura ISA completa e signoff
continuam sem comprovação por esta rodada.
