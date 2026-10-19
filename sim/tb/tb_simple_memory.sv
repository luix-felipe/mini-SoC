`timescale 1 ns / 1 ps

// Teste unitário: não depende do core nem do firmware.
module tb_simple_memory;

    logic clk = 1'b0;
    logic resetn = 1'b0;

    logic        valid;
    logic        ready;
    logic [31:0] addr;
    logic [31:0] wdata;
    logic [ 3:0] wstrb;
    logic [31:0] rdata;

    // Período de 10 ns: clock de 100 MHz.
    always #5 clk = ~clk;

    simple_memory dut (
        .clk    (clk),
        .resetn (resetn),
        .valid  (valid),
        .ready  (ready),
        .addr   (addr),
        .wdata  (wdata),
        .wstrb  (wstrb),
        .rdata  (rdata)
    );

    // Realiza uma escrita usando o protocolo valid/ready.
    task automatic memory_write (
        input logic [31:0] address,
        input logic [31:0] data,
        input logic [ 3:0] strobes
    );
        begin
            @(negedge clk);

            valid = 1'b1;
            addr  = address;
            wdata = data;
            wstrb = strobes;

            // Espera a memória confirmar a transação.
            while (ready !== 1'b1)
                @(negedge clk);

            valid = 1'b0;
            addr  = 32'b0;
            wdata = 32'b0;
            wstrb = 4'b0;
        end
    endtask

    // Realiza uma leitura usando o mesmo protocolo.
    task automatic memory_read (
        input  logic [31:0] address,
        output logic [31:0] data
    );
        begin
            @(negedge clk);

            valid = 1'b1;
            addr  = address;
            wdata = 32'b0;
            wstrb = 4'b0;

            while (ready !== 1'b1)
                @(negedge clk);

            data = rdata;

            valid = 1'b0;
            addr  = 32'b0;
        end
    endtask

    // Compara um valor observado com o resultado esperado.
    task automatic check_data (
        input logic [31:0] observed,
        input logic [31:0] expected,
        input string       test_name
    );
        begin
            if (observed !== expected) begin
                $display(
                    "[FAIL] %s: observado=0x%08x esperado=0x%08x",
                    test_name,
                    observed,
                    expected
                );
                $fatal(1);
            end

            $display(
                "[PASS] %s: valor=0x%08x",
                test_name,
                observed
            );
        end
    endtask

    logic [31:0] read_value;

    initial begin
        valid = 1'b0;
        addr  = 32'b0;
        wdata = 32'b0;
        wstrb = 4'b0;

        // Mantém reset por alguns ciclos.
        repeat (4) @(posedge clk);
        @(negedge clk);
        resetn = 1'b1;

        // Teste 1: escrita e leitura de uma palavra completa.
        memory_write(
            32'h0000_0000,
            32'h1122_3344,
            4'b1111
        );

        memory_read(
            32'h0000_0000,
            read_value
        );

        check_data(
            read_value,
            32'h1122_3344,
            "escrita de 32 bits"
        );

        // Teste 2: altera somente os bytes 0 e 2.
        memory_write(
            32'h0000_0000,
            32'haabb_ccdd,
            4'b0101
        );

        memory_read(
            32'h0000_0000,
            read_value
        );

        check_data(
            read_value,
            32'h11bb_33dd,
            "escrita seletiva por byte"
        );

        // Teste 3: acessa a última palavra da memória.
        memory_write(
            32'h0000_0ffc,
            32'hcafe_babe,
            4'b1111
        );

        memory_read(
            32'h0000_0ffc,
            read_value
        );

        check_data(
            read_value,
            32'hcafe_babe,
            "ultima palavra da memoria"
        );

        $display("[PASS] SIMPLE_MEMORY: todos os testes passaram");
        $finish;
    end

    // Proteção contra simulação infinita.
    initial begin
        repeat (200) @(posedge clk);
        $fatal(1, "[FAIL] SIMPLE_MEMORY: timeout");
    end

endmodule
