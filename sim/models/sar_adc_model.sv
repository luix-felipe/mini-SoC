`timescale 1ns/1ps

// Modelo de simulação. O sarlogic.v de sky130_cw_ip (9f21b1c) recebe a
// decisão do comparador em comp. Aqui o TB fornece o código já quantizado.
// Usamos o pulso de valid medido no Ngspice e descrito em docs/adc-tests.md.
module sar_adc_model (
    input  logic       clk,
    input  logic       rstn,
    input  logic       en,
    input  logic       cal,
    input  logic [9:0] sample_code,
    output logic       valid,
    output logic [9:0] result
);
    // A 1 MHz, medimos 11 µs de sample até valid. No modelo a borda que
    // aceita en representa sample. O atraso analógico até sample fica de fora.
    localparam integer CONVERSION_CYCLES = 11;
    // Dois bits codificam os quatro estados. O contador mede o tempo
    // restante e sampled_code preserva o valor recebido no início.
    typedef enum logic [1:0] {INITIALIZE, IDLE, CONVERT, COMPLETE} state_t;
    state_t state;
    integer remaining_cycles;
    logic [9:0] sampled_code;

    // Reset assíncrono ativo baixo. Após a liberação, a primeira subida
    // leva o modelo de INITIALIZE a IDLE, quando já pode receber um pedido.
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            state            <= INITIALIZE;
            remaining_cycles <= 0;
            sampled_code     <= 10'b0;
            result           <= 10'b0;
            valid            <= 1'b0;
        end else begin
            if ((^{en, cal}) === 1'bx)
                $fatal(1, "[FAIL] SAR_ADC_MODEL: controle X/Z");
            if (cal)
                $fatal(1, "[FAIL] SAR_ADC_MODEL: calibracao fora do contrato do modelo");
            if (en && state != IDLE)
                $fatal(1, "[FAIL] SAR_ADC_MODEL: pedido fora do estado livre");

            // A resposta dura um ciclo. Só o fim de CONVERT ativa valid.
            valid <= 1'b0;
            case (state)
                INITIALIZE: state <= IDLE;
                IDLE: begin
                    if (en) begin
                        // O XOR de redução gera um único bit. Se algum bit
                        // for X ou Z, o resultado é X e === detecta esse caso.
                        // Uma troca entre 0 e 1 conhecidos exige comparação no TB.
                        if ((^sample_code) === 1'bx)
                            $fatal(1, "[FAIL] SAR_ADC_MODEL: amostra X/Z");
                        sampled_code     <= sample_code;
                        remaining_cycles <= CONVERSION_CYCLES;
                        state            <= CONVERT;
                    end
                end
                CONVERT: begin
                    remaining_cycles <= remaining_cycles - 1;
                    // A comparação ainda vê o valor anterior ao decremento
                    // com <=. Quando ele vale 1, esta é a última borda de espera.
                    if (remaining_cycles == 1) begin
                        result <= sampled_code;
                        valid  <= 1'b1;
                        state  <= COMPLETE;
                    end
                end
                // Esta borda encerra valid e permite ao receptor sincrono
                // capturar o dado apresentado durante o ciclo anterior.
                COMPLETE: state <= IDLE;
                default: $fatal(1, "[FAIL] SAR_ADC_MODEL: estado invalido");
            endcase
        end
    end
endmodule
