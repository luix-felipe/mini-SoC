#!/usr/bin/env bash
# Executar na raiz de mini-SoC. Sintetiza apenas a lógica fora das blackboxes.
set -euo pipefail

mode=${1:-sky130}
case "$mode" in
    generic|sky130) ;;
    *) echo "Uso: bash flow/synth/run.sh [generic|sky130]" >&2; exit 2 ;;
esac

yosys_bin=${YOSYS:-yosys}
picorv32_rtl=${PICORV32_RTL:-../ip-candidates/riscv/picorv32/picorv32.v}
out=build/synth
command -v "$yosys_bin" >/dev/null || { echo '[ERRO] Yosys ausente' >&2; exit 127; }
test -r "$picorv32_rtl"
mkdir -p "$out/rtl"

# O PeakRDL 1.3.1 usa structs de membros de largura fixa e temporários automatic
# em always_comb, inicializados antes de uso. O frontend Verilog do Yosys 0.44
# requer structs packed e aceita os temporários como logic local. As cópias
# mantêm os mesmos acessos por nome tanto no regbank quanto no periférico.
# A simulação continua lendo os arquivos originais de build/adc-regbank.
for src in adc_regbank_pkg.sv adc_regbank.sv; do
    test -s "build/adc-regbank/$src"
    sed -e 's/struct {/struct packed {/g' \
        -e 's/automatic logic/logic/g' \
        "build/adc-regbank/$src" > "$out/rtl/$src"
done

# A lista é exclusiva da síntese. USE_ADC seleciona o periférico e
# USE_SRAM_WRAPPER seleciona sua fronteira atual de memória.
mapfile -t sources < <(sed '/^[[:space:]]*#/d; /^[[:space:]]*$/d' flow/synth/system.f)
for src in "${sources[@]}"; do
    test -s "$src"
done

# Os dois modos começam com a lógica genérica. -noabc adia o mapeamento.
# As asserções exigem uma instância de cada macro e rejeitam latches.
script="$out/synth-$mode.ys"
{
    printf 'read_verilog -sv -DUSE_ADC -DUSE_SRAM_WRAPPER "%s"' "$picorv32_rtl"
    printf ' "%s"' "${sources[@]}"
    printf '\n'
    cat <<'YOSYS_SCRIPT'
hierarchy -check -top picorv32_system
synth -top picorv32_system -flatten -noabc
delete t:$scopeinfo
check -assert
select -assert-count 1 t:sar_10b
select -assert-count 1 t:simple_memory
select -assert-none t:$_DLATCH* t:$dlatch*
tee -o build/synth/stat-generic.rpt stat
write_verilog -noattr build/synth/picorv32_system-generic.v
YOSYS_SCRIPT
} > "$script"

if [[ "$mode" == sky130 ]]; then
    # A Liberty fornece as células digitais e suas áreas. dfflibmap
    # mapeia os flip-flops e ABC mapeia a lógica combinacional.
    # As duas blackboxes ficam fora da estimativa de área.
    pdk_dir="${PDK_ROOT:-/opt/pdks}/${PDK:-sky130A}"
    lib=${SYNTH_LIBERTY:-"$pdk_dir/libs.ref/sky130_fd_sc_hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib"}
    exclusion_dir="$pdk_dir/libs.tech/openlane/sky130_fd_sc_hd"
    for src in "$lib" "$exclusion_dir/no_synth.cells" "$exclusion_dir/drc_exclude.cells"; do
        if [[ ! -r "$src" ]]; then
            echo "[ERRO] Biblioteca ou lista do PDK ausente: $src" >&2
            exit 2
        fi
    done

    # Aplica as listas do PDK de exclusão de síntese e de DRC ao mapeamento.
    # awk mantém só os nomes, retirando comentários e linhas vazias.
    awk '{ sub(/#.*/, ""); for (i = 1; i <= NF; i++) print $i }' \
        "$exclusion_dir/no_synth.cells" "$exclusion_dir/drc_exclude.cells" |
        sort -u > "$out/excluded-cells.txt"
    mapfile -t excluded < "$out/excluded-cells.txt"
    {
        printf 'read_liberty -lib "%s"\n' "$lib"
        printf 'dfflibmap -liberty "%s"' "$lib"
        for cell in "${excluded[@]}"; do printf ' -dont_use %s' "$cell"; done
        printf '\nabc -liberty "%s"' "$lib"
        for cell in "${excluded[@]}"; do printf ' -dont_use %s' "$cell"; done
        printf '\nclean\ncheck -assert\n'
        printf 'select -assert-none t:$*\n'
        printf 'select -assert-count 1 t:sar_10b\nselect -assert-count 1 t:simple_memory\n'
        for cell in "${excluded[@]}"; do printf 'select -assert-none t:%s\n' "$cell"; done
        printf 'tee -o build/synth/stat-sky130.rpt stat -liberty "%s"\n' "$lib"
        printf 'write_verilog -noattr -noexpr build/synth/picorv32_system-sky130.v\n'
    } >> "$script"
fi

"$yosys_bin" -Q -T -q -l "$out/synth-$mode.log" -s "$script"
cat "$out/stat-generic.rpt"

if [[ "$mode" == sky130 ]]; then
    # Reabre a netlist com as portas das células e das duas blackboxes.
    # check -assert verifica a estrutura. O SDC será usado na análise
    # temporal, que é uma etapa separada deste script.
    "$yosys_bin" -Q -T -q -l "$out/check-netlist.log" -p "
        read_liberty -lib \"$lib\";
        read_verilog flow/synth/sar_10b_blackbox.v flow/synth/simple_memory_blackbox.v;
        read_verilog build/synth/picorv32_system-sky130.v;
        hierarchy -check -top picorv32_system;
        check -assert;
        select -assert-none t:\$*;
        select -assert-count 1 t:sar_10b;
        select -assert-count 1 t:simple_memory;
    "
    cat "$out/stat-sky130.rpt"
fi

echo "[PASS] Síntese $mode: duas blackboxes preservadas; relatórios em $out"
