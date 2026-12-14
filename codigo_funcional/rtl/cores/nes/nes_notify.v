// nes_notify.v
// Genera data_disponible, que el firmware lee en NES_DONE. NO es la interrupcion:
// esa es "ready" directamente (ver perip_nes.v).
//
// FUNCION: ensanchar el pulso. "ready" del driver dura 1 solo ciclo (37 ns a
// 27 MHz), demasiado corto para verlo leyendo un registro. Cuando ready llega,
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
    output reg       data_disponible         // visible en NES_DONE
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
