# Síntese lógica e implementação física

Este diretório corresponde à etapa de hardware após a simulação funcional.

- `synth/`: seleção de fontes, bibliotecas e comandos de síntese lógica;
- `pnr/`: configuração LibreLane/OpenROAD, SDC, floorplan e integração de macros.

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

O baseline usa RAM comportamental pequena. Não foi criado um alvo de síntese do
SoC com macro ainda, pois contratos e vistas de memória/ADC estão pendentes.
O experimento anterior, de outro top/configuração, permanece em
`experiments/picorv32-learning/`. Não confundir seus resultados com este sistema.

Produtos futuros devem ir para `build/synth/` e `build/pnr/`, mantendo uma run
por experimento coerente. Nenhuma run física é iniciada pela reorganização.
