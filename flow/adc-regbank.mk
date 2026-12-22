# Geração isolada do banco. O mapa de origem está em SystemRDL.
PEAKRDL ?= $(BUILD_DIR)/peakrdl-venv/bin/peakrdl
ADC_REGBANK_RDL := rtl/peripherals/adc_ctrl/adc_regbank.rdl
ADC_REGBANK_DIR := $(BUILD_DIR)/adc-regbank
ADC_REGBANK_PKG := $(ADC_REGBANK_DIR)/adc_regbank_pkg.sv
ADC_REGBANK_RTL := $(ADC_REGBANK_DIR)/adc_regbank.sv
ADC_REGBANK_HWIF := $(ADC_REGBANK_DIR)/adc_regbank_hwif.rpt

.PHONY: setup-peakrdl gen-adc-regbank
setup-peakrdl:
	env -u PYTHONPATH $(PYTHON) -m venv $(BUILD_DIR)/peakrdl-venv
	env -u PYTHONPATH $(BUILD_DIR)/peakrdl-venv/bin/python -m pip install -r flow/requirements-peakrdl.txt

gen-adc-regbank: $(ADC_REGBANK_PKG) $(ADC_REGBANK_RTL) $(ADC_REGBANK_HWIF)

# Uma invocação do PeakRDL produz os três arquivos juntos (GNU Make 4.3+).
# passthrough expõe a interface CPUIF ligada a adc_bus_adapter. As opções
# --err-if-* sinalizam offsets inválidos e operações sem permissão no banco.
$(ADC_REGBANK_PKG) $(ADC_REGBANK_RTL) $(ADC_REGBANK_HWIF) &: $(ADC_REGBANK_RDL) flow/adc-regbank.mk flow/requirements-peakrdl.txt
	@command -v "$(PEAKRDL)" >/dev/null 2>&1 || { echo "[ERRO] PeakRDL ausente. Consulte docs/adc-regbank.md" >&2; exit 127; }
	mkdir -p $(ADC_REGBANK_DIR)
	env -u PYTHONPATH "$(PEAKRDL)" regblock $(ADC_REGBANK_RDL) \
		--cpuif passthrough --default-reset rst_n --err-if-bad-addr --err-if-bad-rw \
		--hwif-report -o $(ADC_REGBANK_DIR)
