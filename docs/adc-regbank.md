# Banco de registradores do SAR ADC

**CHIPUS Mini-SoC · Revisão 03 · 2026-12-21**

**Estado** · Regbank gerado, verificado e integrado ao topo com IRQ 4.

Na revisão 01, o esboço de Tinoco foi traduzido em três registradores. A revisão
02 compilou o [SystemRDL](../rtl/peripherals/adc_ctrl/adc_regbank.rdl), gerou o
SystemVerilog e testou o módulo no Verilator. A revisão 03 registra a integração
por firmware e o mapa global implementado.

## 4. Mapa em SystemRDL

O banco dá ao software um caminho para solicitar uma conversão, consultar seu
estado e ler o resultado paralelo de 10 bits. Cada registrador ocupa uma
palavra de 32 bits. Os offsets abaixo são relativos a `ADC_BASE`, definido como
`0x20000000` no topo digital. O mapa ocupa 12 bytes.

| Offset | Registrador | Campo | Bits | Acesso do software | Valor no reset |
| --- | --- | --- | --- | --- | --- |
| `0x00` | `SOC` | `START` | `[0]` | Escrita de comando | `0` |
| `0x04` | `EOC` | `DONE` | `[0]` | Somente leitura | `0` |
| `0x08` | `DOUT` | `RESULT` | `[9:0]` | Somente leitura | `0` |

- **SOC** gera `START=1` a partir de uma escrita com dado e máscara iguais a
  1 no bit 0. Em uma escrita isolada, o comando dura um ciclo do banco. O
  adaptador deve deixar um ciclo sem escrita em SOC entre comandos. Escritas
  consecutivas podem manter `START` alto, inclusive se a segunda mascara o bit 0.
- **EOC** vale 0 enquanto se espera uma nova conversão e vale 1 após a
  conclusão. O banco retém o valor que o controle escreve. Consultar EOC
  mantém o estado.
- **DOUT** retém a amostra concluída até uma nova captura ou reset. Enquanto
  EOC vale 0, DOUT ainda pode conter a amostra anterior. Os bits reservados
  nas leituras permitidas retornam zero. O código é bruto, sem conversão para
  temperatura ou tensão.

Em SystemRDL, `sw=w; hw=r` permite que o software escreva START e que o hardware
observe o valor gerado. `singlepulse` faz o campo voltar a zero no ciclo sem
escrita. `sw=r; hw=w; we=true` deixa DONE e RESULT disponíveis para leitura e
entrega ao hardware um valor de entrada e uma habilitação para cada campo.
Os valores de reset vêm do RDL. A receita de geração escolhe `rst_n`, reset
síncrono ativo em zero. [Referência das propriedades SystemRDL no PeakRDL-regblock](https://peakrdl-regblock.readthedocs.io/en/latest/props/field.html)

## 5. Geração e teste do RTL

Na raiz de `mini-SoC`, prepare o ambiente Python local uma vez. O arquivo de
dependências fixa as versões do CLI, do compilador SystemRDL e do gerador.
O ambiente fica em `build/peakrdl-venv`.

```bash
env -u PYTHONPATH python3 -m venv build/peakrdl-venv
env -u PYTHONPATH build/peakrdl-venv/bin/python -m pip install -r flow/requirements-peakrdl.txt
make gen-adc-regbank
make test-adc-regbank
```

- `make gen-adc-regbank` compila o `.rdl` e grava em `build/adc-regbank/` o
  pacote `adc_regbank_pkg.sv`, o módulo `adc_regbank.sv` e o relatório de portas
  `adc_regbank_hwif.rpt`. O pacote define os tipos das portas de hardware e
  entra primeiro na compilação SystemVerilog.
- A [receita de geração](../flow/adc-regbank.mk) ativa `--cpuif passthrough`
  para expor a interface interna do gerador. Ela recebe endereço local de
  4 bits em bytes e máscara de 32 bits, um bit por posição do dado de escrita.
  As opções `--err-if-bad-addr` e `--err-if-bad-rw` habilitam respostas de
  erro para endereço e direção de acesso inválidos. A resposta local tem
  `ack` e `err` separados. [Protocolo CPUIF](https://peakrdl-regblock.readthedocs.io/en/latest/cpuif/internal_protocol.html)
- `make test-adc-regbank` executa o [testbench](../sim/tb/tb_adc_regbank.sv)
  em Verilator com os dois arquivos gerados. O TB envia as operações CPUIF e
  aciona as entradas de hardware para simular aceitação e conclusão. O log
  fica em `build/logs/adc-regbank.log`. Use `make -nB gen-adc-regbank` para
  ler o comando de geração com as flags expandidas.

Geração e simulação aprovadas no WSL com PeakRDL-regblock 1.3.1 e Verilator
5.023 devel. O Icarus testado rejeitou as `struct` não empacotadas e as
variáveis locais `automatic` do RTL gerado. Na simulação Verilator,
[adc-regbank.vlt](../sim/verilator/adc-regbank.vlt) suprime somente o aviso
`MULTIDRIVEN` para `field_combo` do módulo gerado, cujos processos atribuem
membros distintos. GNU Make 4.3 ou superior é necessário para a regra que
gera os três arquivos juntos.

Trecho do log da simulação de 2026-12-12, com retorno zero.

```text
[PASS] RESET: START=0, EOC=0, DOUT=0
[PASS] SOC: START de um ciclo, mascara e bits reservados
[PASS] CONCLUSAO: EOC=1, DOUT=500 retidos apos leitura
[PASS] NOVO PEDIDO: EOC limpo, DOUT preservado ate a amostra 1023
[PASS] ACESSO: direcao, offset ausente e desalinhamento rejeitados
[PASS] ADC_REGBANK: reset, comando, captura, retencao e acessos
```

## Integração ao topo digital

| Ponto do fluxo | Porta no RTL gerado | Ação do controle integrado |
| --- | --- | --- |
| Escrita de SOC | `hwif_out.soc.start.value` | Receber a solicitação e iniciar `en` quando o ADC puder aceitá-la. |
| Aceitação | `hwif_in.eoc.done.{next,we}` | Habilitar escrita de DONE com 0 e conservar DOUT. |
| Conclusão | `hwif_in.dout.result.{next,we}` e `hwif_in.eoc.done.{next,we}` | Capturar `result[9:0]` e escrever DONE=1 na mesma borda, a partir da nova conclusão. |

O [modelo do ADC](adc-tests.md#8-primeira-entrega-do-modelo-funcional--2026-12-08)
entregou `valid` por um ciclo, 11 ciclos após aceitar o pedido. Essa latência
pertence ao modelo. O banco atual só armazena o que recebe nas portas de hardware.
O `adc_controller` habilita as entradas de atualização do banco. A amostra e
o indicador de conclusão ficam nos campos de armazenamento gerados pelo PeakRDL.

O `adc_bus_adapter` adapta `valid/ready` e expande cada bit de `wstrb[3:0]` em
oito bits da máscara CPUIF. O topo decodifica a janela global de `0x20000000`
a `0x2000000F` antes de enviar os quatro bits do offset. Acessos inválidos na
janela recebem confirmação e sinalizam `adc_access_error` internamente, com
zero como dado de leitura. Pedidos de SOC enquanto o ADC está ocupado são
ignorados pelo controlador. O contrato testado usa clock comum e reset ativo baixo.

O pulso de captura também solicita a IRQ 4 do PicoRV32. Os firmwares de
interrupção e média móvel foram aprovados com o ADC integrado. As medições
estão em [evidence/system/README.md](evidence/system/README.md). O banco foi
sintetizado com o frontend adaptado do Yosys; ver [flow/README.md](../flow/README.md).
A avaliação do ritmo de amostragem e eventual CDC permanece como trabalho futuro.
