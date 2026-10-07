// SPDX-License-Identifier: Apache-2.0
//
// Laboratório compacto do PicoRV32.
//
// A seleção por macros mantém RTL sintetizável e testbench logicamente separados,
// embora o material didático esteja concentrado em um único arquivo:
//
//   PICORV32_LAB_ROM     - ROM síncrona de oito palavras
//   PICORV32_LAB_SYSTEM  - PicoRV32 + 1 KiB de memória unificada
//   PICORV32_LAB_TB      - inclui o testbench do bloco selecionado

`timescale 1 ns / 1 ps

`ifdef PICORV32_LAB_ROM

// ROM didática com o programa mínimo usado pelo testbench_ez upstream.
module picorv32_program_rom (
    input  wire        clk_i,
    input  wire [2:0]  addr_i,
    output reg  [31:0] rdata_o
);
    reg [31:0] mem [0:7];

    // Conteúdo incorporado para dispensar um arquivo .hex separado.
    initial begin
        mem[0] = 32'h3fc00093;
        mem[1] = 32'h0000a023;
        mem[2] = 32'h0000a103;
        mem[3] = 32'h00110113;
        mem[4] = 32'h0020a023;
        mem[5] = 32'hff5ff06f;
        mem[6] = 32'h00000013;
        mem[7] = 32'h00000013;
    end

    // Leitura síncrona: a saída muda após a borda de subida.
    always @(posedge clk_i)
        rdata_o <= mem[addr_i];
endmodule

`ifdef PICORV32_LAB_TB
module tb_program_rom;
    reg         clk = 0;
    reg  [2:0]  addr = 0;
    wire [31:0] rdata;
    reg  [31:0] expected [0:7];
    integer index;

    always #5 clk = ~clk;

    // Instância do design under test (DUT).
    picorv32_program_rom dut (
        .clk_i   (clk),
        .addr_i  (addr),
        .rdata_o (rdata)
    );

    initial begin
        expected[0] = 32'h3fc00093;
        expected[1] = 32'h0000a023;
        expected[2] = 32'h0000a103;
        expected[3] = 32'h00110113;
        expected[4] = 32'h0020a023;
        expected[5] = 32'hff5ff06f;
        expected[6] = 32'h00000013;
        expected[7] = 32'h00000013;

        for (index = 0; index < 8; index = index + 1) begin
            addr = index[2:0];
            @(posedge clk);
            #1;
            if (rdata !== expected[index]) begin
                $display("[FAIL] addr=%0d esperado=%08x obtido=%08x",
                         index, expected[index], rdata);
                $fatal(1);
            end
        end

        $display("[PASS] PROGRAM_ROM: 8 palavras verificadas");
        $finish;
    end
endmodule
`endif
`endif

`ifdef PICORV32_LAB_SYSTEM

// Sistema didático: core oficial + 1 KiB de memória unificada.
module picorv32_simple_system (
    input  wire        clk_i,
    input  wire        resetn_i,
    output wire        trap_o,
    output reg         done_o,
    output reg  [31:0] progress_o
);
    wire        mem_valid;
    wire        mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    reg  [31:0] mem_rdata;

    reg [31:0] memory [0:255];
    integer init_index;

    initial begin
        for (init_index = 0; init_index < 256; init_index = init_index + 1)
            memory[init_index] = 32'h00000000;

        // Programa: zera memory[255] e incrementa essa palavra em laço.
        memory[0] = 32'h3fc00093;
        memory[1] = 32'h0000a023;
        memory[2] = 32'h0000a103;
        memory[3] = 32'h00110113;
        memory[4] = 32'h0020a023;
        memory[5] = 32'hff5ff06f;
        memory[6] = 32'h00000013;
        memory[7] = 32'h00000013;
    end

    // Instância do core definido no picorv32.v upstream.
    picorv32 cpu (
        .clk       (clk_i),
        .resetn    (resetn_i),
        .trap      (trap_o),
        .mem_valid (mem_valid),
        .mem_instr (mem_instr),
        .mem_ready (mem_ready),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_wstrb (mem_wstrb),
        .mem_rdata (mem_rdata)
    );

    // A transferência termina quando mem_valid e mem_ready estão ativos.
    always @(posedge clk_i) begin
        if (!resetn_i) begin
            mem_ready  <= 1'b0;
            mem_rdata  <= 32'h00000000;
            done_o     <= 1'b0;
            progress_o <= 32'h00000000;
        end else begin
            mem_ready <= 1'b0;

            if (mem_valid && !mem_ready && mem_addr < 32'd1024) begin
                mem_ready <= 1'b1;
                mem_rdata <= memory[mem_addr >> 2];

                if (mem_wstrb[0]) memory[mem_addr >> 2][ 7: 0] <= mem_wdata[ 7: 0];
                if (mem_wstrb[1]) memory[mem_addr >> 2][15: 8] <= mem_wdata[15: 8];
                if (mem_wstrb[2]) memory[mem_addr >> 2][23:16] <= mem_wdata[23:16];
                if (mem_wstrb[3]) memory[mem_addr >> 2][31:24] <= mem_wdata[31:24];

                // Critério determinístico para o testbench não rodar para sempre.
                if (!mem_instr && mem_wstrb == 4'b1111 &&
                    mem_addr == 32'h000003fc) begin
                    progress_o <= mem_wdata;
                    if (mem_wdata == 32'd5)
                        done_o <= 1'b1;
                end
            end
        end
    end
endmodule

`ifdef PICORV32_LAB_TB
module tb_picorv32_simple_system;
    reg         clk = 0;
    reg         resetn = 0;
    wire        trap;
    wire        done;
    wire [31:0] progress;
    integer     cycles;

    // Período de 10 ns: 100 MHz.
    always #5 clk = ~clk;

    // O testbench instancia o sistema; o sistema instancia o core.
    picorv32_simple_system dut (
        .clk_i      (clk),
        .resetn_i   (resetn),
        .trap_o     (trap),
        .done_o     (done),
        .progress_o (progress)
    );

    initial begin
        repeat (10) @(posedge clk);
        resetn <= 1'b1;

        for (cycles = 0; cycles < 2000; cycles = cycles + 1) begin
            @(posedge clk);

            if (trap) begin
                $display("[FAIL] PICORV32_SIMPLE_SYSTEM: trap no ciclo %0d", cycles);
                $fatal(1);
            end

            if (done) begin
                $display("[PASS] PICORV32_SIMPLE_SYSTEM: contador=%0d ciclos=%0d",
                         progress, cycles);
                $finish;
            end
        end

        $display("[FAIL] PICORV32_SIMPLE_SYSTEM: timeout, contador=%0d", progress);
        $fatal(1);
    end
endmodule
`endif
`endif
