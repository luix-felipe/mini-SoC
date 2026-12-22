// Interface entre o controlador digital e o SAR de 10 bits.
// Pinos de referência: sky130_cw_ip/lef/sar_10b.lef, revisão 9f21b1c.
// O controlador envia en. O SAR devolve result em paralelo e um sinal
// valid que indica quando o controlador pode capturar a palavra.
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
    // As listas sim/filelists/adc.f e system-adc.f definem essa opção.
    // O pré-processador escolhe um dos dois módulos para a instância u_adc
    // antes da simulação. Não há um seletor de hardware entre os módulos.
`ifdef ADC_BEHAVIORAL_MODEL
    // A bancada fornece um código pronto. O modelo reproduz a temporização
    // da interface e deixa a conversão de vinp - vinn para o ensaio elétrico.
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
    // A síntese recebe sar_10b_blackbox.v. A integração física ainda exige
    // as vistas de layout e temporização compatíveis com estas portas.
    // Cada pino resultN corresponde ao bit N da palavra entregue ao controle.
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
