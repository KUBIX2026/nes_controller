// ============================================================================
// nes_driver.v  -  "Modulo Driver NES - internamente"
//
// Interconexion de los 4 bloques del diagrama de bloques:
//
//     nes_fsm  <-->  nes_timer          (time_rst / time_done_clk / time_done_latch)
//     nes_fsm  <-->  nes_bit_counter    (cnt_en / bits_done)
//     nes_fsm  ---> nes_shift_reg       (shift_en)  + data -> buttons[7:0]
//
// Puertos externos: clk_in, rst_n, start_read, data  ->  latch, clock, ready,
//                   buttons[7:0]
//
// Los pines fisicos se asignan por NOMBRE en constraints/tangnano9k.cst y lo
// que sale por cada uno se decide en el bloque "ASIGNACION DE SALIDAS" al final.
//
// IMPORTANTE: nes_top usa "ready" como pulso de dato valido (nes_notify, IRQ y
// data_disponible). En modo normal DEBE ser ready_fsm. Si activas una prueba
// que cambie "ready", la IRQ, el UART y data_disponible dejan de funcionar.
// ============================================================================
module nes_driver #(
    parameter CLK_HZ = 27_000_000
) (
    input  wire       clk_in,
    input  wire       rst_n,
    input  wire       start_read,
    input  wire       data,        // Linea serial del control (ya sincronizada)

    output wire       latch,
    output wire       clock,
    output wire       ready,
    output wire [7:0] buttons
);

    // Senales internas entre bloques
    wire time_rst, time_done_clk, time_done_latch;
    wire shift_en, cnt_en, bits_done;

    // Salidas de la FSM (todavia no son pines)
    wire latch_fsm, clock_fsm, ready_fsm;

    nes_fsm u_fsm (
        .clk_in          (clk_in),
        .rst_n           (rst_n),
        .start_read      (start_read),
        .time_done_clk   (time_done_clk),
        .time_done_latch (time_done_latch),
        .bits_done       (bits_done),
        .latch           (latch_fsm),
        .clock           (clock_fsm),
        .ready           (ready_fsm),
        .time_rst        (time_rst),
        .shift_en        (shift_en),
        .cnt_en          (cnt_en)
    );

    nes_timer #(.CLK_HZ(CLK_HZ)) u_timer (
        .clk_in          (clk_in),
        .rst_n           (rst_n),
        .time_rst        (time_rst),
        .time_done_clk   (time_done_clk),
        .time_done_latch (time_done_latch)
    );

    nes_bit_counter u_bit_counter (
        .clk_in    (clk_in),
        .rst_n     (rst_n),
        .cnt_en    (cnt_en),
        .bits_done (bits_done)
    );

    nes_shift_reg u_shift_reg (
        .clk_in   (clk_in),
        .rst_n    (rst_n),
        .shift_en (shift_en),
        .data     (data),
        .buttons  (buttons)
    );

    // ---- Contador libre SOLO para pruebas (si no se usa, se elimina solo) ---
    // test_cnt[15] ~ 412 Hz, test_cnt[20] ~ 12.9 Hz, test_cnt[23] ~ 1.6 Hz
    reg [23:0] test_cnt = 24'd0;
    always @(posedge clk_in) test_cnt <= test_cnt + 24'd1;

    // ========================================================================
    //                    ASIGNACION DE SALIDAS (edita aqui)
    //
    // Funcionamiento normal (dejar SOLO estas tres lineas activas):
    // ========================================================================
    assign latch = latch_fsm;      // pin 25
    assign clock = clock_fsm;      // pin 26
    assign ready = ready_fsm;      // pin 36
    assign data_r = data_disponible; //pin 33

    // ========================================================================
    // Pruebas: comenta la linea normal de arriba y descomenta UNA de estas.
    // (Ojo: si cambias "ready", nes_notify / irq / data_disponible dejan de
    //  funcionar mientras la prueba este activa.)
    //
    //   Ver si las entradas llegan (nivel fijo: 3.3 V = 1, 0 V = 0):
    //     assign latch = rst_n;           // 1 sin presionar S1
    //     assign clock = start_read;      // 1 si start_read esta en alto
    //
    //   Ver si el reloj clk_in llega (onda cuadrada ~412 Hz en el pin):
    //     assign ready = test_cnt[15];
    //
    //   Ver el estado de la FSM (todo en 0 = FSM atascada / sin reloj):
    //     assign ready = latch_fsm | clock_fsm | ready_fsm;
    //
    //   Forzar niveles fijos (ya comprobado que funciona):
    //     assign latch = 1'b1;
    //     assign clock = 1'b0;
    // ========================================================================

endmodule
