# Fechamento didático — testes da memória comportamental

**Consolidação:** 2026-11-16. **Estado:** `SMOKE-PASS` dirigido; etapa de estudo
encerrada para os cenários abaixo, não qualificação de SRAM física.

As execuções foram feitas por Luiz e seus resultados enviados na conversa.
Nesta atualização documental não houve nova compilação, simulação ou síntese.
O log local do último cenário foi consultado e corresponde ao resultado enviado.
As datas de consolidação não substituem as datas originais das execuções.

## 1. O que foi testado

| Arquivo | Papel |
| --- | --- |
| [simple_memory.sv](../rtl/memory/simple_memory.sv) | Memória comportamental: 1024 palavras de 32 bits, 4 KiB. |
| [tb_simple_memory.sv](../sim/tb/tb_simple_memory.sv) | Testbench local com driver de leitura, referência e monitor. |
| [memory.f](../sim/filelists/memory.f) | Fontes compiladas: memória e testbench. |
| [sim/Makefile](../sim/Makefile) | Receita de compilação Icarus, incluída pelo Makefile da raiz. |
| [run.sh](../sim/run.sh) | Executa vvp e salva o log com propagação de falhas. |
| `build/firmware/firmware.hex` | Conteúdo inicial de 80 palavras, não código executado neste TB. |

O TB não instancia CPU ou wrapper. Uma palavra armazena bits; só a interpretação
por uma CPU a transforma em instrução executada. Conferir o HEX não comprova
que o programa executa corretamente.

O modelo usa clock único e reset síncrono ativo baixo. O reset limpa `ready` e
`rdata`, não o array. A transferência é observada na subida com `valid && ready`
fora do reset. O solicitante mantém endereço/dados/strobes até essa borda.
Como `ready`/`rdata` são registrados com `<=`, a resposta é preparada após uma
subida e amostrada pelo solicitante na seguinte.

Os endereços são em bytes: 0x000, 0x004, ..., 0xFFC. O índice é `addr[11:2]`.
Bits altos são ignorados pelo modelo; ele não implementa erro de endereço inválido.

## 2. Exercícios executados e resultados recebidos

| Exercício | Estímulo e verificação | Resultado e alcance |
| --- | --- | --- |
| Cinco palavras | Escrever em 0x00, 0x04, 0x08, 0x0C e 0x10; só depois ler e comparar. | PASS reportado para as cinco palavras. |
| Memória completa | Escrever as 1024 posições com `32'hA500_0000 \| index`; depois ler todas. | `[PASS] SIMPLE_MEMORY: 1024 palavras escritas e verificadas`. Padrão distinto por posição, não teste exaustivo de defeitos. |
| Inicialização HEX | `$readmemh` em `dut.memory` e no array `expected_words`; conferir 80 leituras pela interface. | `[PASS] SIMPLE_MEMORY: 80 palavras do HEX verificadas`. Carregamento e leitura, não semântica do firmware. |
| Checker negativo | Inverter somente o bit 0 do esperado, sem modificar o HEX ou o DUT. | FAIL específico na posição 0; observado 00001117, esperado 00001116; Make terminou com `exit=2`. Comparação restaurada e retorno zero informado depois. |
| Reset entre transações | Ler a primeira palavra, aplicar reset sem pedido ativo, conferir saídas e ler novamente sem recarregar. | Saídas zeradas; a palavra 00001117 foi preservada; `exit=0` enviado. Verifica a palavra escolhida, não todo o array após reset. |
| Reset durante leitura | Preparar resposta, aplicar reset antes da borda que concluiria o pedido, conferir saídas e ausência de confirmação residual, fazer nova leitura. | PASS reportado; recuperação com 00001117, sem recarregar o HEX. Sem resposta residual nos dois ciclos observados. Modelo/latência atuais, apenas leitura. |
| Handshake | Quatro leituras em endereços distintos; monitor de controles conhecidos, pedido estável, confirmação sem pedido e contagem. | Quatro pedidos, quatro conclusões; PASS e `$finish` normal no log. Não exercita `valid` contínuo entre pedidos. |

Os cenários foram **substituídos ao longo do estudo**, não acumulados.
O código atual executa apenas a última linha da tabela. Não existe hoje uma
regressão única que reconstrua e execute automaticamente todas essas versões.
Os registros anteriores são evidências recebidas, não novos arquivos de log
regenerados nesta consolidação.

No HEX, esperado e conteúdo inicial vêm do mesmo arquivo. A verificação de
referência desconhecida impede aprovação por X/Z nas palavras utilizadas, mas
não constitui uma referência independente para a correção do compilador/programa.

## 3. Cenário que está no arquivo hoje

O TB carrega 80 palavras, mas lê somente os índices 0 a 3:

| Endereço | Palavra observada |
| --- | --- |
| 0x00000000 | 0x00001117 |
| 0x00000004 | 0x00010113 |
| 0x00000008 | 0x00000097 |
| 0x0000000C | 0x014080E7 |

O driver apresenta o pedido na descida, espera a confirmação na subida e retira
o pedido na descida seguinte. Há intervalo entre pedidos; não é tráfego sem
desativar `valid`. O monitor trabalha na subida e:

- rejeita `valid` ou `ready` desconhecidos fora do reset;
- verifica que o pedido não foi retirado ou alterado durante a espera;
- rejeita `ready` sem `valid`, conforme o contrato deste modelo;
- conta conclusões, conferidas após cada leitura e ao final.

Há dois ciclos ociosos antes das leituras e três depois. O watchdog de 200 ciclos
encerra com falha se a simulação travar. Não foi feita injeção negativa específica
em cada regra do monitor; o teste negativo anterior exercitou o comparador de dados.

Trecho final recebido de Luiz e também presente em `build/logs/memory.log`:

```text
[PASS] PROTOCOLO: quatro pedidos, quatro conclusoes
[PASS] SIMPLE_MEMORY: handshake de leitura verificado
sim/tb/tb_simple_memory.sv:238: $finish called at 210000 (1ps)
```

O último trecho enviado não inclui o código de saída do shell; não foi inferido
um `exit=0` adicional. O log demonstra os marcadores e encerramento por `$finish`
em 210 ns. Versões das ferramentas não aparecem nesse trecho e não foram
coletadas executando ferramentas nesta atualização.

## 4. Comando e pré-requisitos

No terminal EDA configurado, na raiz `mini-SoC`, o comando usado é:

```bash
make sim-memory
echo "exit=$?"
```

O `echo` deve vir imediatamente depois do Make para mostrar seu retorno.
O Make compila com `iverilog -g2012 -s tb_simple_memory -f sim/filelists/memory.f`
e executa o produto com `vvp -N`, via `sim/run.sh`. `tee` salva o log;
`pipefail` impede que uma falha do simulador seja escondida pelo salvamento.

O HEX deve existir antes de executar. `FW_WORD_COUNT=80` está fixo no TB atual;
o arquivo consultado contém 80 linhas. Se regenerar o firmware com outra
configuração/toolchain, conferir formato/tamanho antes de reutilizar esse limite.
O fluxo de geração está em [firmware-flow.md](firmware-flow.md).
O alvo `sim-memory` não gera o HEX automaticamente nesta receita.

`make test` e `make test-wrapper` também chamam outros testes do sistema. Não
confundir esses alvos com uma regressão dos sete exercícios desta tabela.
`build/logs/memory.log` é sobrescrito em cada execução, não é arquivo histórico.

Identificação dos arquivos lidos nesta consolidação, não hashes coletados durante
cada execução anterior:

```text
simple_memory.sv  e9b8988e6151659d2a2689b8b78e08977dabd3b3c28ade332fb520bf61abff6e
tb_simple_memory.sv  ef028e33f4c3932d5d79fc52f1d0508c72188fa74603a207110d879026ee350c
firmware.hex  8f8c0010f643557cdb954eeac43712de2a4ea255f34580ab77c3ae89efe3533e
```

## 5. O que permanece fora dessa conclusão

- Macro física SRAM do Lucas: pinos, latência, máscaras e views ainda exigem
  contrato e teste próprios. Não houve nova qualificação DRC/LVS/PEX/timing.
- CPU/wrapper/ADC não estão instanciados neste TB. Resultados antigos desses
  blocos não são revalidados pelo teste da memória.
- Não há conformidade ISA, execução de instrução ilegal ou recuperação de erro
  de bus. Acesso não mapeado pertence ao decode/sistema, não a este array.
- Não é MBIST/March, teste exaustivo, todos os padrões/byte strobes, acesso
  desalinhado, tráfego contínuo, latência variável ou verificação completa X/Z.
- O reset dirigido cobre leituras; não demonstra desfazer uma escrita que já
  tenha modificado o array antes do reset.

## 6. Ponto de retomada: regbank para o SAR ADC

A memória fica encerrada como exercício dirigido. A próxima atividade é definir
a tabela do regbank, não instalar ferramentas ou implementar outro sistema agora.

1. Confirmar com quem passou a orientação o significado de “bloco de configuração
   do RISC-V”: registradores de configuração do sistema ou interface de acesso
   da CPU. Não é o banco interno x0–x31 nem autoriza mudar ISA por software.
2. Confirmar com Carlos a interface real do ADC. A referência
   [sky130_cw_ip/sarlogic.v](https://github.com/efabless/sky130_cw_ip/blob/main/verilog/sarlogic/sarlogic.v)
   tem `en`, `valid` e `result[9:0]`, mas não comprova o fork/commit dele.
   `valid` persistente não equivale ao pulso DONE da proposta digital anterior.
3. Escrever tabela de campos, offsets, acesso SW/HW, reset, efeitos de escrita e
   captura do resultado. CONTROL/STATUS/DATA são ponto de discussão, sem endereços
   ou semântica definitivos. Calibração depende da confirmação de Carlos.
4. Avaliar [PeakRDL-regblock](https://peakrdl-regblock.readthedocs.io/en/latest/):
   descrever em SystemRDL, gerar um bloco mínimo e conferir suporte do simulador
   e interface escolhidos antes de adotar. Geração não escolhe nosso bus.
5. Testar o regbank isolado, depois instanciar no topo e integrar por firmware.

Nenhum RDL, registrador, adaptador, endereço ou ambiente novo foi criado nesta
atualização. Luiz escreve/executa os próximos passos acompanhado, um por vez.
DV ampliada permanece com João; não criar pyUVM/cocotb para a trilha de Luiz.
