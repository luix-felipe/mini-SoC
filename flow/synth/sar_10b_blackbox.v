// Interface da macro SAR ADC.
// Referência: sky130_cw_ip/lef/sar_10b.lef.

(* blackbox *)
module sar_10b (
    input  wire clk,
    input  wire rstn,
    input  wire en,
    input  wire cal,
    input  wire vinp,
    input  wire vinn,

    inout  wire avdd,
    inout  wire avss,
    inout  wire dvdd,
    inout  wire dvss,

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
