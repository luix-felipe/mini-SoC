# Checkpoint — etapa de aprendizado Ibex/RTL-to-GDSII

Snapshot criado em 2026-10-02 antes da próxima reorganização do projeto.
Preserva código, RTL, firmware, testbenches, scripts, configurações, documentação
e evidências textuais desta etapa. O conteúdo está em snapshot/.
O snapshot espelha a estrutura original para recuperação; não deve ser executado diretamente dentro de archive/.

Não foram incluídos runs do LibreLane, resultados, bancos de ferramentas, fontes
geradas em workspace/ nem PDFs usados apenas em apresentações. Esses itens são
regeneráveis ou não pertencem ao código-fonte recuperável pelo Git.
O script externo gen_rom.py também ficou de fora até que sua origem e licença sejam confirmadas.

Os clones oficiais de Ibex e Croc continuam fora deste repositório, em
../ip-candidates/, e não foram duplicados.

## Referências metodológicas preservadas

- https://github.com/enics-labs/rtl2gds-demo
- https://github.com/paramsaini87/soc-gds2-flow

A avaliação e as ressalvas de licença estão em
snapshot/docs/references/README.md.

## Estrutura preservada


O repositório segue uma organização inspirada no `rtl2gds-demo`, adaptada às
ferramentas abertas do UNIC-CASS. Os clones externos permanecem em
`../ip-candidates/` e não são copiados para este Git.

## Estrutura

- `apps/` — firmware executado nos cores RISC-V;
- `sourcecode/rtl/` — RTL autoral e wrappers;
- `sourcecode/tb/` — testbenches;
- `inputs/` — configurações, constraints e ordem de pinos;
- `scripts/` — setup, preparação de fontes e simulação;
- `libraries/` — referências ao PDK e às bibliotecas externas;
- `mem_gen/` — geração de imagens de ROM/RAM;
- `workspace/` — intermediários descartáveis, ignorados pelo Git;
- `reports/`, `export/` e `dbs/` — relatórios, entregáveis e bancos gerados;
- `experiments/` — experimentos já executados e suas evidências;
- `docs/` — decisões e documentação do projeto.

## Ferramentas

O fluxo preserva Verilator/Icarus para simulação, Yosys para síntese e
LibreLane/OpenROAD para implementação física em `sky130A` com
`sky130_fd_sc_hd`. FuseSoC e Bender continuam responsáveis por resolver e
ordenar as fontes dos candidatos Ibex e Croc.

Arquivos gerados nunca devem ser misturados com `sourcecode/`.

## Recuperação

O commit que adiciona esta pasta é o checkpoint canônico. Para consultar ou
recuperar um arquivo depois de excluir a pasta, use git show COMMIT:CAMINHO
ou restaure a pasta inteira a partir desse commit.
