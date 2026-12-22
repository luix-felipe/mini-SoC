// Fronteira provisória da memória de 4 KiB.
// Interface baseada em rtl/memory/simple_memory.sv.

(* blackbox *)
module simple_memory (
    input  wire        clk,
    input  wire        resetn,
    input  wire        valid,
    output wire        ready,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    output wire [31:0] rdata
);

endmodule
