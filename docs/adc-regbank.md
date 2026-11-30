# Regbank do SAR ADC — mapa base

**Estado:** proposta de especificação, ainda não implementada nem aprovada.
**Atualização:** 2026-11-30.

O SAR foi exercitado separadamente e o capturador digital passou no host/WSL e
Docker; ver [adc-tests.md](adc-tests.md). Isso não implementa os registradores
descritos aqui. O capturador atual possui uma entrada `clear_done`; ainda não
existe controlador ligando essa limpeza a uma solicitação aceita pela CPU.

A base `0x20000000`, com offsets 0x00/0x04/0x08 e clock comum de 1 MHz,
foi proposta em conversa para o laboratório, mas não aprovada antes da pausa
para o novo orientador. O mapa implementado continua sendo RAM de 4 KiB e
tohost em `0x10000000`. Não há firmware acessando ADC por esses endereços.

Base: esboço de integração fornecido por Tinoco.
Referência digital: [efabless/sky130_cw_ip, módulo sarlogic](https://github.com/efabless/sky130_cw_ip/blob/main/verilog/sarlogic/sarlogic.v).
Ainda não representa um contrato aprovado com Carlos.

Este documento acompanha a descrição proposta em
[adc_regbank.rdl](../rtl/peripherals/adc_ctrl/adc_regbank.rdl).
O RDL foi criado, mas ainda não foi compilado/elaborado com SystemRDL ou usado
para gerar RTL. Não foi alterado o mapa do SoC. A referência upstream não
confirma as alterações do Carlos.

## Operação esperada

1. A CPU escreve em SOC para solicitar uma conversão.
2. A CPU consulta EOC até identificar sua conclusão.
3. A CPU lê a amostra em DOUT.

## Campos necessários

| Campo | Largura inicial | Acesso da CPU | Função |
| --- | --- | --- | --- |
| SOC | 1 bit | Escrita | Solicitar uma conversão. |
| EOC | 1 bit | Leitura | Informar que a conversão terminou. |
| DOUT | 10 bits | Leitura | Disponibilizar o resultado digital. |

## Correspondência com a referência

| Campo | Sinal do módulo sarlogic |
| --- | --- |
| SOC | en |
| EOC | valid |
| DOUT | result[9:0] |

## Decisões ainda pendentes

- Revisar as políticas propostas abaixo para SOC, EOC e DOUT, incluindo reset.
- Como implementar a solicitação ao ADC e identificar sua aceitação/conclusão.
- Clock do regbank e clock do ADC.
- Aprovar os offsets locais propostos e escolher o endereço-base do bloco.
- Protocolo/interface de acesso e resposta a operações inválidas.
- Significado de “bloco de configuração do RISC-V” na orientação recebida;
  nenhum registrador de configuração do sistema foi inventado neste mapa.

## Comportamento proposto de SOC

SOC é um campo de comando, não um bit de configuração persistente.

- Escrever 0 não produz ação.
- Escrever 1 solicita uma conversão.
- Uma solicitação aceita deve iniciar somente uma conversão.
- O controle não deve manter en permanentemente alto.
- Para o rascunho mínimo, pedidos durante uma conversão serão ignorados,
  sem armazenar pedidos em fila. Essa política precisa ser revisada.
- A entrega da solicitação ao domínio de clock do ADC ainda será definida.

Essas regras são propostas da integração, não funcionalidades já
implementadas ou aprovadas por Carlos/Tinoco.

## Comportamento proposto de EOC

EOC é um campo de estado de 1 bit, somente leitura pela CPU.

- Após reset, EOC vale 0.
- Ao aceitar uma nova solicitação SOC, o controle limpa EOC.
- EOC permanece em 0 enquanto aguarda a conclusão dessa conversão.
- O valid ainda alto de uma conversão anterior não pode concluir
  uma solicitação nova.
- Na conclusão nova, o controle captura DOUT e coloca EOC em 1.
- EOC permanece em 1 até uma nova solicitação aceita ou reset.
- Ler EOC não limpa seu valor.
- Um SOC ignorado durante uma conversão não reinicia a operação
  nem modifica seu estado.

A identificação da nova conclusão e a transferência entre domínios
de clock ainda precisam ser implementadas e verificadas.
Essas regras são propostas da integração, não RTL já existente.

## Comportamento proposto de DOUT

DOUT é um campo de 10 bits, somente leitura pela CPU.

- Após reset, DOUT vale 0 e EOC vale 0.
- Na conclusão de uma nova conversão, o controle captura result[9:0]
  em DOUT e sinaliza EOC=1 de forma coerente com essa captura.
- DOUT não acompanha os valores intermediários de result.
- DOUT permanece estável até a próxima conclusão ou reset.
- Aceitar um novo SOC limpa EOC, mas preserva a amostra anterior em DOUT.
- Com EOC=0, o conteúdo de DOUT não representa uma conclusão
  da conversão atualmente solicitada.
- Ler DOUT não limpa a amostra nem modifica EOC.
- A política de resposta a uma escrita indevida em DOUT será definida
  com a interface de acesso ao regbank.

Proposta para leitura em uma palavra de 32 bits:

- Bits [9:0]: amostra.
- Bits [31:10]: retornam zero.

A amostra será transportada como um código bruto de 10 bits.
Sua interpretação em tensão e sua codificação analógica ainda
precisam ser confirmadas.

## Organização proposta dos registradores

Status: rascunho para revisão, ainda não implementado.

Cada registrador possui **32 bits (4 bytes)**. O mapa contém três palavras;
os registradores propostos ocupam **12 bytes**, de offset 0x00 até 0x0B.
Isso não determina o tamanho/alinhamento da janela que o decodificador do SoC
reservará para o periférico. Os offsets são relativos ao endereço-base do ADC.

| Registrador | Offset em bytes | Endereço simbólico | Campo | Bits | Acesso da CPU | Atualização pelo hardware | Reset proposto da palavra |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SOC | 0x00 | BASE_ADC + 0x00 | START | [0] | Escrita de comando | Controle consome a solicitação; não é configuração persistente. | 0x00000000 |
| EOC | 0x04 | BASE_ADC + 0x04 | DONE | [0] | Somente leitura | Controle limpa ao aceitar SOC e sinaliza na nova conclusão. | 0x00000000 |
| DOUT | 0x08 | BASE_ADC + 0x08 | RESULT | [9:0] | Somente leitura | Controle captura o resultado concluído; preserva até a próxima conclusão/reset. | 0x00000000 |

Os demais bits são reservados e devem retornar zero nas leituras
permitidas. Eles não representam controles adicionais.

### Distribuição dos bits

| Palavra | Bits reservados | Campo útil | Máscara do campo |
| --- | --- | --- | --- |
| SOC | [31:1] | START[0] | 0x00000001 |
| EOC | [31:1] | DONE[0] | 0x00000001 |
| DOUT | [31:10] | RESULT[9:0] | 0x000003FF |

A máscara seleciona bits dentro da palavra de 32 bits. Não é a máscara de
strobes de byte da interface: essa política continua pendente.
Por exemplo, RESULT=0x155 é transportado como 0x00000155 na palavra de leitura,
sem inferir unidade de tensão ou codificação analógica com sinal.

### Endereçamento

```text
BASE_ADC + 0x00  SOC   (bytes relativos 0x00 a 0x03)
BASE_ADC + 0x04  EOC   (bytes relativos 0x04 a 0x07)
BASE_ADC + 0x08  DOUT  (bytes relativos 0x08 a 0x0B)
```

BASE_ADC permanece pendente. Os offsets não são endereços
absolutos da memória. Por serem palavras de quatro bytes, 0x00, 0x04 e 0x08
são os inícios alinhados dos registradores; o acesso aos outros bytes depende
da interface e dos strobes que ainda serão definidos.

Não copiar automaticamente a base 0x20000000 do experimento antigo em
[integration.md](integration.md): era outra proposta, com CONTROL/STATUS/DATA
e semânticas próprias. Este mapa não modifica aquele RTL nem estabelece
regiões de memória, tohost ou outros periféricos. A verificação de sobreposição
global só poderá ser concluída quando BASE_ADC e a janela forem escolhidos.

### Correspondência dos nomes

- SOC.START: solicita uma conversão.
- EOC.DONE: indica conclusão, conforme a política descrita anteriormente.
- DOUT.RESULT: última amostra concluída.

### Decisões de acesso ainda pendentes

- Resposta à leitura de SOC.
- Resposta à escrita em EOC ou DOUT.
- Escrita em bits reservados.
- Resposta a offsets não implementados.
- Tratamento de acessos desalinhados.
- Aplicação dos strobes de byte na escrita de SOC.

## Descrição SystemRDL e relação com PeakRDL

A organização proposta tem três registradores, com os campos SOC.START,
EOC.DONE e DOUT.RESULT. No arquivo RDL, os identificadores são `soc.start`,
`eoc.done` e `dout.result`; os nomes descritivos preservam a tabela.
Larguras, offsets e resets estão representados na descrição, ainda como proposta.

| Propriedade no RDL | Significado nesta descrição |
| --- | --- |
| `addrmap adc_regbank` | Define o mapa local, não um endereço-base global. |
| `default regwidth = 32` | Define palavras de 32 bits. |
| `soc @ 0x00`, `eoc @ 0x04`, `dout @ 0x08` | Posiciona as três palavras em offsets de byte. |
| `sw = w; hw = r` | Software escreve START; hardware observa a solicitação. |
| `singlepulse = true` | START não é configuração persistente; retorna a zero após a escrita, no domínio do regbank. |
| `sw = r; hw = w; we = true` | Software lê DONE/RESULT; hardware fornece valor e habilitação para atualizar o armazenamento. |
| `reset` | Define o valor inicial do campo, não a polaridade/sincronismo do reset da integração. |
| `rsvdset = false; rsvdsetX = false` | Especifica zero para bits não declarados nas leituras permitidas. |

O comportamento de comando de SOC usa `singlepulse`, não apenas acesso de
escrita. Isso não implementa a decisão de ignorar pedidos durante conversão,
nem garante que o pulso chegue ao clock do ADC. Escritas repetidas também
precisam ser tratadas pelo controle; não ligar o campo diretamente a `en`.

DONE recebe valor/enable do controle: a lógica externa deverá limpar o campo
somente ao aceitar o pedido e sinalizar apenas uma conclusão nova. RESULT
recebe amostra/enable: o controle deve garantir captura na conclusão e coerência
com DONE. O RDL não implementa automaticamente esses eventos ou o estado ocupado.
CDC, clock/reset, prioridade entre eventos simultâneos e políticas de acesso
inválido continuam pendentes.

O `.rdl` passa a ser a fonte estrutural do mapa; esta tabela o acompanha.
Comportamentos ainda dependentes de controle permanecem especificados aqui para
revisão, sem alegar implementação. Não há módulo gerado ou top conectando o ADC.
Nenhuma interface APB/Wishbone/nativa foi escolhida; o arquivo não foi adicionado
às listas Icarus/Yosys, que recebem RTL, não a descrição RDL.

Foram usados como referência as propriedades documentadas do
[PeakRDL-regblock](https://peakrdl-regblock.readthedocs.io/en/latest/props/field.html)
e a [referência SystemRDL](https://systemrdl-compiler.readthedocs.io/en/stable/property_reference.html).
Ainda falta compilar/elaborar o RDL e verificar sua geração/simulação com uma
versão fixada da ferramenta. Nenhuma instalação, execução do PeakRDL, simulação,
síntese ou commit foi realizada ao criar esta descrição.
