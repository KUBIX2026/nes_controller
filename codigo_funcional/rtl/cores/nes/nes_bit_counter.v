// ---------------------------------------------------------------------------
// nes_bit_counter.v  -  Bloque "Contador de bits" del diagrama
//
// Entradas : clk_in, rst_n, cnt_en (un pulso por cada bit leido)
// Salida   : bits_done = 1 cuando ya se contaron los 8 bits.
//
// bits_done = (count == 8) & ~cnt_en
//   - Durante el estado READ (cnt_en = 1) siempre vale 0, como indica la FSM
//     ([bits_done = 0] al salir de READ).
//   - En CLK_HIGH (cnt_en = 0) vale 1 si ya se leyeron los 8 bits.
//   - En la primera lectura del siguiente cuadro (count = 8 y cnt_en = 1) el
//     contador vuelve a 1, asi no necesita otra senal de limpieza.
// ---------------------------------------------------------------------------
module nes_bit_counter (
    input  wire clk_in,
    input  wire rst_n,
    input  wire cnt_en,
    output wire bits_done
);
    reg [3:0] count = 4'd0;

    always @(posedge clk_in) begin
        if (!rst_n)
            count <= 4'd0;
        else if (cnt_en)
            count <= (count == 4'd8) ? 4'd1 : count + 4'd1;
    end

    assign bits_done = (count == 4'd8) & ~cnt_en;

endmodule
