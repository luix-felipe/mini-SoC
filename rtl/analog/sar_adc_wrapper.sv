// Fronteira estrutural CHIPUS para o ADC.
// Referencia de pinos: sky130_cw_ip/lef/sar_10b.lef, revisao
// O backend fisico requer a declaracao/netlist da macro entregue por AMS.
module sar_adc_wrapper (
    input  wire       clk,
    input  wire       rstn,
    input  wire       en,
    input  wire       cal,
    input  wire       vinp,
    input  wire       vinn,
    inout  wire       avdd,
    inout  wire       avss,
    inout  wire       dvdd,
    inout  wire       dvss,
    output wire       valid,
    output wire [9:0] result
`ifdef ADC_BEHAVIORAL_MODEL
    // Porta auxiliar presente somente na elaboracao do modelo de simulacao.
    , input wire [9:0] sim_sample_code
`endif
);
`ifdef ADC_BEHAVIORAL_MODEL
    sar_adc_model u_adc (
        .clk         (clk),
        .rstn        (rstn),
        .en          (en),
        .cal         (cal),
        .sample_code (sim_sample_code),
        .valid       (valid),
        .result      (result)
    );
`else
    // Correspondencia estrutural proposta a partir dos nomes no LEF.
    // A compilacao fisica precisa fornecer a definicao externa de sar_10b
    // e a configuracao que associa esta instancia a suas vistas LEF/GDS/timing.
    sar_10b u_adc (
        .clk     (clk),
        .rstn    (rstn),
        .en      (en),
        .cal     (cal),
        .vinp    (vinp),
        .vinn    (vinn),
        .avdd    (avdd),
        .avss    (avss),
        .dvdd    (dvdd),
        .dvss    (dvss),
        .valid   (valid),
        .result0 (result[0]),
        .result1 (result[1]),
        .result2 (result[2]),
        .result3 (result[3]),
        .result4 (result[4]),
        .result5 (result[5]),
        .result6 (result[6]),
        .result7 (result[7]),
        .result8 (result[8]),
        .result9 (result[9])
    );
`endif
endmodule
