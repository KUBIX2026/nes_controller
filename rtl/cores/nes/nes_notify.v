// nes_notify.v
// SOLO envia la interrupcion del control NES, por data_disponible.
//
// FUNCION: ensanchar el pulso. "ready" del driver dura 1 solo ciclo (37 ns a
// 27 MHz), demasiado corto para una interrupcion. Cuando ready llega,
// data_disponible sube y se mantiene DAV_CYCLES ciclos de reloj (~10 us).
// No se re-dispara mientras esta en alto: el ancho es siempre DAV_CYCLES.
// No maneja datos ni UART: el byte lo guarda peripheral_nes y lo que se ve en
// minicom lo imprime el programa en C (nes_test.c).
module nes_notify #(
    parameter CLK_HZ     = 27_000_000,
    parameter DAV_CYCLES = CLK_HZ / 100000   // ancho de data_disponible (~10 us)
)(
    input            clk,
    input            ready,                  // "ready" del nes_driver: pulso de 1 ciclo, byte completo
    output reg       data_disponible         // interrupcion
);
    reg [15:0] dav_cnt = 0;
    initial data_disponible = 1'b0;

    always @(posedge clk) begin
        if (dav_cnt != 0) begin
            dav_cnt <= dav_cnt - 1'b1;
            if (dav_cnt == 1) data_disponible <= 1'b0;
        end

        if (ready && !data_disponible) begin
            data_disponible <= 1'b1;
            dav_cnt         <= DAV_CYCLES;
        end
    end
endmodule
