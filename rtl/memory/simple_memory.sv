// Memória comportamental sintetizável do baseline de 4 KiB.
// Não representa ainda a macro OpenRAM nem inicialização de power-up em ASIC.
module simple_memory (
    input  logic        clk,
    input  logic        resetn,

    input  logic        valid,
    output logic        ready,

    input  logic [31:0] addr,
    input  logic [31:0] wdata,
    input  logic [ 3:0] wstrb,
    output logic [31:0] rdata
);

    // 1024 palavras × 4 bytes = 4096 bytes = 4 KiB.
    localparam int WORD_COUNT = 1024;

    // O testbench pode carregar o HEX diretamente nesta matriz com $readmemh.
    // Cada posição guarda 32 bits. A CPU interpreta esses bits como instrução
    // ou dado conforme o acesso que originou a leitura.
    logic [31:0] memory [0:WORD_COUNT-1];

    // A CPU endereça bytes, mas o array é indexado por palavras.
    //
    // addr[1:0]  = posição do byte dentro da palavra;
    // addr[11:2] = índice de uma das 1024 palavras.
    logic [9:0] word_index;

    assign word_index = addr[11:2];

    // Reset síncrono ativo baixo. Somente as saídas são reiniciadas.
    always_ff @(posedge clk) begin
        if (!resetn) begin
            ready <= 1'b0;
            rdata <= 32'b0;
        end else begin
            // Sem novo pedido, ready volta a zero na próxima atualização.
            ready <= 1'b0;

            // A condição usa o ready anterior à borda. As atribuições <=
            // preparam a resposta para a próxima subida com valid && ready.
            // Nessa subida, !ready é falso e evita repetir a operação.
            if (valid && !ready) begin
                ready <= 1'b1;

                // Em escrita, rdata recebe a palavra anterior à alteração.
                // O solicitante só usa rdata quando wstrb é zero.
                rdata <= memory[word_index];

                // Em uma escrita, cada bit de wstrb habilita um byte.
                if (wstrb[0])
                    memory[word_index][7:0] <= wdata[7:0];

                if (wstrb[1])
                    memory[word_index][15:8] <= wdata[15:8];

                if (wstrb[2])
                    memory[word_index][23:16] <= wdata[23:16];

                if (wstrb[3])
                    memory[word_index][31:24] <= wdata[31:24];
            end
        end
    end

endmodule
