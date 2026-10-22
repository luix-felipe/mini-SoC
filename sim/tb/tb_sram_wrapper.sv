`timescale 1 ns / 1 ps

// Teste local do wrapper; contrato de referencia: PicoRV32 Native Memory Interface.
// Nao e teste de macro OpenRAM. O driver conserva o pedido ate a subida com ACK.
module tb_sram_wrapper #(
    // Somente para comprovar que o MESMO checker rejeita um esperado errado.
    parameter bit INJECT_BAD_EXPECTED = 1'b0
);
    logic clk = 1'b0;
    logic resetn = 1'b0;
    logic valid = 1'b0;
    logic [31:0] addr = 32'b0;
    logic [31:0] wdata = 32'b0;
    logic [3:0] wstrb = 4'b0;
    wire ready;
    wire [31:0] rdata;

    always #5 clk = ~clk;

    sram_wrapper dut (
        .clk(clk), .resetn(resetn), .valid(valid), .addr(addr),
        .wdata(wdata), .wstrb(wstrb), .ready(ready), .rdata(rdata)
    );

    integer completed = 0;
    integer backend_events = 0;
    integer checks = 0;
    logic waiting = 1'b0;
    logic [67:0] saved_request;

    // O monitor amostra ANTES das atualizacoes nao bloqueantes, como a CPU.
    // Contar eventos do backend distingue atendimento real de ACK duplicado.
    always @(posedge clk) begin
        if (!resetn) begin
            waiting <= 1'b0;
        end else begin
            if ((^{valid, ready}) === 1'bx)
                $fatal(1, "[FAIL] SRAM_WRAPPER: controle X/Z");
            if (waiting && (!valid || {addr, wdata, wstrb} !== saved_request))
                $fatal(1, "[FAIL] SRAM_WRAPPER: pedido mudou durante espera");
            if (valid && ((^{addr, wdata, wstrb}) === 1'bx))
                $fatal(1, "[FAIL] SRAM_WRAPPER: pedido X/Z");
            waiting <= valid && !ready;
            saved_request <= {addr, wdata, wstrb};
            if (valid && ready)
                completed = completed + 1;
            if (valid && !dut.u_model.ready)
                backend_events = backend_events + 1;
        end
    end

    // Mantem os campos ate a borda de confirmacao; pode emendar outro pedido
    // conservando valid alto. A latencia conferida e do MODELO atual, nao da macro.
    task automatic transfer (
        input logic [31:0] address,
        input logic [31:0] data,
        input logic [3:0] strobes,
        input logic keep_valid,
        output logic [31:0] read_value
    );
        integer cycles;
        begin
            @(negedge clk);
            valid = 1'b1;
            addr = address;
            wdata = data;
            wstrb = strobes;
            cycles = 1;
            @(posedge clk);
            while (ready !== 1'b1 && cycles < 6) begin
                @(posedge clk);
                cycles = cycles + 1;
            end
            if (ready !== 1'b1)
                $fatal(1, "[FAIL] SRAM_WRAPPER: timeout de transacao");
            if (cycles != 2)
                $fatal(1, "[FAIL] SRAM_WRAPPER: latencia do modelo incorreta: %0d", cycles);
            read_value = rdata;
            if (!keep_valid) begin
                @(negedge clk);
                valid = 1'b0;
                addr = 32'b0;
                wdata = 32'b0;
                wstrb = 4'b0;
            end
        end
    endtask

    task automatic check_data (
        input logic [31:0] observed,
        input logic [31:0] expected
    );
        begin
            if (observed !== expected)
                $fatal(1, "[FAIL] SRAM_WRAPPER: dados observado=%08x esperado=%08x", observed, expected);
            checks = checks + 1;
        end
    endtask

    logic [31:0] value;
    logic [31:0] ignored;
    logic [31:0] byte_mask;
    integer mask;

    initial begin
        repeat (3) @(posedge clk);
        @(negedge clk);
        if (ready !== 1'b0 || rdata !== 32'b0)
            $fatal(1, "[FAIL] SRAM_WRAPPER: reset da interface");
        resetn = 1'b1;

        // Sem solicitacao, nao deve surgir confirmacao espontanea.
        repeat (3) @(negedge clk);
        if (ready !== 1'b0 || completed != 0 || backend_events != 0)
            $fatal(1, "[FAIL] SRAM_WRAPPER: atividade sem pedido");

        transfer(32'h0, 32'h1122_3344, 4'b1111, 1'b0, ignored);
        transfer(32'h0, 32'b0, 4'b0000, 1'b0, value);
        check_data(value, INJECT_BAD_EXPECTED ? 32'h1122_3345 : 32'h1122_3344);

        // Referencia por mascara expandida: verifica tambem preservacao de bytes.
        // Sao as 16 mascaras do bloco, nao 16 tipos de store emitidos pela CPU.
        for (mask = 0; mask < 16; mask = mask + 1) begin
            transfer(32'h4, 32'h1122_3344, 4'b1111, 1'b0, ignored);
            transfer(32'h4, 32'haabb_ccdd, mask[3:0], 1'b0, ignored);
            transfer(32'h4, 32'b0, 4'b0000, 1'b0, value);
            byte_mask = {{8{mask[3]}}, {8{mask[2]}}, {8{mask[1]}}, {8{mask[0]}}};
            check_data(value, (32'h1122_3344 & ~byte_mask) | (32'haabb_ccdd & byte_mask));
        end

        transfer(32'h0000_0ffc, 32'hcafe_babe, 4'b1111, 1'b0, ignored);
        transfer(32'h0000_0ffc, 32'b0, 4'b0000, 1'b0, value);
        check_data(value, 32'hcafe_babe);

        // Pedidos distintos sem baixar valid entre as duas transferencias.
        transfer(32'h8, 32'h1234_5678, 4'b1111, 1'b1, ignored);
        transfer(32'hc, 32'h8765_4321, 4'b1111, 1'b0, ignored);
        transfer(32'h8, 32'b0, 4'b0000, 1'b0, value);
        check_data(value, 32'h1234_5678);
        transfer(32'hc, 32'b0, 4'b0000, 1'b0, value);
        check_data(value, 32'h8765_4321);

        // Aborta uma leitura depois do atendimento, mas antes da borda de ACK.
        // Reset limpa ready/rdata; o conteudo escrito anteriormente permanece.
        @(negedge clk);
        valid = 1'b1;
        addr = 32'h0000_0ffc;
        wstrb = 4'b0000;
        @(posedge clk);
        @(negedge clk);
        if (ready !== 1'b1)
            $fatal(1, "[FAIL] SRAM_WRAPPER: resposta pendente nao observada");
        resetn = 1'b0;
        @(negedge clk);
        if (ready !== 1'b0 || rdata !== 32'b0)
            $fatal(1, "[FAIL] SRAM_WRAPPER: resposta nao cancelada pelo reset");
        valid = 1'b0;
        repeat (2) @(negedge clk);
        resetn = 1'b1;
        transfer(32'h0000_0ffc, 32'b0, 4'b0000, 1'b0, value);
        check_data(value, 32'hcafe_babe);

        repeat (3) @(negedge clk);
        // Um evento extra corresponde a leitura abortada por reset.
        if (ready !== 1'b0 || backend_events != completed + 1 || completed != 57)
            $fatal(1, "[FAIL] SRAM_WRAPPER: contagem eventos=%0d ACKs=%0d", backend_events, completed);
        $display("[PASS] SRAM_WRAPPER: checks=%0d transacoes=%0d mascaras=16 reset=PASS protocolo=PASS", checks, completed);
        $finish;
    end

    initial begin
        repeat (1000) @(posedge clk);
        $fatal(1, "[FAIL] SRAM_WRAPPER: watchdog global");
    end
endmodule
