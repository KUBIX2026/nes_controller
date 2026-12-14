`timescale 1ns/1ps
// Testbench del SoC completo con el firmware real (test_nes.c, interrupciones).
// Uso (desde rtl/):  make sim_nes_irq   /   make view_nes_irq
// Para simular rapido, el Makefile fija PERIOD_US = 1000: una lectura del
// control cada 1 ms en vez de 16,6 ms. Las repeticiones se cuentan en lecturas.
module soc_nes_irq_TB;

  reg        clk = 1'b0;
  reg        rst_n = 1'b0;
  wire       TXD, nes_latch, nes_clock, nes_data;
  integer    errors = 0;

  always #18.5 clk = ~clk;                  // ~27 MHz

  // ---- Modelo del control (4021): activo en bajo ----
  // bit 0 a 7: A, B, Select, Start, Up, Down, Left, Right (1 = presionado)
  reg [7:0] botones = 8'h00;
  reg [3:0] idx = 4'd0;
  always @(posedge nes_latch) idx = 4'd0;
  always @(posedge nes_clock) idx = idx + 4'd1;
  assign nes_data = (idx < 4'd8) ? ~botones[idx[2:0]] : 1'b1;

  soc_nes_tang_nano_9k uut (
    .clk27(clk), .rst_n(rst_n),
    .nes_latch(nes_latch), .nes_clock(nes_clock), .nes_data(nes_data),
    .RXD(1'b1), .TXD(TXD)
  );

  // ---- Senales internas con nombres claros para GTKWave ----
  wire        irq        = uut.soc_0.nes_interrupt_request;
  wire        mie        = uut.soc_0.CPU.mstatus;
  wire        en_isr     = uut.soc_0.CPU.mcause;
  wire [31:0] mem_addr   = uut.soc_0.mem_addr;
  wire        lee_nes    = uut.soc_0.cs[10];

  // ---- Receptor UART, 57600 8N1. Cuenta lineas por su primera letra ----
  localparam BIT_NS = 17361;
  reg [7:0] rx, caracter = " ", primera = 0;
  integer   i, nA = 0, nB = 0, nStart = 0, nUp = 0;
  reg       contar = 1'b0;                  // ignora el texto de bienvenida
  always begin
    @(negedge TXD);
    #(BIT_NS * 3 / 2);
    for (i = 0; i < 8; i = i + 1) begin rx[i] = TXD; #(BIT_NS); end
    caracter = rx;
    if (rx == 8'd10) begin
      $display("   [t = %0d us]", $time / 1000);
      if (contar) case (primera)
        "A": nA = nA + 1;
        "B": nB = nB + 1;
        "S": nStart = nStart + 1;
        "U": nUp = nUp + 1;
        default: begin errors = errors + 1; $display("ERROR: linea inesperada"); end
      endcase
      primera = 0;
    end else if (rx != 8'd13) begin
      $write("%c", rx);
      if (primera == 0) primera = rx;
    end
  end

  // ---- Una ISR por lectura: se compara irq con entradas a la ISR ----
  integer nirq = 0, nisr = 0;
  reg     en_isr_d = 1'b0;
  always @(posedge clk) if (contar) begin
    if (irq) nirq = nirq + 1;
    if (en_isr && !en_isr_d) nisr = nisr + 1;
    en_isr_d = en_isr;
  end

  task check;
    input integer got, expected;
    input [8*24-1:0] what;
    if (got !== expected) begin
      errors = errors + 1;
      $display("ERROR %0s: obtenido %0d, esperado %0d", what, got, expected);
    end else $display("ok    %0s = %0d", what, got);
  endtask

  initial begin
    $dumpfile("soc_nes_irq_TB.fst");
    $dumpvars(0, clk, rst_n, botones, nes_latch, nes_clock, nes_data,
                 irq, mie, en_isr, lee_nes, mem_addr, TXD, caracter,
                 nirq, nisr);
    #1000 rst_n = 1'b1;
    #15500000 contar = 1'b1;                // fin del texto de bienvenida

    $display("-- A: pulsacion breve");
    botones = 8'h01; #3000000 botones = 8'h00; #3000000;

    $display("-- Start, y B pulsado y soltado mientras la UART imprime");
    botones = 8'h08; #1100000 botones = 8'h02; #1100000 botones = 8'h00; #4000000;

    $display("-- Up mantenido 45 lecturas: 1 + repeticiones en 30, 36 y 42");
    botones = 8'h10; #45000000 botones = 8'h00; #3000000;

    check(nA, 1, "A");  check(nB, 1, "B");
    check(nStart, 1, "Start");  check(nUp, 4, "Up");
    check(nisr, nirq, "ISR por lectura");
    if (errors == 0) $display("PRUEBA OK: SoC NES por interrupciones");
    else             $display("PRUEBA FALLIDA: %0d errores", errors);
    $finish;
  end
endmodule
