`timescale 1ns/1ps
// Testbench de peripheral_nes con CLK_FREQ = 1 MHz para simular rapido:
//   6 us del NES = 6 ciclos; DAV_CYCLES = 1e6/1e5 = 10; periodo de sondeo 16600 ciclos.
// Uso (desde rtl/):  make sim_nes
module perip_nes_TB;

  localparam CLK_FREQ   = 1_000_000;
  localparam DAV_CYCLES = CLK_FREQ / 100000;

  reg         clk = 1'b0;
  reg         reset = 1'b1;
  reg  [15:0] d_in = 16'b0;
  reg         cs = 1'b0;
  reg  [4:0]  addr = 5'b0;
  reg         rd = 1'b0;
  reg         wr = 1'b0;
  wire [31:0] d_out;
  wire        nes_latch, nes_clock, nes_data;
  wire        interrupt_request;
  integer     errors = 0;

  // ---- Modelo del control (4021): data = ~boton, activo en bajo ----
  reg [7:0] pad_btn = 8'h00;            // 1 = presionado
  reg [3:0] idx = 4'd0;
  always @(posedge nes_latch) idx = 4'd0;
  always @(posedge nes_clock) idx = idx + 4'd1;
  assign nes_data = (idx < 4'd8) ? ~pad_btn[idx[2:0]] : 1'b1;

  peripheral_nes #(.CLK_FREQ(CLK_FREQ)) uut (
    .clk(clk), .reset(reset), .d_in(d_in), .cs(cs), .addr(addr),
    .rd(rd), .wr(wr), .d_out(d_out),
    .nes_latch(nes_latch), .nes_clock(nes_clock), .nes_data(nes_data),
    .interrupt_request(interrupt_request)
  );

  always #500 clk = ~clk;

  task check;
    input [31:0] got;
    input [31:0] expected;
    input [255:0] what;
    begin
      if (got !== expected) begin
        errors = errors + 1;
        $display("ERROR %0s: obtenido 0x%08x, esperado 0x%08x (t=%0t)", what, got, expected, $time);
      end else
        $display("ok    %0s = 0x%08x", what, got);
    end
  endtask

  // Lectura de un registro: cs/addr antes del flanco, d_out valido despues
  task read_reg;
    input  [4:0]  a;
    output [31:0] v;
    begin
      @(negedge clk); cs = 1'b1; rd = 1'b1; addr = a;
      @(posedge clk); #1;
      v = d_out;
      @(negedge clk); cs = 1'b0; rd = 1'b0; addr = 5'h00;
    end
  endtask

  // Espera el flanco de subida de la interrupcion (con limite de tiempo)
  task wait_irq;
    integer n;
    begin
      n = 0;
      while (!interrupt_request && n < 40000) begin
        @(posedge clk); n = n + 1;
      end
      if (!interrupt_request) begin
        errors = errors + 1;
        $display("ERROR: no llego interrupt_request en 40000 ciclos");
      end
    end
  endtask

  // Espera a que baje la interrupcion
  task wait_fall;
    integer n;
    begin
      n = 0;
      while (interrupt_request && n < 1000) begin
        @(posedge clk); n = n + 1;
      end
    end
  endtask

  // Monitor: cada pulso de interrupt_request debe durar exactamente DAV_CYCLES ciclos
  integer width = 0;
  integer pulses = 0;
  reg     prev_irq = 1'b0;
  always @(posedge clk) begin
    #1;
    if (reset) begin
      width = 0; prev_irq = 1'b0;
    end else begin
      if (interrupt_request) width = width + 1;
      if (prev_irq && !interrupt_request) begin
        pulses = pulses + 1;
        if (width != DAV_CYCLES) begin
          errors = errors + 1;
          $display("ERROR: pulso %0d dura %0d ciclos, esperado %0d", pulses, width, DAV_CYCLES);
        end
        width = 0;
      end
      prev_irq = interrupt_request;
    end
  end

  reg [31:0] v;

  initial begin
    $dumpfile("perip_nes_TB.vcd");
    $dumpvars(0, perip_nes_TB);

    // ---- Reset ----
    repeat (4) @(posedge clk);
    @(negedge clk); reset = 1'b0;
    read_reg(5'h10, v); check(v, 32'h0, "BUTTONS tras reset");
    read_reg(5'h14, v); check(v, 32'h0, "DONE tras reset");

    // ---- Primera lectura: A + Select + Right = 0x85 ----
    pad_btn = 8'h85;
    wait_irq();
    // interrupcion independiente de cs (cs=0 en este momento)
    check({31'b0, interrupt_request}, 32'h1, "irq con cs=0");
    read_reg(5'h14, v); check(v, 32'h1, "DONE durante el pulso");
    wait_fall();
    read_reg(5'h14, v); check(v, 32'h0, "DONE tras el pulso (no persistente)");
    read_reg(5'h10, v); check(v, 32'h85, "BUTTONS = 0x85");

    // ---- Offsets no decodificados leen 0; cs=0 conserva d_out ----
    read_reg(5'h04, v); check(v, 32'h0, "offset 0x04 sin registro");
    read_reg(5'h11, v); check(v, 32'h0, "offset 0x11 no alineado");
    read_reg(5'h10, v);
    @(negedge clk); cs = 1'b0; addr = 5'h14;                 // cs=0: no cambia
    @(posedge clk); #1; check(d_out, 32'h85, "d_out con cs=0 conserva");

    // ---- Escrituras ignoradas ----
    @(negedge clk); cs = 1'b1; wr = 1'b1; addr = 5'h10; d_in = 16'hFFFF;
    @(posedge clk); #1;
    @(negedge clk); cs = 1'b0; wr = 1'b0;
    read_reg(5'h10, v); check(v, 32'h85, "BUTTONS tras escribir 0xFFFF");
    @(negedge clk); cs = 1'b1; wr = 1'b1; addr = 5'h14; d_in = 16'h0000;
    @(posedge clk); #1;
    @(negedge clk); cs = 1'b0; wr = 1'b0;

    // ---- Cambio de botones: todos, luego ninguno ----
    pad_btn = 8'hFF;
    wait_irq(); wait_fall();
    read_reg(5'h10, v); check(v, 32'hFF, "BUTTONS = 0xFF");
    pad_btn = 8'h00;
    wait_irq(); wait_fall();
    read_reg(5'h10, v); check(v, 32'h00, "BUTTONS = 0x00");

    // ---- Los 8 bits, uno a uno ----
    begin : un_boton
      integer b;
      for (b = 0; b < 8; b = b + 1) begin
        pad_btn = 8'h01 << b;
        wait_irq(); wait_fall();
        read_reg(5'h10, v);
        check(v, 32'h1 << b, "boton individual");
      end
    end

    // ---- Reset a mitad de operacion: BUTTONS vuelve a 0 ----
    @(negedge clk); reset = 1'b1;
    repeat (3) @(posedge clk);
    @(negedge clk); reset = 1'b0;
    read_reg(5'h10, v); check(v, 32'h0, "BUTTONS tras reset intermedio");

    $display("pulsos de interrupcion medidos: %0d (cada uno de ancho DAV_CYCLES)", pulses);
    if (pulses < 11) begin
      errors = errors + 1;
      $display("ERROR: se esperaban al menos 11 pulsos");
    end
    if (errors == 0) $display("PRUEBA OK: peripheral_nes");
    else             $display("PRUEBA FALLIDA: %0d errores", errors);
    $finish;
  end

endmodule
