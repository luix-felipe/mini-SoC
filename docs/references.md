# Repositórios e referências do CHIPUS

Atualizado em 2026-11-30 para o repasse ao novo orientador.
As revisões abaixo foram conferidas nos clones locais. Os exemplos são fontes
de consulta; sua presença nesta lista não equivale a aprovação para integração.

## Fontes usadas no trabalho atual

| Referência | Uso no projeto |
| --- | --- |
| [YosysHQ/PicoRV32](https://github.com/YosysHQ/picorv32) | CPU adotada; RTL upstream e exemplos de simulação/firmware. |
| [PicoSoC, no próprio PicoRV32](https://github.com/YosysHQ/picorv32/tree/ef203c2b0a3fb793280f5114941416c425c5b461/picosoc) | Referência de conexão da interface nativa, decode, memória e periféricos; não foi importado como SoC completo. |
| [efabless/sky130_cw_ip](https://github.com/efabless/sky130_cw_ip) | SAR ADC de 10 bits e teste elétrico adaptado; três entradas diferenciais exercitadas. Não confirma o fork ou as alterações próprias do Carlos. |
| [aignacio/NoX](https://github.com/aignacio/nox) | Conversores `freedom-bin2hex.py` e `gen_rom.py` usados no fluxo de firmware; NoX completo não integrado. |
| [UNIC-CASS IC Design Tools](https://github.com/unic-cass/uniccass-icdesign-tools) | Ambiente Docker/ferramentas/PDKs; imagem derivada local adiciona toolchain RISC-V. |
| [Treinamento UNIC-CASS](https://unic-cass.github.io/training/) | Referência de metodologia e uso das ferramentas. |

| Clone ao lado de mini-SoC | Revisão local de origem |
| --- | --- |
| `../ip-candidates/riscv/picorv32` | `ef203c2b0a3fb793280f5114941416c425c5b461` |
| `../ip-candidates/analog/sky130_cw_ip` | `9f21b1c5f3ec63a3006bba63fbe757b25f3bd55b` + [patch local](../patches/sky130_cw_ip-uniccass.patch) |
| `../ip-candidates/socs/nox` | `bb724edabec71ce1db125da53c98c1deed7e8a08` |

NoX: [gen_rom.py na revisão usada](https://github.com/aignacio/nox/blob/bb724edabec71ce1db125da53c98c1deed7e8a08/sw/bootloader/scripts/gen_rom.py).
ADC: [testbench elétrico original](https://github.com/efabless/sky130_cw_ip/blob/9f21b1c5f3ec63a3006bba63fbe757b25f3bd55b/xschem/tb/sar_10b/tr_sar.sch)
e [controlador Verilog](https://github.com/efabless/sky130_cw_ip/blob/9f21b1c5f3ec63a3006bba63fbe757b25f3bd55b/verilog/sarlogic/sarlogic.v).
O controlador Verilog é apenas a lógica SAR, não o ADC completo; sua equivalência
com a netlist digital XSPICE usada no teste não foi demonstrada.

## Exemplos de organização, fluxo e integração

| Repositório | Finalidade da consulta |
| --- | --- |
| [enics-labs/rtl2gds-demo](https://github.com/enics-labs/rtl2gds-demo) | Organização didática de etapas e documentação; exemplo recomendado pelo professor. Não substitui as ferramentas UNIC-CASS do projeto. |
| [cmosuea-arch/RV32-multicycle](https://github.com/cmosuea-arch/RV32-multicycle) | Referência de aulas, estrutura e apresentação dos comandos; seu processador não foi adotado. |
| [paramsaini87/soc-gds2-flow](https://github.com/paramsaini87/soc-gds2-flow) | Exemplo adicional de fluxo de implementação física; não é o baseline funcional atual. |
| [dblimbrick/picoRV32_caravel](https://github.com/dblimbrick/picoRV32_caravel) | Consulta de barramento, memória e periféricos; não integrado. A análise local registrou problemas de ACK; ver architecture.md. |
| [ShekharShwetank/RISC-V_RTL2GDSII](https://github.com/ShekharShwetank/RISC-V_RTL2GDSII) | Referência histórica de RTL a GDSII. |

Caravel está em `../ip-candidates/socs/picoRV32_caravel`, revisão
`542aeb2cf1f6e0ca1b4d414eb104ac9b5b607fde`. A simulação do SoC completo
não foi reproduzida; não tratar sua DFFRAM como substituta automática da SRAM.
Não há revisão congelada para os demais exemplos apenas referenciados nesta seção.

## Candidatos e estudos históricos

| Repositório | Situação |
| --- | --- |
| [pulp-platform/Croc](https://github.com/pulp-platform/croc) | SoC/CVE2 estudado anteriormente; não é a base ativa após a adoção do PicoRV32. |
| [lowRISC/Ibex](https://github.com/lowRISC/ibex) | Core/Simple System e experimentos históricos; não é a CPU ativa. |
| [olofk/SERV](https://github.com/olofk/serv) | Referência de implementação RV32 pequena, não integrada. |
| [VLSIDA/OpenRAM](https://github.com/VLSIDA/OpenRAM) | Referência para memória física; não há macro qualificada integrada ao topo atual. |
| [VLSIDA/sky130_sram_macros](https://github.com/VLSIDA/sky130_sram_macros) | Macros SRAM de referência; capacidade, variante e collateral final pendentes. |
| [SamahAyman/IBEX-based-SoC](https://github.com/SamahAyman/IBEX-based-SoC) | Consulta histórica de integração. |
| [adki/gen_amba_2021](https://github.com/adki/gen_amba_2021) | Consulta histórica de AMBA; não congela AHB/APB como barramento do CHIPUS. |

Revisões dos clones históricos:

- Croc em `../ip-candidates/socs/croc`: `968bab17b37e88d9200a0899cb9181e42850ec87`.
- Ibex em `../ip-candidates/riscv/ibex`: `8b8ee086aef72e0833b7f0493d9d33f1e4d3c8e2`.

## Como obter e preservar as fontes

`docker/prepare-workspace.sh` prepara somente PicoRV32 e NoX, nas revisões
registradas. O ADC deve ser obtido e adaptado separadamente conforme
[adc-tests.md](adc-tests.md). Não copiar os clones inteiros, PDKs, runs, bancos de
dados ou waveforms para o Git de mini-SoC. Preservar as licenças upstream.

O banco isolado do SAR ADC foi gerado com PeakRDL-regblock e verificado no
Verilator. Versões fixadas, comandos e resultados estão no
[guia do regbank](adc-regbank.md). [Repositório do PeakRDL-regblock](https://github.com/SystemRDL/PeakRDL-regblock),
[documentação](https://peakrdl-regblock.readthedocs.io/).
