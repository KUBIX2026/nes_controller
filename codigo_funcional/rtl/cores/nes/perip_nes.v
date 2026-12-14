// ============================================================================
// perip_nes.v  -  Wrapper de registros del control NES (modulo peripheral_nes)
//
// Misma interfaz de bus que perip_ps2.v / perip_test.v. Registros SOLO de
// lectura (offsets en bytes dentro de la base 0x0049_0000, cs[10]):
//
//   0x10  NES_BUTTONS  [7:0]  1 = presionado. A,B,Select,Start,Up,Down,Left,Right
//                             (bit 0 a bit 7). Persistente: conserva el valor de
//                             la ultima lectura completa del control. Reset = 0.
//   0x14  NES_DONE     [0]    data_disponible de nes_notify: pulso de
//                             DAV_CYCLES ciclos (~10 us) al terminar cada
//                             lectura. NO es persistente. Reset = 0.
//
// Las escrituras se ignoran: no modifican botones ni reconocen la interrupcion.
// Cualquier otro offset lee 0. Solo se decodifican addr[4:0]; los bits
// mem_addr[15:5] no se usan, asi que 0x30, 0x34, 0x50... repiten 0x10, 0x14.
//
// Lectura: d_out es un registro que se actualiza en cada ciclo con cs=1
// (igual que perip_ps2.v); con cs=0 conserva su valor. rd y wr son puertos de
// interfaz sin uso.
//
// Nucleo: nes_driver (cores/nes). El wrapper agrega: sincronizador de DATA,
// poll_timer (start_read cada 16.6 ms), nes_notify (ensancha ready 1 ciclo ->
// data_disponible, visible en NES_DONE) y el registro buttons_q, porque buttons
// del driver solo es valido cuando ready = 1.
// interrupt_request = ready: pulso de 1 ciclo por lectura, sin depender de cs.
// La CPU memoriza la peticion (interrupt_request_sticky). Un pulso mas largo
// seguiria activo al entrar a la ISR y la ejecutaria dos veces.
// ============================================================================
module peripheral_nes #(
  parameter CLK_FREQ  = 27_000_000,
  parameter PERIOD_US = 16600            // ~60 Hz
) (
  input             clk,
  input             reset,               // activo en ALTO (como perip_ps2)
  input      [15:0] d_in,                // sin uso: no hay registros de escritura
  input             cs,
  input      [4:0]  addr,                // 5 LSB de mem_addr
  input             rd,                  // sin uso
  input             wr,                  // sin uso
  output reg [31:0] d_out,

  output            nes_latch,           // hacia el control NES
  output            nes_clock,
  input             nes_data,

  output            interrupt_request    // = ready (1 ciclo por lectura)
);

  reg  [1:0] s;
  reg  [1:0] dat_sync = 2'b11;           // sincronizador de nes_data (entrada asincrona)
  reg  [7:0] buttons_q = 8'd0;           // botones de la ultima lectura completa
  wire       start_read;
  wire       ready;
  wire [7:0] buttons;
  wire       data_disponible;
  wire       rst_n = ~reset;

  always @(*) begin
    if (cs) begin
      case (addr)
        5'h10: s = 2'b01;                // NES_BUTTONS
        5'h14: s = 2'b10;                // NES_DONE
        default: s = 2'b00;
      endcase
    end else begin
      s = 2'b00;
    end
  end

  always @(posedge clk) begin
    if (reset) begin
      d_out <= 32'b0;
    end else if (cs) begin
      case (s)
        2'b01: d_out <= {24'b0, buttons_q};
        2'b10: d_out <= {31'b0, data_disponible};
        default: d_out <= 32'b0;
      endcase
    end
  end

  always @(posedge clk) dat_sync <= {dat_sync[0], nes_data};

  always @(posedge clk) begin
    if (reset)      buttons_q <= 8'd0;
    else if (ready) buttons_q <= buttons;
  end

  assign interrupt_request = ready;

  poll_timer #(.CLK_HZ(CLK_FREQ), .PERIOD_US(PERIOD_US)) u_poll (
    .clk_in     (clk),
    .rst_n      (rst_n),
    .start_read (start_read)
  );

  nes_driver #(.CLK_FREQ(CLK_FREQ)) nes_0 (
    .clk_in     (clk),
    .rst_n      (rst_n),
    .start_read (start_read),
    .data       (dat_sync[1]),
    .latch      (nes_latch),
    .clock      (nes_clock),
    .ready      (ready),
    .buttons    (buttons)
  );

  nes_notify #(.CLK_HZ(CLK_FREQ)) u_notify (
    .clk             (clk),
    .ready           (ready),
    .data_disponible (data_disponible)
  );

endmodule
