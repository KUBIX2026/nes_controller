module soc_nes_tang_nano_9k(
    input clk27,
    input rst_n,
    output nes_latch,
    output nes_clock,
    input nes_data,
    input RXD,
    output TXD
);

    SOC #(
        .UART_CLK_FREQ(27000000)
    ) soc_0 (
        .clk(clk27),
        .resetn(rst_n),
        .LEDS(),
        .RXD(RXD),
        .TXD(TXD),
        .interrupt_request(1'b0),
        .LP_CLK(),
        .LATCH(),
        .NOE(),
        .ROW(),
        .RGB0(),
        .RGB1(),
        .data_ps2(1'b1),
        .clk_ps2(1'b1),
        .nes_latch(nes_latch),
        .nes_clock(nes_clock),
        .nes_data(nes_data)
    );

endmodule
