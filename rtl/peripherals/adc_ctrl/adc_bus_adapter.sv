// CHIPUS: adaptador da interface nativa PicoRV32 para CPUIF passthrough.
// Referências: PicoRV32 README (Native Memory Interface) e docs/adc-regbank.md.
module adc_bus_adapter (
    input  logic        clk,
    input  logic        resetn,

    // Interface nativa do PicoRV32
    input  logic        valid,
    input  logic [3:0]  addr,
    input  logic [31:0] wdata,
    input  logic [3:0]  wstrb,
    output logic        ready,
    output logic [31:0] rdata,
    output logic        access_error,

    // Interface CPUIF do regbank
    output logic        cpuif_req,
    output logic        cpuif_req_is_wr,
    output logic [3:0]  cpuif_addr,
    output logic [31:0] cpuif_wr_data,
    output logic [31:0] cpuif_wr_biten,

    input  logic        cpuif_stall_rd,
    input  logic        cpuif_stall_wr,
    input  logic        cpuif_rd_ack,
    input  logic        cpuif_wr_ack,
    input  logic        cpuif_rd_err,
    input  logic        cpuif_wr_err,
    input  logic [31:0] cpuif_rd_data
);

    logic cooldown;

    assign cpuif_req = resetn && valid && !cooldown;
    // O OR de redução vale 1 se pelo menos um byte será escrito.
    assign cpuif_req_is_wr = |wstrb;
    assign cpuif_addr = addr;
    assign cpuif_wr_data = wdata;

    // O PicoRV32 habilita bytes e o CPUIF habilita bits. Repetir cada
    // strobe oito vezes faz 4'b0001 habilitar os bits [7:0] de SOC.
    assign cpuif_wr_biten = {
        {8{wstrb[3]}},
        {8{wstrb[2]}},
        {8{wstrb[1]}},
        {8{wstrb[0]}}
    };

    // Uma operação termina com o ACK da direção solicitada e sem stall.
    // O erro só tem significado na conclusão. Uma leitura inválida devolve zero.
    assign ready = cpuif_req &&
        (cpuif_req_is_wr ?
         (cpuif_wr_ack && !cpuif_stall_wr) :
         (cpuif_rd_ack && !cpuif_stall_rd));

    assign access_error = ready &&
        (cpuif_req_is_wr ? cpuif_wr_err : cpuif_rd_err);

    assign rdata = (ready && !cpuif_req_is_wr && !access_error)
                   ? cpuif_rd_data : 32'b0;

    // Após ready, bloqueia req por um ciclo para separar transações.
    always_ff @(posedge clk) begin
        if (!resetn)
            cooldown <= 1'b0;
        else
            cooldown <= ready;
    end

endmodule
