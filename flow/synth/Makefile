# A geração continua derivada do mesmo SystemRDL usado na simulação.
YOSYS ?= yosys

.PHONY: synth-generic synth
synth-generic: gen-adc-regbank
	YOSYS="$(YOSYS)" PICORV32_RTL="$(PICORV32_RTL)" bash flow/synth/run.sh generic

synth: gen-adc-regbank
	YOSYS="$(YOSYS)" PICORV32_RTL="$(PICORV32_RTL)" bash flow/synth/run.sh sky130
