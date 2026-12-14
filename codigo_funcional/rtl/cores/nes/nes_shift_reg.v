// ---------------------------------------------------------------------------
// nes_shift_reg.v  -  Bloque "Registro de corrimiento" del diagrama
//
// Entradas : clk_in, rst_n, shift_en, data (pin de datos del control NES)
// Salida   : buttons[7:0]
//
// El primer bit leido (boton A) termina en buttons[0] y el ultimo (Right) en
// buttons[7]:  A, B, Select, Start, Up, Down, Left, Right.
// El control entrega data = 0 cuando el boton esta presionado, por eso se
// aplica NOT a la salida ("Aplicar NOT" del diagrama de flujo):
// buttons[i] = 1 -> boton presionado.
// ---------------------------------------------------------------------------
module nes_shift_reg (
    input  wire       clk_in,
    input  wire       rst_n,
    input  wire       shift_en,
    input  wire       data,
    output wire [7:0] buttons
);
    reg [7:0] sh = 8'hFF;                    // 1 = no presionado (logica NES)

    always @(posedge clk_in) begin
        if (!rst_n)
            sh <= 8'hFF;
        else if (shift_en)
            sh <= {data, sh[7:1]};           // entra por el MSB, el 1er bit queda en [0]
    end

    assign buttons = ~sh;

endmodule
