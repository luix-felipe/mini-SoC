// Interface do SAR de 10 bits, conforme sky130_cw_ip/lef/sar_10b.lef.
// Sem ADC_BEHAVIORAL_MODEL, sar_adc_wrapper instancia sar_10b como u_adc.
// O atributo blackbox preserva a instância no Yosys. A área reportada
// cobre a lógica externa à macro. Esta declaração não simula a conversão.

(* blackbox *)
module sar_10b (
    // Contrato digital usado pelo controlador: reset ativo baixo,
    // en solicita uma conversão e cal fica em zero no topo atual.
    input  wire clk,
    input  wire rstn,
    input  wire en,
    input  wire cal,
    // O sinal analógico de interesse é a diferença vinp - vinn.
    // Aqui os fios representam apenas as conexões aos pinos da macro.
    input  wire vinp,
    input  wire vinn,

    // Alimentação e terra dos domínios analógico (a) e digital (d).
    inout  wire avdd,
    inout  wire avss,
    inout  wire dvdd,
    inout  wire dvss,

    // valid indica dado disponível. O wrapper reúne as dez saídas
    // paralelas em result[9:0], com result0 como bit menos significativo.
    output wire valid,
    output wire result0,
    output wire result1,
    output wire result2,
    output wire result3,
    output wire result4,
    output wire result5,
    output wire result6,
    output wire result7,
    output wire result8,
    output wire result9
);

endmodule
