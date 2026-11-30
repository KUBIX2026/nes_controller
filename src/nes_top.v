// ============================================================================
// nes_top.v  -  Top para la Tang Nano 9K (GW1NR-9)
//
//   clk          : reloj de 27 MHz (pin 52)
//   s1           : RESET (boton S1, activo en bajo: presionado = 0 = rst_n = 0)
//   nes_latch    : -> pin LATCH del control
//   nes_clock    : -> pin CLOCK del control
//   nes_data     : <- pin DATA  del control
//   buttons[7:0] : estado de los 8 botones (1 = presionado), se actualiza una
//                  vez por lectura, cuando ready = 1.
//   irq          : pulso de ~10 us cuando cambia el estado de los botones
//   uart_tx      : texto "0xHH\r\n" a 115200 8N1 cuando cambian los botones
//                  (se ve en minicom por el puerto USB del BL702)
//
// Orden:  [0]=A [1]=B [2]=Select [3]=Start [4]=Up [5]=Down [6]=Left [7]=Right
//
// ATENCION: el control NES trabaja a 5 V; los pines de la Tang Nano 9K son de
// 3.3 V. Usa un adaptador de nivel (o alimenta el control a 3.3 V).
// ============================================================================
module nes_top #(
    parameter CLK_HZ    = 27_000_000,
    parameter PERIOD_US = 16_600,
    parameter BAUD      = 115_200
) (
    input  wire       clk,
    input  wire       s1,
    output wire       nes_latch,
    output wire       nes_clock,
    input  wire       nes_data,
    output wire [7:0] buttons,
    output wire       irq,
    output wire       uart_tx
);

    // ---- Sincronizadores de entradas asincronas ---------------------------
    // rst_sync arranca en 0 -> reset de encendido automatico (2 ciclos).
    reg [1:0] rst_sync = 2'b00;
    reg [1:0] dat_sync = 2'b11;

    always @(posedge clk) begin
        rst_sync <= {rst_sync[0], s1};
        dat_sync <= {dat_sync[0], nes_data};
    end

    wire rst_n = rst_sync[1];
    wire data  = dat_sync[1];

    // ---- Disparo periodico de lectura -------------------------------------
    wire start_read;

    poll_timer #(.CLK_HZ(CLK_HZ), .PERIOD_US(PERIOD_US)) u_poll (
        .clk_in     (clk),
        .rst_n      (rst_n),
        .start_read (start_read)
    );

    // ---- Driver NES ---------------------------------------------------------
    wire       ready;
    wire [7:0] buttons_drv;

    nes_driver #(.CLK_HZ(CLK_HZ)) u_driver (
        .clk_in     (clk),
        .rst_n      (rst_n),
        .start_read (start_read),
        .data       (data),
        .latch      (nes_latch),
        .clock      (nes_clock),
        .ready      (ready),
        .buttons    (buttons_drv)
    );

    // ---- Captura del byte cuando ready = 1 --------------------------------
    reg [7:0] buttons_q;
    always @(posedge clk) begin
        if (!rst_n)      buttons_q <= 8'd0;
        else if (ready)  buttons_q <= buttons_drv;
    end

    assign buttons = buttons_q;

    // ---- Interrupcion + UART ------------------------------------------------
    // El driver ya entrega 1 = presionado, por eso ACTIVE_LOW = 0.
    wire [7:0] notify_data;   // sin uso externo (es igual a buttons)

    nes_notify #(
        .CLK_HZ        (CLK_HZ),
        .BAUD          (BAUD),
        .ACTIVE_LOW    (0),
        .IRQ_ON_CHANGE (1),   // 0 = irq en cada lectura (60 Hz)
        .SEND_RELEASE  (1)    // 0 = UART solo al presionar
    ) u_notify (
        .clk      (clk),
        .valid    (ready),
        .data_in  (buttons_drv),
        .data_out (notify_data),
        .irq      (irq),
        .tx       (uart_tx)
    );

endmodule
