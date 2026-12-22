# Síntese lógica e implementação física

Este diretório corresponde à etapa de hardware após a simulação funcional.

- `synth/`: seleção de fontes, bibliotecas e comandos de síntese lógica;
- `pnr/`: configuração LibreLane/OpenROAD, SDC, floorplan e integração de macros.

## Síntese do SoC com ADC — 2026-12-20

A simulação integrada executou o firmware de média móvel, com oito conversões
e cinco resultados corretos. A primeira síntese considera a lógica digital
externa às macros. `simple_memory` e `sar_10b` entram pelas declarações blackbox
de `flow/synth/`. A interface da memória ainda é a fronteira provisória de 4 KiB
do wrapper. A lógica interna da macro, sua área e seus atrasos ficam para quando
as vistas físicas correspondentes forem entregues.

Na raiz de `mini-SoC`, execute `make synth-generic` para a síntese genérica
no WSL ou `make synth` dentro do Docker SKY130A para executar também o mapeamento
tecnológico. O alvo usa `gen-adc-regbank` e a lista exclusiva
[`synth/system.f`](synth/system.f). Se for necessário regenerar o banco em uma
máquina nova, prepare o ambiente PeakRDL conforme [adc-regbank.md](../docs/adc-regbank.md).

O [script de síntese](synth/run.sh) prepara cópias dos dois arquivos gerados
pelo PeakRDL 1.3.1 em `build/synth/rtl/`. Os campos fixos das `struct` passam a
`struct packed` e os temporários locais de `always_comb` passam de `automatic logic`
a `logic`. Os acessos por nome são preservados. O Yosys 0.39 do WSL elaborou essas
cópias e o testbench isolado do banco passou no Verilator. Isso permite usar o
frontend disponível sem baixar o sv2v. A transformação se restringe aos arquivos
gerados, cujas versões e conteúdo devem ser conferidos caso a RDL evolua.

A regressão integrada da média móvel também passou com as cópias adaptadas,
reproduzindo os oito resultados brutos, as cinco médias e as latências do
teste funcional original. `make synth-generic` concluiu no WSL com zero
problemas estruturais, 8.587 células digitais genéricas e duas blackboxes.

Luiz executou `make synth` no contêiner SKY130A em 2026-12-20. O log da
síntese e a releitura da netlist registraram zero problemas estruturais.
Foram preservadas uma instância de `sar_10b` e uma de `simple_memory`.
O mapeamento produziu 7.069 células digitais, com área de 92.477,4432 µm²
(0,092477 mm²), dos quais 35.330,1344 µm² são elementos sequenciais.
As áreas das duas blackboxes são desconhecidas no relatório. A seleção de
236 nomes de células excluídas foi aplicada ao mapeamento. O ABC registrou
avisos de portas com múltiplas saídas e de rede combinacional; os checks
estruturais e as asserções de seleção foram aprovados.

O fluxo ativa `USE_ADC` e `USE_SRAM_WRAPPER`, lê a CPU upstream, elabora a
hierarquia, sintetiza e verifica a presença de exatamente uma instância de
cada blackbox. No Docker, o mapeamento usa a Liberty típica
`sky130_fd_sc_hd__tt_025C_1v80.lib` e aplica as listas `no_synth.cells` e
`drc_exclude.cells` da biblioteca. A netlist mapeada é reaberta com a Liberty
e as blackboxes para conferir conexões, hierarquia e células residuais.

| Artefato em `build/synth/` | Conteúdo |
| --- | --- |
| `synth-generic.ys` / `synth-sky130.ys` | Comandos efetivos do Yosys |
| `stat-generic.rpt` | Estatísticas das células genéricas |
| `stat-sky130.rpt` | Estatísticas de células e área digital mapeadas |
| `picorv32_system-generic.v` / `picorv32_system-sky130.v` | Netlists |
| `synth-sky130.log` / `check-netlist.log` | Logs do mapeamento e da verificação |
| `excluded-cells.txt` | Exclusões aplicadas do PDK |

O arquivo [`synth/constraints.sdc`](synth/constraints.sdc) registra o clock
comum de 1 MHz utilizado na simulação. O mapeamento lógico usa a Liberty típica.
A análise temporal com o SDC, a avaliação de frequência de amostragem, o
aumento do clock e a integração das vistas físicas ficam para as etapas seguintes.

## Como um IP externo entra no projeto

Obter, fornecer e instanciar são três passos diferentes:

1. **Obter o fonte.** O PicoRV32 fica no clone irmão
   `../ip-candidates/riscv/picorv32` por padrão. Registre URL e revisão para que
   outra pessoa possa preparar o mesmo workspace. A ferramenta precisa conseguir
   ler o arquivo, inclusive quando roda no contêiner.
2. **Fornecer o fonte à ferramenta.** O [Makefile da raiz](../Makefile#L17)
   define `PICORV32_RTL` a partir de `IP_CANDIDATES_DIR`. O
   [Makefile da simulação](../sim/Makefile#L31) passa `$(PICORV32_RTL)` ao Icarus
   junto com `-f sim/filelists/system.f`. Essa lista carrega as fontes locais de
   [`rtl/files.f`](../rtl/files.f) e o testbench de sistema.
3. **Instanciar no topo.** Em [`picorv32_system.sv`](../rtl/picorv32_system.sv#L27),
   `picorv32` é o nome do módulo declarado pelo fonte externo, `u_cpu` é o nome
   da instância e as ligações `.porta(sinal)` conectam a instância ao nosso RTL.
   A ferramenta resolve a instância durante a elaboração da hierarquia.
   A declaração e as dependências do módulo precisam estar entre as entradas da
   ferramenta ou em suas bibliotecas. A localização do clone é uma escolha do build.

A partir da raiz de `mini-SoC`, `make -n sim-system` mostra a receita que reúne
esses arquivos. Para apontar para outro workspace, passe
`IP_CANDIDATES_DIR=/caminho/ip-candidates` ao Make. O comando com `-n` mostra a
receita sem iniciar a simulação.

## Entradas da simulação, da síntese e da implementação física

| Etapa | Entradas principais | O que a ferramenta faz |
| --- | --- | --- |
| Simulação RTL | Topo, RTL próprio e de terceiros, modelos, testbench e defines. O TB carrega o `firmware.hex` em tempo de simulação. | Elabora a hierarquia do teste, aplica os estímulos e calcula as respostas. |
| Síntese lógica | Topo e RTL selecionados, defines e parâmetros, biblioteca Liberty das células digitais e declaração de portas das macros, quando usadas. As restrições de timing podem orientar o fluxo. | Converte a lógica digital em uma netlist de células e preserva as instâncias de macros. |
| Implementação física | Netlist sintetizada, SDC, vistas do PDK e das macros, e configuração de floorplan e alimentação. O LEF dá dimensões, pinos e obstruções. O GDS fornece a geometria final. Liberty ou vistas equivalentes permitem analisar timing quando disponíveis. | Posiciona as instâncias, distribui alimentação, faz o roteamento e monta o layout. |

Num fluxo integrado, o YAML pode receber o RTL e a ferramenta encaminha a netlist
gerada para o OpenROAD. O [`config.yaml` do laboratório AXI](../experiments/picorv32-learning/config.yaml)
mostra `VERILOG_FILES`, `PNR_SDC_FILE` e `SIGNOFF_SDC_FILE` em uma configuração já
usada. O backend do topo atual continua sendo a RAM comportamental.

### Seleção do modelo ou da macro

Uma diretiva `ifdef` seleciona qual trecho do fonte será lido de acordo com os
defines da compilação. No projeto, `-DUSE_SRAM_WRAPPER` seleciona a instância
do wrapper no [topo](../rtl/picorv32_system.sv#L81). Os arquivos usados nessa
ramificação continuam sendo fornecidos pelo comando de compilação e pelas listas.

Para o ADC, a proposta é usar o mesmo contrato de interface digital em dois
fluxos. Na simulação, fornecer o modelo comportamental e o TB. Na síntese do
topo, fornecer uma declaração compatível com as portas da macro física e manter
sua instância na netlist. A implementação física recebe as vistas correspondentes
à mesma macro. O `ifdef` pode selecionar a instância dentro de um wrapper, ou a
lista de fontes de cada fluxo pode fornecer o módulo adequado. Os nomes, direções
e larguras dos sinais na conexão precisam coincidir. As entradas analógicas e as
alimentações são ligadas na integração física conforme o contrato da macro.
Ver [guia de macros do LibreLane](https://librelane.readthedocs.io/en/stable/usage/using_macros.html).

O baseline de simulação usa RAM comportamental pequena. As primeiras entradas
de síntese com blackboxes estão em `synth/`, enquanto os contratos físicos
definitivos de memória e ADC permanecem pendentes.
O experimento anterior, de outro top/configuração, permanece em
`experiments/picorv32-learning/`. Não confundir seus resultados com este sistema.

Produtos futuros devem ir para `build/synth/` e `build/pnr/`, mantendo uma run
por experimento coerente. Nenhuma run física é iniciada pela reorganização.
