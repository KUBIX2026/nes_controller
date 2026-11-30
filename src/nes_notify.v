// nes_notify.v
// Recibe el byte de botones del driver NES y entrega:
//   - irq      : pulso de IRQ_CYCLES ciclos de reloj cuando hay un byte nuevo
//   - data_out : ultimo byte de botones, estable (1 = presionado)
//   - tx       : UART 8N1 para minicom, envia "0xHH\r\n" cuando cambian los botones
//
// Conexion: valid = pulso de 1 ciclo cuando el byte esta completo
//           data_in = byte de 8 bits (A,B,Select,Start,Up,Down,Left,Right)
module nes_notify #(
    parameter CLK_HZ        = 27_000_000,
    parameter BAUD          = 115_200,
    parameter ACTIVE_LOW    = 1,    // 1: el byte llega con 0 = presionado (como el NES)
    parameter IRQ_ON_CHANGE = 1,    // 1: irq solo si cambia el byte; 0: en cada byte
    parameter SEND_RELEASE  = 1,    // 1: UART tambien al soltar; 0: solo al presionar
    parameter IRQ_CYCLES    = 270,  // ancho del irq (270 ciclos = 10 us a 27 MHz)
    parameter DAV_CYCLES    = 270   // ancho de data_disponible (minimo pedido: 30)
)(
    input            clk,
    input            valid,
    input      [7:0] data_in,
    output reg [7:0] data_out,
    output reg       irq,
    output reg       data_disponible,  // sube junto con data_out valido, en CADA lectura
    output           tx
);
    localparam DIV = CLK_HZ / BAUD;

    wire [7:0] btn = ACTIVE_LOW ? ~data_in : data_in;

    reg [7:0]  prev    = 8'h00;
    reg [15:0] irq_cnt = 0;
    reg [15:0] dav_cnt = 0;
    initial begin data_out = 8'h00; irq = 1'b0; data_disponible = 1'b0; end

    // ---------------- deteccion de cambio e IRQ ----------------
    reg        start_msg = 1'b0;
    reg [7:0]  msg_data  = 8'h00;
    wire       changed   = (btn != prev);

    always @(posedge clk) begin
        start_msg <= 1'b0;

        if (irq_cnt != 0) begin
            irq_cnt <= irq_cnt - 1'b1;
            if (irq_cnt == 1) irq <= 1'b0;
        end

        if (dav_cnt != 0) begin
            dav_cnt <= dav_cnt - 1'b1;
            if (dav_cnt == 1) data_disponible <= 1'b0;
        end

        // data_disponible NO se re-dispara mientras esta en alto: el ancho es
        // siempre DAV_CYCLES, sin importar cuantas veces llegue "valid".
        if (valid && !data_disponible) begin
            data_disponible <= 1'b1;
            dav_cnt         <= DAV_CYCLES;
        end

        if (valid) begin
            data_out <= btn;
            prev     <= btn;
            if (changed || !IRQ_ON_CHANGE) begin
                irq     <= 1'b1;
                irq_cnt <= IRQ_CYCLES;
            end
            if (changed && (SEND_RELEASE || btn != 8'h00)) begin
                msg_data  <= btn;
                start_msg <= 1'b1;
            end
        end
    end

    // ---------------- UART TX ----------------
    function [7:0] hexchar(input [3:0] n);
        hexchar = (n < 10) ? (8'h30 + n) : (8'h37 + n);
    endfunction

    reg [3:0]  msg_idx  = 4'd6;       // 6 = inactivo
    reg        tx_busy  = 1'b0;
    reg [9:0]  sh       = 10'h3FF;
    reg [15:0] baud_cnt = 0;
    reg [3:0]  bit_cnt  = 0;
    reg [7:0]  cur_byte;

    always @(*) begin
        case (msg_idx)
            4'd0:    cur_byte = "0";
            4'd1:    cur_byte = "x";
            4'd2:    cur_byte = hexchar(msg_data[7:4]);
            4'd3:    cur_byte = hexchar(msg_data[3:0]);
            4'd4:    cur_byte = 8'h0D;
            default: cur_byte = 8'h0A;
        endcase
    end

    assign tx = sh[0];

    always @(posedge clk) begin
        if (!tx_busy) begin
            if (msg_idx < 4'd6) begin
                sh       <= {1'b1, cur_byte, 1'b0};
                tx_busy  <= 1'b1;
                baud_cnt <= 0;
                bit_cnt  <= 0;
                msg_idx  <= msg_idx + 1'b1;
            end else if (start_msg) begin
                msg_idx  <= 4'd0;
            end
        end else begin
            if (baud_cnt == DIV - 1) begin
                baud_cnt <= 0;
                sh       <= {1'b1, sh[9:1]};
                if (bit_cnt == 4'd9) tx_busy <= 1'b0;
                else                 bit_cnt <= bit_cnt + 1'b1;
            end else begin
                baud_cnt <= baud_cnt + 1'b1;
            end
        end
    end
endmodule
