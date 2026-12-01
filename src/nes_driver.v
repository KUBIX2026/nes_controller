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
//                   buttons[7:0], tx (UART)
//
// Los pines fisicos se asignan por NOMBRE en constraints/tangnano9k.cst:
//     latch -> pin 25   clock -> pin 26   ready -> pin 36   (etc.)
// y lo que sale por cada uno se decide en el bloque "ASIGNACION DE SALIDAS"
// al final de este archivo.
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
    output wire [7:0] buttons,
    output wire       tx           // UART hacia el PC (minicom): "0xHH"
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

    // ---- Notificacion por UART (minicom) -----------------------------------
    // valid = ready (byte completo). buttons ya llega con 1 = presionado, por
    // eso ACTIVE_LOW = 0. irq, data_out y data_disponible quedan sin usar.
    nes_notify #(.CLK_HZ(CLK_HZ), .ACTIVE_LOW(0)) u_notify (
        .clk             (clk_in),
        .valid           (ready_fsm),
        .data_in         (buttons),
        .data_out        (),
        .irq             (),
        .data_disponible (),
        .tx              (tx)
    );

    // ---- Logica SOLO para pruebas (si no se usa, se elimina sola) -----------
    // test_cnt[15] ~ 412 Hz, test_cnt[20] ~ 12.9 Hz, test_cnt[23] ~ 1.6 Hz
    reg [23:0] test_cnt = 24'd0;
    always @(posedge clk_in) test_cnt <= test_cnt + 24'd1;

    // Banderas "alguna vez": pasan a 1 y se quedan en 1 (nivel fijo, facil de medir)
    reg latch_seen = 1'b0;
    reg clock_seen = 1'b0;
    always @(posedge clk_in) begin
        if (latch_fsm) latch_seen <= 1'b1;
        if (clock_fsm) clock_seen <= 1'b1;
    end

    // ========================================================================
    //                    ASIGNACION DE SALIDAS (edita aqui)
    //
    // Funcionamiento normal (dejar SOLO estas tres lineas activas):
    // ========================================================================
    assign latch = latch_fsm;      // pin 25
    assign clock = clock_fsm;      // pin 26
    assign ready = ready_fsm;      // pin 36

    // ========================================================================
    // Pruebas: comenta la linea normal de arriba y descomenta UNA de estas.
    //
    //   Ver si las entradas llegan (nivel fijo: 3.3 V = 1, 0 V = 0):
    //     assign latch = rst_n;           // 1 sin presionar S1
    //     assign clock = start_read;      // 1 si start_read esta en alto
    //
    //   Ver si el reloj clk_in llega (onda cuadrada ~412 Hz en el pin 25;
    //   usa ~1 ms/div en el osciloscopio):
    //     assign latch = test_cnt[15];
    //
    //   Ver si la FSM llega a subir latch alguna vez (nivel fijo en el pin 26:
    //   0 V = nunca, 3.3 V = si lo hizo). No depende de la escala del osciloscopio:
    //     assign clock = latch_seen;
    //   (igual con clock_fsm:  assign clock = clock_seen;)
    //
    //   Forzar niveles fijos (ya comprobado que funciona):
    //     assign latch = 1'b1;
    //     assign clock = 1'b0;
    // ========================================================================

endmodule
