//==============================================================================
// File      : debounce.v
// Mo ta     : Chong doi phim nhan + tao xung 1 chu ky khi nhan phim
//             Nut nhan co khi bi rung (bounce) vai ms -> chi chap nhan gia tri
//             moi khi no on dinh lien tuc CNT_MAX chu ky clock.
//==============================================================================
`timescale 1ns/1ps
module debounce #(
    parameter CNT_MAX = 1_000_000       // 10 ms @ 100 MHz
)(
    input  wire clk,
    input  wire rst_n,
    input  wire btn_in,                 // tin hieu tu nut nhan (bat dong bo)
    output reg  btn_level,              // muc da chong doi
    output wire btn_pulse               // xung 1 chu ky khi nhan xuong
);

    // Do rong bo dem tu tinh theo CNT_MAX (1_000_000 -> 20 bit)
    localparam integer W = (CNT_MAX > 1) ? $clog2(CNT_MAX) : 1;

    reg [1:0]   sync;
    reg [W-1:0] cnt;
    reg         btn_level_d;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync        <= 2'b00;
            cnt         <= {W{1'b0}};
            btn_level   <= 1'b0;
            btn_level_d <= 1'b0;
        end else begin
            sync        <= {sync[0], btn_in};
            btn_level_d <= btn_level;
            if (sync[1] == btn_level)
                cnt <= {W{1'b0}};                   // khong doi -> xoa bo dem
            else if (cnt == CNT_MAX - 1) begin
                cnt       <= {W{1'b0}};
                btn_level <= sync[1];               // on dinh du lau -> chap nhan
            end else
                cnt <= cnt + 1'b1;
        end
    end

    assign btn_pulse = btn_level & ~btn_level_d;

endmodule
