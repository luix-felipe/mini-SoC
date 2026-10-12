# AGENTS.md — CHIPUS Mini-SoC hand-off

> Contexto portátil para agentes de código. Última atualização: **2026-10-12**.

## 1. Missão

O CHIPUS é um Mini-SoC RISC-V de 32 bits para `sky130A`, inicialmente usando
`sky130_fd_sc_hd`, SRAM on-chip, UART, timer, GPIO e interface digital para um ADC.
O projeto termina em dezembro de 2026; a prioridade agora é integração funcional e
física, não continuar avaliando CPUs indefinidamente.

Antes de modificar o projeto, leia:

- `docs/architecture.md` — decisão arquitetural, marcos e critérios de merge;
- `docs/firmware-flow.md` — aula do fluxo de firmware aprendida com PicoRV32;
- `experiments/picorv32-learning/README.md` e `SINTESE.md` — evidência do laboratório.

## 2. Decisão oficial desta etapa

| Elemento | Escolha |
| --- | --- |
| CPU | CVE2 incluído no Croc |
| Base de integração | Croc SoC |
| Interconexão | OBI nativo do Croc |
| Memória lógica | SRAM de 64 KiB através de wrapper |
| Simulação da memória | modelo comportamental |
| Memória física | macro(s) OpenRAM/SKY130 em bancos |
| Boot/bring-up inicial | JTAG do Croc carregando firmware na SRAM |
| Periféricos | `soc_ctrl`, UART, timer/CLINT, GPIO e depois ADC regs |
| Tecnologia | `sky130A` + `sky130_fd_sc_hd` |

Não abra trabalho paralelo de integração com PicoRV32 ou Ibex. Não crie um barramento
AHB/APB novo. Alterar essas decisões exige bloqueio reproduzível, alternativa testada
e decisão registrada.

- PicoRV32 é laboratório didático concluído; preserve arquivos e evidências.
- Ibex é referência/contingência e não deve distrair a integração ativa.
- Croc/CVE2 é o único caminho de produto desta branch.

## 3. Estado e cautelas

| Item | Revisão/estado |
| --- | --- |
| Croc | `968bab17b37e88d9200a0899cb9181e42850ec87` |
| CVE2 incluído | `53076d64c97685b1d2f5d07cd7f5cc439cf1f351` |
| Ibex | `8b8ee086aef72e0833b7f0493d9d33f1e4d3c8e2` |
| PicoRV32 | `ef203c2b0a3fb793280f5114941416c425c5b461` |
| PicoRV32 didático | firmware/simulação/síntese/LibreLane demonstrados |
| Ibex Simple System | `SMOKE-PASS` com firmware e halt |
| Croc histórico local | `BLOCKED` na terminação do `helloworld` |
| Croc de João | `Hello World from Croc!` relatado; reprodução pendente |
| OpenRAM/SRAM | geração avançada; DRC/LVS e integração pendentes |
| ADC | fluxo avançado; PSRR e line regulation em caracterização |

Não transforme o relato do Croc em `SMOKE-PASS` sem reproduzir revisão, comando,
firmware, configuração, log e critério. Reutilize monitor, scoreboard, timeout e
decoder UART de João; não crie um ambiente DV concorrente.

Resultados físicos anteriores são `CANDIDATE`, não signoff. Não regenere várias runs
por etapa: elas já consumiram cerca de 10 GiB anteriormente.

## 4. Objetivo imediato

O marco de hoje é reproduzir no Croc o equivalente funcional alcançado no PicoRV32:

1. identificar top, testbench, VIP, firmware, linker e filelist;
2. compilar firmware C para ELF/map/HEX;
3. confirmar ISA/ABI e endereço inicial `0x1000_0000`;
4. elaborar o Croc;
5. carregar a SRAM por JTAG;
6. executar firmware no CVE2;
7. observar UART e `CORESTATUS`;
8. terminar automaticamente com PASS/FAIL/timeout;
9. somente após o comando direto passar, criar um alvo Makefile curto.

Porta de saída: um comando reproduzível termina com EOC, código zero e `exit=0`.
Não aumentar SRAM, alterar OBI nem executar LibreLane antes dessa porta.

Depois, siga `docs/architecture.md`: consolidar DV, integrar SRAM comportamental de
64 KiB, exercitar periféricos/ADC regs, substituir por macro SKY130/OpenRAM, fechar
regressão/síntese e então executar integração física. UPF/DFT/MBIST vêm depois.

## 5. Equipe

| Responsável | Trilha |
| --- | --- |
| Luiz | liderança técnica, RTL, arquitetura, síntese e integração |
| João | DV, monitor, scoreboard, timeout, UART e regressão |
| Luccas | PD, SRAM, macros e implementação física |
| Carlos | AMS, ADC, modelo, caracterização e macro |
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

`AGENTS.md` e `docs/architecture.md` são direção global. Devem ter o mesmo conteúdo
nesta branch e na `main`. Atualize-os em commit documental isolado e leve exatamente
esse commit à outra branch por merge ou `cherry-pick`. Documentos específicos do
PicoRV32 continuam no diretório do laboratório.
