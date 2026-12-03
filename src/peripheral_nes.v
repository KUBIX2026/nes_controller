// ============================================================================
// peripheral_nes.v  -  Control NES como periferico mapeado en memoria
//
// Misma interfaz que peripheral_test: el procesador (RV32I) pone cs/addr/wr/d_in
// y lee d_out. Instancia nes_driver (FSM + timer + contador + registro).
//
// Mapa de registros (offset = addr):
//
//   0x04  BUTTONS  (R)    [7:0] ultimo byte leido, 1 = presionado
//                         bit0=A 1=B 2=Select 3=Start 4=Up 5=Down 6=Left 7=Right
//   0x08  STATUS   (R)    bit0 = new_data  (hay un byte nuevo, se queda en 1)
//                         bit1 = busy      (lectura en curso)
//         STATUS   (W)    escribir 1 en bit0 borra new_data
//   0x0C  CONTROL  (R/W)  bit0 = start (W): pide una lectura (se autoborra)
//                         bit1 = auto: lecturas periodicas cada PERIOD_US
//                         bit2 = irq_en: habilita la salida irq
//
//   irq = irq_en & new_data   (nivel; se baja escribiendo 1 en STATUS bit0)
//
// Uso tipico (sondeo):  CONTROL = 0b010 (auto);  while (!(STATUS & 1));
//                       b = BUTTONS;  STATUS = 1;
// ============================================================================
module peripheral_nes #(
    parameter CLK_HZ    = 27_000_000,
    parameter PERIOD_US = 16_600            // 16.6 ms (~60 Hz) en modo auto
) (
    input             clk,
    input             reset,                // activo en alto (como la plantilla)
    input      [15:0] d_in,
    input             cs,
    input      [4:0]  addr,
    input             rd,
    input             wr,
    output reg [31:0] d_out,

    // Hacia el control NES (pines de la FPGA)
    output            nes_latch,
    output            nes_clock,
    input             nes_data,

    // Interrupcion hacia el procesador
    output            irq
);

    // ------------------------------------ regs and wires --------------------
    reg  [3:0] s;                            // selector (one-hot)
    reg  [7:0] buttons_q;
    reg        new_data, reading, start_req, auto_en, irq_en;
    wire       ready;
    wire [7:0] buttons_w;

    // Sincronizador de la linea DATA (entrada asincrona)
    reg [1:0] dat_sync = 2'b11;
    always @(posedge clk) dat_sync <= {dat_sync[0], nes_data};

    // ------------------------------------ address decoder -------------------
    always @(*) begin
        if (cs) begin
            case (addr)
                5'h04:   s = 4'b0001;        // BUTTONS
                5'h08:   s = 4'b0010;        // STATUS
                5'h0C:   s = 4'b0100;        // CONTROL
                default: s = 4'b0000;
            endcase
        end else
            s = 4'b0000;
    end

    // ------------------------------------ lecturas periodicas (modo auto) ---
    localparam integer PERIOD_CYCLES = (CLK_HZ / 1_000_000) * PERIOD_US;
    reg [23:0] auto_cnt;
    reg        auto_start;

    always @(posedge clk) begin
        if (reset || !auto_en) begin
            auto_cnt   <= 24'd0;
            auto_start <= 1'b0;
        end else if (auto_cnt == PERIOD_CYCLES - 1) begin
            auto_cnt   <= 24'd0;
            auto_start <= 1'b1;
        end else begin
            auto_cnt   <= auto_cnt + 24'd1;
            auto_start <= 1'b0;
        end
    end

    wire start_read = start_req | auto_start;

    // ------------------------------------ registros -------------------------
    always @(posedge clk) begin
        if (reset) begin
            buttons_q <= 8'd0;
            new_data  <= 1'b0;
            reading   <= 1'b0;
            start_req <= 1'b0;
            auto_en   <= 1'b0;
            irq_en    <= 1'b0;
        end else begin
            // El driver acepto la peticion (latch sube): se baja start_req
            if (nes_latch) begin
                start_req <= 1'b0;
                reading   <= 1'b1;
            end

            // Escrituras del procesador
            if (cs && wr) begin
                if (s[1] && d_in[0])         // STATUS: borrar new_data
                    new_data <= 1'b0;
                if (s[2]) begin              // CONTROL
                    auto_en <= d_in[1];
                    irq_en  <= d_in[2];
                    if (d_in[0]) start_req <= 1'b1;
                end
            end

            // Byte completo
            if (ready) begin
                buttons_q <= buttons_w;
                new_data  <= 1'b1;
                reading   <= 1'b0;
            end
        end
    end

    // ------------------------------------ mux de lectura --------------------
    always @(posedge clk) begin
        if (reset)
            d_out <= 32'd0;
        else if (cs) begin
            case (s)
                4'b0001: d_out <= {24'd0, buttons_q};
                4'b0010: d_out <= {30'd0, (start_req | reading), new_data};
                4'b0100: d_out <= {29'd0, irq_en, auto_en, 1'b0};
                default: d_out <= 32'd0;
            endcase
        end
    end

    assign irq = irq_en & new_data;

    // ------------------------------------ periferico a probar ---------------
    nes_driver #(.CLK_HZ(CLK_HZ)) u_nes (
        .clk_in     (clk),
        .rst_n      (~reset),
        .start_read (start_read),
        .data       (dat_sync[1]),
        .latch      (nes_latch),
        .clock      (nes_clock),
        .ready      (ready),
        .buttons    (buttons_w),
        .tx         ()
    );

endmodule
