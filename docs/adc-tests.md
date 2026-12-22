# Testes do SAR ADC e captura digital

Atualização de 2026-12-21. O modelo SAR foi integrado ao PicoRV32 e os testes
de IRQ e de média móvel passaram. Veja os [resultados integrados](evidence/system/README.md).
Os ensaios elétricos e isolados abaixo registram a qualificação anterior à integração.

Consolidação em 2026-11-30 para o repasse ao novo orientador. Luiz executou os
ensaios abaixo e enviou medições, gráficos e logs durante o laboratório.
Esta atualização registra essas evidências sem executar novamente as simulações.

Na etapa de 30/11, os caminhos exercitados eram a simulação elétrica/mista do
SAR no Ngspice e o teste digital isolado do capturador no Icarus.

## 1. Origem e adaptações do SAR

Fonte: [efabless/sky130_cw_ip](https://github.com/efabless/sky130_cw_ip),
revisão `9f21b1c5f3ec63a3006bba63fbe757b25f3bd55b`, licença Apache-2.0
conforme `LICENSE` do clone. Caminho local: `../ip-candidates/analog/sky130_cw_ip`.
O exemplo usado é `xschem/tb/sar_10b/tr_sar.sch`.

| Problema encontrado | Adaptação local |
| --- | --- |
| Includes de células em organização antiga `cells/...` | Carregamento da biblioteca agregada `sky130_fd_sc_hd.spice`. |
| Caminhos Tcl chegando literalmente ao Ngspice | `DESIGN_PATH` baseado na pasta do xschemrc e includes resolvidos; bibliotecas derivadas de `PDK_ROOT` e `PDK`. |
| Corner antigo | Seleção `.lib .../libs.tech/ngspice/sky130.lib.spice tt`. |
| Símbolos de `sky130_primitives/` ausentes | Referências atualizadas para `sky130_fd_pr/`; netlist recuperou 2 MOS no latch, 11 no comparador e 16 no trim. |
| Convenção dos vetores e resultado desconectado | Nomes `_0_` etc. alinhados aos adaptadores XSPICE, resultado declarado como saída e ligado às portas externas. |
| Definição `BUF` terminava como `NOT` | Corrigido para `.ENDS BUF`. |
| Expressões `vsigp`/`vsign` com aspas e chaves juntas | Removidas as aspas; mantidas as expressões com chaves. |
| Inicialização pessoal do Ngspice apontava ao IHP | Luiz selecionou `~/.spiceinit -> /opt/pdks/sky130A/libs.tech/ngspice/spinit` no contêiner. |

As adaptações dos fontes estão preservadas em
[sky130_cw_ip-uniccass.patch](../patches/sky130_cw_ip-uniccass.patch).
O patch também inclui o relatório `CHIPUS-ADAPTATION.md`, que é o checkpoint
histórico da adaptação inicial; os resultados posteriores estão nesta página.
O arquivo do teste ficou salvo com `vin=-0.9`, último ponto exercitado.
O patch não altera arquivos do PDK nem persiste a seleção de `.spiceinit` na imagem.

## 2. Condições e resultados elétricos observados

Ambiente usado: Docker `chipus/unic-cass-tools:1.1.0-riscv`, PDK `sky130A`
em `/opt/pdks`, corner `tt`, Ngspice 44.2 conforme a saída enviada.
Testbench: alimentação analógica/digital de 1,8 V, `cal=0`, clock de 1 MHz,
modo comum `vcm=0.9`, análise até 25 us, medições dos bits em 23,4 us.

As fontes usam:

```spice
.param vcm=0.9
.param vsigp={vcm + vin/2}
.param vsign={vcm - vin/2}
```

| `vin` diferencial | `vinp` medido | `vinn` medido | Resultado `[9:0]` | Decimal | `valid` em 23,4 us |
| --- | --- | --- | --- | --- | --- |
| −0,90 V | 0,45 V | 1,35 V | `0011111111` | 255 | 1,2 V, alto |
| 0 V | 0,90 V | 0,90 V | `0111111111` | 511 | 1,2 V, alto |
| +0,90 V | 1,35 V | 0,45 V | `1100000000` | 768 | 1,2 V, alto |

Na waveform compartilhada do ensaio central, `en` sobe aproximadamente em
5 us, o clock começa em 10 us, `en` desce em 20 us e `valid` fica alto
aproximadamente entre 23 e 24 us. Essas condições descrevem o testbench,
não um contrato definitivo de latência ou de pulsos para a macro do produto.
Os 1,2 V dos bits e de valid vêm dos adaptadores XSPICE; não são uma
especificação elétrica comprovada da interface da futura macro.

As medições e o término `Simulation Finished` demonstram conversões observadas
nestes três pontos. Não há checker analógico automático, caracterização de
INL/DNL, ENOB, ruído, faixa completa, PVT ou pós-layout concluída neste trabalho.
Não foi registrado um exit de shell para os ensaios elétricos; não atribuir exit=0.
Os avisos de multiplicador `m` e de `run` sem análise declarada permanecem
registrados nas saídas enviadas; a análise transitória e as medições ocorreram.

## 3. Interface identificada

| Sinal do SAR completo | Sentido | Função observada |
| --- | --- | --- |
| `clk` | top digital para ADC | Clock fornecido pelo testbench. |
| `rstn` | top digital para ADC | Reset ativo em zero. |
| `en` | top digital para ADC | Solicitação/habilitação fornecida pelo testbench. |
| `cal` | top digital para ADC | Calibração, mantida em zero nestes ensaios. |
| `valid` | ADC para top digital | Indicação de resultado válido. |
| `result[9:0]` | ADC para top digital | Resultado paralelo de dez bits. |

`vinp`, `vinn` e alimentações são conexões analógicas. O módulo upstream
`verilog/sarlogic/sarlogic.v` contém somente o controlador SAR: `comp`, `ctlp`,
`ctln`, `sample`, `clkc`, `trim` e `trimb` conectam blocos internos do ADC.
Instanciá-lo sozinho não instancia o ADC completo.

Há uma diferença a resolver: o Verilog consultado retém `valid` até outra
solicitação/reset; o modelo digital SPICE usado apresentou um pulso.
Não se demonstrou equivalência entre eles. Também é necessário confirmar
com Carlos qual revisão/interface corresponde à macro que será entregue.

## 4. Capturador digital local

Fontes do projeto:

- [adc_result_capture.sv](../rtl/peripherals/adc_ctrl/adc_result_capture.sv).
- [tb_adc_result_capture.sv](../sim/tb/tb_adc_result_capture.sv).

O bloco guarda a última amostra e uma flag `done`. O reset síncrono ativo
em zero limpa as duas saídas; `clear_done` limpa somente a flag. Uma captura
simultânea tem prioridade sobre a limpeza. O teste supõe entradas síncronas
ao mesmo clock e não implementa sincronização entre domínios.

Executar no Bash do Docker, na raiz de mini-SoC:

```bash
mkdir -p build
iverilog -g2012 -s tb_adc_result_capture \
  -o build/tb_adc_result_capture.vvp \
  rtl/peripherals/adc_ctrl/adc_result_capture.sv \
  sim/tb/tb_adc_result_capture.sv
```

Somente se a compilação terminar sem erro:

```bash
vvp -N build/tb_adc_result_capture.vvp
echo "exit=$?"
```

`iverilog` compila os dois fontes; `-s` escolhe o topo. `vvp` executa a
simulação, e `echo` deve vir imediatamente depois para mostrar seu retorno.
Este teste ainda não faz parte do alvo `make test`.

Saída enviada por Luiz tanto no host/WSL quanto no Docker:

```text
[PASS] reset inicial: sample=0 done=0
[PASS] sem captura quando valid=0: sample=0 done=0
[PASS] captura da amostra: sample=511 done=1
[PASS] retencao depois do pulso: sample=511 done=1
[PASS] limpeza somente de done: sample=511 done=0
[PASS] captura tem prioridade: sample=768 done=1
[PASS] reset depois da captura: sample=0 done=0
[PASS] ADC_RESULT_CAPTURE: todos os testes passaram
sim/tb/tb_adc_result_capture.sv:95: $finish called at 9000000 (1ps)
exit=0
```

Término em 9 us simulados. O TB aplica dados digitais conhecidos: não executa
o circuito analógico e não valida a conversão ao testar o capturador.

## 5. Repasse das adaptações para outra máquina

Os IPs são clones externos; não acompanham automaticamente o Git de mini-SoC.
O preparador atual de workspace obtém apenas PicoRV32 e NoX. Para o ADC,
os comandos abaixo são instruções de reprodução, não novas execuções de ensaio.

No host, a partir da raiz de mini-SoC, obtenha um clone novo caso ainda não exista:

```bash
git clone https://github.com/efabless/sky130_cw_ip.git \
  ../ip-candidates/analog/sky130_cw_ip
git -C ../ip-candidates/analog/sky130_cw_ip checkout --detach \
  9f21b1c5f3ec63a3006bba63fbe757b25f3bd55b
```

Não usar checkout/reset sobre o trabalho de um colega. Para um clone existente,
primeiro conferir revisão e alterações locais. Em um clone limpo na revisão acima:

```bash
adc_patch_file="$PWD/patches/sky130_cw_ip-uniccass.patch"
git -C ../ip-candidates/analog/sky130_cw_ip apply --check "$adc_patch_file"
```

Se a conferência passar, aplicar uma única vez:

```bash
git -C ../ip-candidates/analog/sky130_cw_ip apply "$adc_patch_file"
```

O patch foi conferido nesta consolidação em uma cópia temporária dos oito fontes
da revisão original: aplicou sem conflitos e reproduziu os oito arquivos atuais
e o relatório de adaptação, byte a byte. Isso verifica o repasse, não o ADC.

No Docker, com `PDK_ROOT=/opt/pdks` e `PDK=sky130A`, conferir
`readlink "$HOME/.spiceinit"`. Neste laboratório foi necessário selecionar:

```bash
ln -sfn "$PDK_ROOT/$PDK/libs.tech/ngspice/spinit" "$HOME/.spiceinit"
```

Isso substitui o link pessoal no contêiner atual, não o arquivo do PDK.
Depois abrir o Xschem com a configuração do projeto:

```bash
cd ~/shared/chipus-soc/ip-candidates/analog/sky130_cw_ip/xschem
\xschem --rcfile ./xschemrc tb/sar_10b/tr_sar.sch
```

O prefixo `\` evita o alias que selecionava apenas o xschemrc do PDK.
Para testar outro ponto, editar `.param vin` no bloco NGSPICE do esquemático,
salvar, gerar Netlist e executar Simulate. `.param` não é comando do prompt
interativo. Se editar pelo VS Code, recarregar o desenho sem sobrescrever
a edição do disco com uma versão antiga ainda aberta.

No prompt `ngspice ... ->`, consultar a análise já realizada:

```spice
meas tran vinp_check find v(vinp) at=23.4u
meas tran vinn_check find v(vinn) at=23.4u
print d0 d1 d2 d3 d4 d5 d6 d7 d8 d9
meas tran valid_check find v(valid) at=23.4u
plot v(en) v(clk) v(valid)
```

## 6. Pendências para integração

### Importação e entradas do fluxo

- [ ] Rastrear o PicoRV32 do clone externo até a instância `u_cpu`. Identificar
  o caminho de `picorv32.v`, o comando que o fornece ao Icarus e a conexão das
  portas no topo. Explicar como outra máquina reproduz essa dependência.
- [ ] Listar as entradas de simulação RTL, síntese lógica e implementação física
  para o ADC. Identificar onde entram o modelo comportamental, a declaração da
  macro, as vistas físicas e o define de seleção, caso seja usado. Conferir a
  compatibilidade das portas entre as versões.

Roteiro com os arquivos reais do projeto em [Síntese lógica e implementação física](../flow/README.md).

### Contrato e conexão

- ADC e capturador ainda separados do `picorv32_system` e do firmware.
- Sem síntese local da lógica SAR/capturador ou qualificação física do ADC.
- Rever clock/reset, retenção de valid, aceitação de en e correspondência com Carlos.
- Definir níveis elétricos/CDC conforme o contrato real da macro.
- Tabela e RDL em [adc-regbank.md](adc-regbank.md) permanecem rascunhos.
  A proposta de endereços `0x20000000`, `0x20000004` e `0x20000008`, clock comum
  de 1 MHz e política de pedidos não foi aprovada antes da pausa de integração.
- Não há macro SRAM física integrada nem novos resultados de signoff.

O próximo passo é alinhar essas decisões com o novo orientador antes de alterar
o topo. As referências usadas e seus papéis estão em [references.md](references.md).

## 7. Dois pedidos após o reset — 2026-12-08

Luiz executou o testbench com pulsos de `en` em 14,25 e 39,25 us, duração
de 1 us e análise até 60 us. O reset foi liberado perto de 10 us. Os dados
da rodada foram copiados do contêiner, com o netlist correspondente, para
`build/adc/2026-12-08/`. As figuras abaixo foram reexportadas desse RAW.
A captura de tela enviada no chat foi usada como referência visual.

| Medida | Conversão 1 | Conversão 2 |
| --- | ---: | ---: |
| Subida de en em 0,5 V | 14,2505 us | 39,2505 us |
| Subida de sample em 0,6 V | 15,0075 us | 40,0075 us |
| Subida de valid em 0,6 V | 26,0075 us | 51,0075 us |
| Descida de valid em 0,6 V | 27,0065 us | 52,0065 us |
| en até valid | 11,757 us | 11,757 us |
| sample até valid | 11 us | 11 us |
| Duração de valid | 0,999 us | 0,999 us |
| Código mínimo/máximo no interior de valid | 255 / 255 | 255 / 255 |

Os tempos usam os limiares de observação indicados na tabela. `sample` marca
a amostragem interna. A entrada diferencial permaneceu em −0,9 V. A janela
verificada vai de 5 ns após a subida de valid a 5 ns antes da descida,
aproximadamente 0,989 us em cada conversão. Essa verificação observa os pontos
salvos do código digitalizado em 0,6 V. Os bits individuais permanecem no RAW
para examinar limites de estabilidade e transições. O contrato elétrico da macro,
setup/hold, CDC e comportamento sob outros pedidos continuam pendentes.

- [Controle, dois pedidos, sample e valid — PNG](evidence/adc-interface/2026-12-08/adc-interface-01-dois-pedidos-controle.png).
- [Controle — SVG](evidence/adc-interface/2026-12-08/adc-interface-01-dois-pedidos-controle.svg).
- [Código paralelo ao longo das conversões — PNG](evidence/adc-interface/2026-12-08/adc-interface-02-codigo-paralelo.png).
- [Código paralelo — SVG](evidence/adc-interface/2026-12-08/adc-interface-02-codigo-paralelo.svg).
- [Medições e hash dos dados de origem](evidence/adc-interface/2026-12-08/adc-interface-medicoes.json).

A expressão inicial de `adc_code` usava `>`, interpretado como redirecionamento
pelo console Ngspice. A expressão no testbench foi corrigida para `gt` e conferida
carregando o RAW existente, sem nova análise transitória. O pós-processamento
registrou código 255 nas duas conversões, com mínimo e máximo iguais nas janelas.
O log dessa conferência está em `build/adc/2026-12-08/pos-processamento-codigo.log`.

## 8. Primeira entrega do modelo funcional — 2026-12-08

Luiz autorizou implementar e executar modelo, wrapper e testbench com codigos
variaveis de dez bits. O modelo foi conectado ao capturador existente dentro
do TB. Classificacao: `SMOKE-PASS` funcional dirigido no WSL e no Docker.

### Roteiro de leitura do modelo à simulação

1. Em `sar_adc_model.sv`, comece em `module sar_adc_model` e siga o `case (state)`
   para ver quando o modelo aceita `en`, guarda os dez bits e apresenta `result`
   com `valid`. [Modelo funcional](../sim/models/sar_adc_model.sv)
2. Em `adc.f`, leia `+define+ADC_BEHAVIORAL_MODEL` como “defina esse nome para
   a compilação”. A linha `sim/models/sar_adc_model.sv` fornece ao Icarus o
   arquivo que contém `module sar_adc_model`. As demais linhas fornecem o
   wrapper, o capturador e o testbench. [Lista de fontes](../sim/filelists/adc.f)
3. Em `sar_adc_wrapper.sv`, leia o `ifdef ADC_BEHAVIORAL_MODEL` como “inclua
   este ramo se o nome estiver definido”. O ramo selecionado contém
   `sar_adc_model u_adc`. O Icarus liga essa instância à definição pelo nome
   do módulo, `sar_adc_model`. A conexão `.sample_code(sim_sample_code)` liga a
   entrada do modelo ao sinal do wrapper. [Wrapper](../rtl/analog/sar_adc_wrapper.sv)
4. Em `tb_sar_adc_model.sv`, encontre as instâncias `dut` e `u_capture`. Siga
   o código de 500 de `stimulus` até `sim_sample_code`, depois acompanhe `result`
   e `valid` do wrapper até o capturador. [Testbench](../sim/tb/tb_sar_adc_model.sv)

Na execução, `make sim-adc-model` chama o Icarus com `-f sim/filelists/adc.f`.
O `-f` carrega a lista e sua definição de compilação. Depois da compilação,
`sim/run.sh` chama o `vvp` para executar o `.vvp` gerado. Para ver a receita
completa no terminal, use `make -nB sim-adc-model` na raiz de `mini-SoC`.
[Receita no Makefile](../sim/Makefile) · [Script de execução](../sim/run.sh)

Dentro do wrapper, `u_adc` e o modelo quando o define esta ativo. A porta
`sim_sample_code` existe somente nesse modo e recebe o estimulo do TB.
Os pinos analogicos e de alimentacao permanecem na fronteira do wrapper;
o modelo recebe codigos e nao calcula tensoes ou consumo. Os niveis logicos
usados pelo TB nas alimentacoes apenas completam a conexao estrutural.

O outro ramo instancia `sar_10b`, com 21 nomes de pinos conferidos contra
`sky130_cw_ip/lef/sar_10b.lef`. Esse ramo precisa da declaracao/netlist externa
e das vistas entregues por AMS. A macro fisica ainda nao foi elaborada ou
integrada. O wrapper ainda nao foi conectado a `picorv32_system` nem incluido
em `rtl/files.f`; o teste tem sua propria lista de fontes.

### Contrato da versao inicial

- Clock unico de 1 MHz no TB, compartilhado com o capturador.
- Reset do modelo assincrono, ativo baixo, referenciado no controlador upstream;
  o capturador mantem seu reset sincrono. O TB mantem reset por varias bordas.
- Um ciclo de inicializacao depois de liberar reset.
- Pedido `en` de um ciclo, aceito em uma subida quando o modelo esta livre.
- A amostra auxiliar e guardada nessa borda. Mudancas posteriores do estimulo
  nao alteram a conversao em andamento.
- Onze ciclos da aceitacao ate a subida de `valid`, com resultado de dez bits.
- `valid` permanece alto por um ciclo. O capturador recebe esse dado na subida
  seguinte, quando observa o `valid` apresentado no ciclo anterior.
- O modelo conserva `result` ate outra conclusao ou reset. Essa escolha para
  periodos fora de `valid` e uma simplificacao funcional documentada.
- O modelo acusa com `$fatal` calibracao ativa, pedido fora do estado livre,
  controle X/Z ou amostra X/Z no instante da aceitacao. Essas rejeicoes delimitam
  os usos suportados pelo modelo; o comportamento da macro nesses casos depende
  de novos ensaios e contrato AMS.

O `sarlogic.v` upstream foi usado como referencia de funcionamento. Instanciar
seu controlador exigiria fornecer `comp` e resolver a diferenca de retencao e
temporizacao de `valid`. A primeira versao local reproduz o protocolo observado,
com onze ciclos, em vez de fixar 11,757 us desde um pedido em fase arbitraria.
O modelo nao representa INL/DNL, ruido, calibracao, PVT ou atrasos analogicos.

### Comandos e resultados

No Bash, a partir da raiz de `mini-SoC`, o comando direto de compilacao e:

```bash
iverilog -g2012 -s tb_sar_adc_model \
  -o build/tb_sar_adc_model.vvp -f sim/filelists/adc.f
```

`-g2012` seleciona SystemVerilog, `-s` escolhe o topo, `-o` define o executavel
e `-f` carrega a lista de fontes e seu define. O diretorio `build/` deve existir.
Para executar o teste e gerar o VCD opcional:

```bash
vvp -N build/tb_sar_adc_model.vvp +vcd
```

O Makefile disponibiliza as mesmas etapas com verificacao das ferramentas e log:

```bash
make sim-adc-model VVP_ARGS=+vcd
```

Na troca entre Docker e WSL, `make` compara os caminhos e as versões de
`iverilog` e `vvp` com o registro em `build/.icarus-toolchain`. A troca faz
recompilar o `.vvp` solicitado, que contém os caminhos das bibliotecas do
ambiente de compilação. Ao usar os comandos diretos, compile com `iverilog`
no mesmo ambiente em que vai executar `vvp`.

Para executar tambem as quatro falhas intencionais com verificacao do motivo:

```bash
make test-adc-model
```

O teste positivo passou com treze conversoes concluidas, uma abortada por reset
e termino em 214 us. A sequencia inicial foi
`500, 508, 496, 512, 504, 500, 508, 496`, seguida de `0, 1023, 255, 768`
e, depois do reset de uma conversao de `321`, uma conversao de `511`.
O monitor confere `valid` em todas as bordas e compara as saidas do capturador.
Foram testados captura inicial, mudanca de estimulo durante a conversao,
limpeza de `done`, prioridade da captura, reset em andamento e recuperacao.

`make test-adc-model VVP_ARGS=+vcd` passou no host e
`make -B test-adc-model VVP_ARGS=+vcd` passou no Docker, ambos com retorno zero.
Os casos `bad_expected`, `request_busy`, `calibration` e `unknown_code`
falharam com os motivos previstos; o alvo de regressao verificou cada um.
`make test` tambem passou no host, com quatro leituras da memoria e firmware
terminando com `tohost=1` em 386 ciclos.

- [Waveform do wrapper e capturador com codigos variaveis — PNG](evidence/adc-model/2026-12-08/adc-model-01-wrapper-captura-codigos-variaveis.png).
- [Waveform — SVG](evidence/adc-model/2026-12-08/adc-model-01-wrapper-captura-codigos-variaveis.svg).
- [Resumo dos testes](evidence/adc-model/2026-12-08/adc-model-resumo.log).
- [Metadados e hashes](evidence/adc-model/2026-12-08/adc-model-verificacao.json).

Logs completos ficam em `build/logs/adc-model*.log` e o VCD em
`build/tb_sar_adc_model.vcd`. Na entrega de 2026-12-12, o
[banco de registradores](adc-regbank.md) foi gerado e testado isoladamente.
A conexão ao topo, a IRQ 4 e o firmware de média móvel foram verificados em dezembro.
A avaliação de uma taxa periódica de amostragem, CDC e integração física
permanece no escopo de trabalhos futuros.
