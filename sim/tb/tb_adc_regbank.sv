// Verifica o RTL gerado a partir de adc_regbank.rdl. O TB faz o papel
// do adaptador do barramento e do controle que receberá valid/result do ADC.
module tb_adc_regbank;
    localparam logic [3:0] SOC  = 4'h0;
    localparam logic [3:0] EOC  = 4'h4;
    localparam logic [3:0] DOUT = 4'h8;

    logic clk = 1'b0;
    logic rst_n = 1'b0;
    always #5 clk = ~clk;

    logic req = 1'b0;
    logic is_write = 1'b0;
    logic [3:0] addr = '0;
    logic [31:0] wr_data = '0;
    logic [31:0] wr_biten = '0;
    logic stall_wr, stall_rd, rd_ack, rd_err, wr_ack, wr_err;
    logic [31:0] rd_data;

    adc_regbank_pkg::adc_regbank__in_t hwif_in;
    adc_regbank_pkg::adc_regbank__out_t hwif_out;

    adc_regbank dut (
        .clk(clk),
        .rst_n(rst_n),
        .s_cpuif_req(req),
        .s_cpuif_req_is_wr(is_write),
        .s_cpuif_addr(addr),
        .s_cpuif_wr_data(wr_data),
        .s_cpuif_wr_biten(wr_biten),
        .s_cpuif_req_stall_wr(stall_wr),
        .s_cpuif_req_stall_rd(stall_rd),
        .s_cpuif_rd_ack(rd_ack),
        .s_cpuif_rd_err(rd_err),
        .s_cpuif_rd_data(rd_data),
        .s_cpuif_wr_ack(wr_ack),
        .s_cpuif_wr_err(wr_err),
        .hwif_in(hwif_in),
        .hwif_out(hwif_out)
    );

    // Nesta configuração, a resposta CPUIF é combinacional. A subida do clock
    // efetiva a escrita. O próximo pedido começa depois de um ciclo sem req.
    task automatic access_reg(
        input logic write_access,
        input logic [3:0] offset,
        input logic [31:0] data,
        input logic [31:0] biten,
        input logic expect_error
    );
        @(negedge clk);
        req = 1'b1;
        is_write = write_access;
        addr = offset;
        wr_data = data;
        wr_biten = biten;
        #1;
        if ({stall_wr, stall_rd, wr_ack, rd_ack} !== {2'b00, write_access, !write_access})
            $fatal(1, "[FAIL] CPUIF offset=0x%h: stall ou ack inesperado", offset);
        if ((write_access ? wr_err : rd_err) !== expect_error)
            $fatal(1, "[FAIL] CPUIF offset=0x%h: escrita=%b erro esperado=%b",
                   offset, write_access, expect_error);
        if (!write_access && !expect_error && rd_data !== data)
            $fatal(1, "[FAIL] CPUIF offset=0x%h: lido=0x%08h esperado=0x%08h", offset, rd_data, data);
        @(negedge clk);
        req = 1'b0;
        #1;
        if ({wr_ack, rd_ack} !== 2'b00)
            $fatal(1, "[FAIL] CPUIF: resposta sem pedido");
    endtask

    task automatic check_start(input logic expected);
        if (hwif_out.soc.start.value !== expected)
            $fatal(1, "[FAIL] SOC.START=%b esperado=%b", hwif_out.soc.start.value, expected);
    endtask

    // Na conclusão, o controle atualiza DONE e RESULT na mesma borda.
    // Na aceitação do pedido seguinte, atualiza apenas DONE para zero.
    task automatic update_hw(input logic done, input logic [9:0] code);
        @(negedge clk);
        hwif_in.eoc.done.next = done;
        hwif_in.eoc.done.we = 1'b1;
        hwif_in.dout.result.next = code;
        hwif_in.dout.result.we = done;
        @(negedge clk);
        hwif_in.eoc.done.we = 1'b0;
        hwif_in.dout.result.we = 1'b0;
    endtask

    initial begin
        hwif_in.eoc.done.next = 1'b0;
        hwif_in.eoc.done.we = 1'b0;
        hwif_in.dout.result.next = '0;
        hwif_in.dout.result.we = 1'b0;
        repeat (2) @(negedge clk);
        rst_n = 1'b1;
        check_start(1'b0);
        access_reg(0, EOC,  32'd0, 0, 0);
        access_reg(0, DOUT, 32'd0, 0, 0);
        $display("[PASS] RESET: START=0, EOC=0, DOUT=0");

        access_reg(1, SOC, 32'hffff_fffe, '1, 0);
        check_start(1'b0);
        access_reg(1, SOC, 32'd1, 32'hffff_ff00, 0);
        check_start(1'b0);
        access_reg(1, SOC, 32'd1, 32'h0000_00ff, 0);
        check_start(1'b1);
        @(negedge clk);
        check_start(1'b0);
        $display("[PASS] SOC: START de um ciclo, mascara e bits reservados");

        update_hw(1'b1, 10'd500);
        // Alterar next sem we não pode limpar EOC nem sobrescrever DOUT.
        hwif_in.eoc.done.next = 1'b0;
        hwif_in.dout.result.next = 10'd511;
        repeat (3) @(negedge clk);
        access_reg(0, DOUT, 32'd500, 0, 0);
        access_reg(0, EOC,  32'd1,   0, 0);
        access_reg(0, DOUT, 32'd500, 0, 0);
        access_reg(0, EOC,  32'd1,   0, 0);
        $display("[PASS] CONCLUSAO: EOC=1, DOUT=500 retidos apos leitura");

        access_reg(1, SOC, 32'd1, '1, 0);
        check_start(1'b1);
        update_hw(1'b0, 10'd512);
        access_reg(0, EOC,  32'd0,   0, 0);
        access_reg(0, DOUT, 32'd500, 0, 0);
        update_hw(1'b1, 10'd1023);
        access_reg(0, EOC,  32'd1,    0, 0);
        access_reg(0, DOUT, 32'd1023, 0, 0);
        $display("[PASS] NOVO PEDIDO: EOC limpo, DOUT preservado ate a amostra 1023");

        access_reg(0, SOC,  32'd0, 0, 1);
        access_reg(1, EOC,  32'd0, '1, 1);
        access_reg(1, DOUT, 32'd0, '1, 1);
        access_reg(0, 4'hc, 32'd0, 0, 1);
        access_reg(1, 4'hc, 32'd1, '1, 1);
        access_reg(0, 4'h5, 32'd0, 0, 1);
        access_reg(1, 4'h1, 32'd1, '1, 1);
        check_start(1'b0);
        access_reg(0, EOC,  32'd1,    0, 0);
        access_reg(0, DOUT, 32'd1023, 0, 0);
        $display("[PASS] ACESSO: direcao, offset ausente e desalinhamento rejeitados");

        @(negedge clk);
        rst_n = 1'b0;
        @(negedge clk);
        rst_n = 1'b1;
        check_start(1'b0);
        access_reg(0, EOC,  32'd0, 0, 0);
        access_reg(0, DOUT, 32'd0, 0, 0);
        $display("[PASS] ADC_REGBANK: reset, comando, captura, retencao e acessos");
        $finish;
    end

    initial #2000 $fatal(1, "[FAIL] ADC_REGBANK: timeout");
endmodule
