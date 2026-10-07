# Experimentos de arquitetura

Este diretório guarda testes reproduzíveis de qualificação. Um `SMOKE-PASS`
comprova somente o caminho exercitado, não a integração final do SoC.

| Experimento | Estado | Resultado comprovado |
| --- | --- | --- |
| [`picorv32-learning`](picorv32-learning/README.md) | `SMOKE-PASS` didático | no UNIC-CASS: simulações, firmware upstream e RTL-to-GDSII passaram; DRC/LVS/antena/setup/hold aprovados, limites elétricos abertos; não é candidato CHIPUS |
| [`librelane-counter`](librelane-counter/README.md) | `SMOKE-PASS` | RTL até GDSII em SKY130A, SDC próprio, STA/DRC/LVS/antena sem violações finais |
| [`librelane-ibex`](librelane-ibex/README.md) | `CANDIDATE` (sem signoff) | Passos 1–15 executados até GDSII em SKY130A; DRC/LVS/antena aprovados; setup/slew/capacitância pendentes; visualização ainda não confirmada |
| [`librelane-croc`](librelane-croc/README.md) | `CANDIDATE` (sem signoff) | fluxo completo do `core_wrap`/CVE2 até GDSII; DRC/LVS/antena e setup/hold aprovados; slew/capacitância, IR drop e equivalência RTL/netlist pendentes |
| [`riscv-core-qualification`](riscv-core-qualification/README.md) | Ibex `SMOKE-PASS`; Croc `BLOCKED` | compila o `ibex_top`, executa o Simple System e reproduz separadamente o build/smoke do Croc com criterios objetivos de passe |
