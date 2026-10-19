# Integração do processador

O core oficial fica em `ip-candidates/riscv/picorv32/picorv32.v`, fora deste
repositório. Sua instância atual está em `rtl/picorv32_system.sv`.
Não duplicar o core aqui. Este diretório recebe wrappers locais quando necessários.

O Makefile usa `IP_CANDIDATES_DIR=../ip-candidates` por padrão. Em outra disposição
do workspace, passar o caminho explicitamente na chamada do Make.
