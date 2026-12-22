// CHIPUS: controle de conversão e captura pelo regbank.
// Referências: ensaio SAR tr_sar.sch e contrato local em docs/adc-regbank.md.
module adc_controller (
    input  logic       clk,
    input  logic       resetn,

    // Comando recebido do regbank
    input  logic       start,

    // Interface do SAR ADC
    output logic       sar_en,
    input  logic       sar_valid,
    input  logic [9:0] sar_result,

    // Estado da conversão
    output logic       busy,

    // Atualização dos registradores
    output logic       done_next,
    output logic       done_we,
    output logic [9:0] result_next,
    output logic       result_we
);

    logic conversion_complete;

    // START dura um ciclo. Se o ADC estiver ocupado ou ainda apresentar
    // valid, o pedido é descartado. O controlador não mantém fila.
    assign sar_en = resetn && start && !busy && !sar_valid;

    // Só uma conversão em andamento pode atualizar DOUT e gerar IRQ.
    assign conversion_complete = resetn && busy && sar_valid;

    // Na aceitação, grava DONE=0 e preserva DOUT. Na conclusão, grava
    // DONE=1 e a amostra na mesma borda do banco de registradores.
    assign done_we = sar_en || conversion_complete;
    assign done_next = conversion_complete;

    // Atualiza a amostra somente na conclusão.
    assign result_next = sar_result;
    assign result_we = conversion_complete;

    // Reset síncrono ativo baixo. busy cobre o intervalo entre a
    // aceitação de sar_en e a borda que captura sar_valid.
    always_ff @(posedge clk) begin
        if (!resetn)
            busy <= 1'b0;
        else if (conversion_complete)
            busy <= 1'b0;
        else if (sar_en)
            busy <= 1'b1;
    end

endmodule
