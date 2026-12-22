// CHIPUS: integração do barramento, regbank PeakRDL, controle e wrapper SAR.
// Referência de interface: docs/adc-regbank.md.
module adc_peripheral (
    input  wire        clk,
    input  wire        resetn,

    // Interface do barramento
    input  wire        valid,
    input  wire [3:0]  addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    output wire        ready,
    output wire [31:0] rdata,
    output wire        access_error,
    output wire        irq,

    // Interface analógica e alimentação
    input  wire        vinp,
    input  wire        vinn,
    inout  wire        avdd,
    inout  wire        avss,
    inout  wire        dvdd,
    inout  wire        dvss

`ifdef ADC_BEHAVIORAL_MODEL
    , input wire [9:0] sim_sample_code
`endif
);

    // Barramento interno CPUIF
    logic req, is_wr;
    logic [3:0] cpuif_addr;
    logic [31:0] wr_data, wr_biten, rd_data;
    logic stall_rd, stall_wr;
    logic rd_ack, wr_ack, rd_err, wr_err;

    // Interface de hardware gerada pelo PeakRDL
    adc_regbank_pkg::adc_regbank__in_t  hwif_in;
    adc_regbank_pkg::adc_regbank__out_t hwif_out;

    // Sinais de conversão
    logic sar_en, sar_valid, busy;
    logic [9:0] sar_result;
    logic done_next, done_we, result_we;
    logic [9:0] result_next;

    // O pulso de captura também solicita uma interrupção ao PicoRV32.
    assign irq = result_we;

    adc_bus_adapter u_bus (
        .clk              (clk),
        .resetn           (resetn),
        .valid            (valid),
        .addr             (addr),
        .wdata            (wdata),
        .wstrb            (wstrb),
        .ready            (ready),
        .rdata            (rdata),
        .access_error     (access_error),
        .cpuif_req        (req),
        .cpuif_req_is_wr  (is_wr),
        .cpuif_addr       (cpuif_addr),
        .cpuif_wr_data    (wr_data),
        .cpuif_wr_biten   (wr_biten),
        .cpuif_stall_rd   (stall_rd),
        .cpuif_stall_wr   (stall_wr),
        .cpuif_rd_ack     (rd_ack),
        .cpuif_wr_ack     (wr_ack),
        .cpuif_rd_err     (rd_err),
        .cpuif_wr_err     (wr_err),
        .cpuif_rd_data    (rd_data)
    );

    adc_regbank u_regbank (
        .clk                 (clk),
        .rst_n               (resetn),
        .s_cpuif_req         (req),
        .s_cpuif_req_is_wr   (is_wr),
        .s_cpuif_addr        (cpuif_addr),
        .s_cpuif_wr_data     (wr_data),
        .s_cpuif_wr_biten    (wr_biten),
        .s_cpuif_req_stall_rd(stall_rd),
        .s_cpuif_req_stall_wr(stall_wr),
        .s_cpuif_rd_ack      (rd_ack),
        .s_cpuif_wr_ack      (wr_ack),
        .s_cpuif_rd_err      (rd_err),
        .s_cpuif_wr_err      (wr_err),
        .s_cpuif_rd_data     (rd_data),
        .hwif_in             (hwif_in),
        .hwif_out            (hwif_out)
    );

    adc_controller u_controller (
        .clk         (clk),
        .resetn      (resetn),
        .start       (hwif_out.soc.start.value),
        .sar_en      (sar_en),
        .sar_valid   (sar_valid),
        .sar_result  (sar_result),
        .busy        (busy),
        .done_next   (done_next),
        .done_we     (done_we),
        .result_next (result_next),
        .result_we   (result_we)
    );

    // Conecta o controlador aos registradores.
    always_comb begin
        hwif_in.eoc.done.next    = done_next;
        hwif_in.eoc.done.we      = done_we;
        hwif_in.dout.result.next = result_next;
        hwif_in.dout.result.we   = result_we;
    end

    sar_adc_wrapper u_sar (
        .clk    (clk),
        .rstn   (resetn),
        .en     (sar_en),
        .cal    (1'b0),
        .vinp   (vinp),
        .vinn   (vinn),
        .avdd   (avdd),
        .avss   (avss),
        .dvdd   (dvdd),
        .dvss   (dvss),
        .valid  (sar_valid),
        .result (sar_result)
`ifdef ADC_BEHAVIORAL_MODEL
        , .sim_sample_code(sim_sample_code)
`endif
    );

endmodule
