// ---------------------------------------------------------------------------
// nes_fsm.v  -  Bloque "Maquina de Estados Finitos"
//
// Estados (one-hot): RESET, START, LATCH, CLK_LOW, READ, CLK_HIGH, READY
//
//   RESET    -> START
//   START    --[start_read=1]--> LATCH         (espera con start_read=0)
//   LATCH    --[time_done_latch=1]--> CLK_LOW  (12 us)
//   CLK_LOW  --[time_done_clk=1]--> READ       (6 us)
//   READ     --[bits_done=0]--> CLK_HIGH       (1 ciclo: shift_en y cnt_en)
//   CLK_HIGH --[time_done_clk=1]--> READY      si bits_done=1 (8 bits leidos)
//                               --> CLK_LOW    si bits_done=0 (faltan bits)
//   READY    -> START
//
// Salidas tipo Moore. Con codificacion one-hot, latch y clock salen
// directamente de un flip-flop (sin glitches hacia el control).
// ---------------------------------------------------------------------------
module nes_fsm (
    input  wire clk_in,
    input  wire rst_n,
    input  wire start_read,
    input  wire time_done_clk,
    input  wire time_done_latch,
    input  wire bits_done,

    output wire latch,
    output wire clock,
    output wire ready,
    output wire time_rst,
    output wire shift_en,
    output wire cnt_en
);
    // Indices de los bits one-hot
    localparam S_RESET    = 0;
    localparam S_START    = 1;
    localparam S_LATCH    = 2;
    localparam S_CLK_LOW  = 3;
    localparam S_READ     = 4;
    localparam S_CLK_HIGH = 5;
    localparam S_READY    = 6;

    reg [6:0] state = 7'b000_0001;           // RESET
    reg [6:0] next;

    // Registro de estado
    always @(posedge clk_in) begin
        if (!rst_n) state <= 7'b000_0001;    // rst_n = 0 -> RESET
        else        state <= next;
    end

    // Logica de siguiente estado
    always @(*) begin
        next = 7'b000_0000;
        case (1'b1)
            state[S_RESET]:
                next[S_START] = 1'b1;

            state[S_START]:
                if (start_read) next[S_LATCH] = 1'b1;
                else            next[S_START] = 1'b1;

            state[S_LATCH]:
                if (time_done_latch) next[S_CLK_LOW] = 1'b1;
                else                 next[S_LATCH]   = 1'b1;

            state[S_CLK_LOW]:
                if (time_done_clk) next[S_READ]    = 1'b1;
                else               next[S_CLK_LOW] = 1'b1;

            state[S_READ]:
                if (!bits_done) next[S_CLK_HIGH] = 1'b1;
                else            next[S_READY]    = 1'b1;   // defensivo (no ocurre)

            state[S_CLK_HIGH]:
                if (!time_done_clk) next[S_CLK_HIGH] = 1'b1;
                else if (bits_done) next[S_READY]    = 1'b1;
                else                next[S_CLK_LOW]  = 1'b1;

            state[S_READY]:
                next[S_START] = 1'b1;

            default:
                next[S_RESET] = 1'b1;        // estado ilegal -> RESET
        endcase
    end

    // Salidas (segun la tabla de cada estado del diagrama)
    //                 latch clock ready time_rst shift_en cnt_en
    // RESET             0     0     0      1        0       0
    // START             0     0     0      1        0       0
    // LATCH             1     0     0      0        0       0
    // CLK_LOW           0     0     0      0        0       0
    // READ              0     0     0      1        1       1
    // CLK_HIGH          0     1     0      0        0       0
    // READY             0     0     1      1        0       0
    assign latch    = state[S_LATCH];
    assign clock    = state[S_CLK_HIGH];
    assign ready    = state[S_READY];
    assign time_rst = state[S_RESET] | state[S_START] | state[S_READ] | state[S_READY];
    assign shift_en = state[S_READ];
    assign cnt_en   = state[S_READ];

endmodule
