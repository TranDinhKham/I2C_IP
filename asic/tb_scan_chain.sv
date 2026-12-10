//==============================================================================
// File      : tb_scan_chain.sv
// Mo ta     : Kiem tra chuoi scan cua netlist i2c_master_sky130_scan.v
//             (mo phong mac cong voi mo hinh cell Sky130).
//
//   S1 Reset + unload : reset xong, bat scan_en, dich ra SCAN_LEN bit.
//                      Phai doc dung gia tri reset cua tung FF theo thu tu
//                      chuoi (FF reset 0 -> 0, FF set 1 -> 1).
//   S2 Shift-through  : dich vao mot chuoi bit gia ngau nhien (LFSR) dai
//                      SCAN_LEN + 64 bit. Sau s nhip dich, scan_out phai bang
//                      bit thu (s - SCAN_LEN) da dua vao -> chuoi lien mach,
//                      dung chieu dai, khong dao bit, khong ket.
//   S3 Mau co dinh    : dich 0000..., 1111..., 0011 0011... qua chuoi (mau
//                      chuan de kiem tra chuoi scan: bat loi ket 0/ket 1 va
//                      loi chap hai FF canh nhau).
//
//   Tham so (run_frontend.py truyen vao bang -D):
//     SCAN_LEN : so FF trong chuoi
//     SCAN_RST : chuoi bit "01..." dai SCAN_LEN, ky tu i = gia tri reset cua
//                FF thu i (i = 0 la FF gan scan_in)
//==============================================================================
`timescale 1ns/1ps
module tb_scan_chain;
`ifndef SCAN_LEN
    `define SCAN_LEN 76
`endif
    localparam integer N     = `SCAN_LEN;
    localparam integer EXTRA = 64;

    reg clk = 0, rst_n = 0;
    reg scan_en = 0, scan_in = 0;
    wire scan_out;
    always #5 clk = ~clk;

    // Ngo vao chuc nang giu co dinh (bus I2C ranh: SCL = SDA = 1)
    wire [7:0] rdata;
    wire wdata_taken, rdata_valid, busy, done, ack_err, scl_oe, sda_oe;
    i2c_master dut (
        .clk(clk), .rst_n(rst_n), .start(1'b0), .rw(1'b0), .slave_addr(7'h00),
        .use_reg(1'b0), .reg_addr(8'h00), .nbytes(8'h00), .wdata(8'h00),
        .wdata_taken(wdata_taken), .rdata(rdata), .rdata_valid(rdata_valid),
        .busy(busy), .done(done), .ack_err(ack_err),
        .scl_i(1'b1), .scl_oe(scl_oe), .sda_i(1'b1), .sda_oe(sda_oe),
        .scan_en(scan_en), .scan_in(scan_in), .scan_out(scan_out)
    );

    integer errs = 0, checks = 0;
    task automatic chk(input bit cond, input string msg);
        checks++;
        if (!cond) begin
            errs++;
            if (errs <= 10) $display("[%0t] ERROR: %s", $time, msg);
        end
    endtask

    // Dich dung 1 nhip. Goi khi dang o giua 2 canh len (sau canh len >= 2 ns
    // hoac sau canh xuong): dat scan_in, cho canh len ke tiep (FF lay mau),
    // roi cho them 2 ns qua tre clk->Q (UNIT_DELAY = 1 ns).
    task automatic shift(input bit din);
        scan_in = din;
        @(posedge clk);
        #2;
    endtask

    bit pat [0:N+EXTRA-1];
    bit [15:0] lfsr;
    string rst_str;
    bit exp_bit;

    task automatic run_pattern(input string name);
        integer s;
        for (s = 1; s <= N + EXTRA; s++) begin
            shift(pat[s-1]);
            if (s >= N)
                chk(scan_out === pat[s-N],
                    $sformatf("%s: sau %0d nhip dich scan_out=%b, mong doi %b", name, s, scan_out, pat[s-N]));
        end
    endtask

    initial begin
        rst_str = `SCAN_RST;
        if (rst_str.len() != N) $fatal(1, "SCAN_RST dai %0d, mong doi %0d", rst_str.len(), N);

        // ---- S1: reset va dich ra ----
        repeat (3) @(posedge clk);
        @(negedge clk) rst_n = 1;
        @(negedge clk) scan_en = 1;
        #1;
        // Truoc nhip dich dau, scan_out = FF cuoi (vi tri N-1)
        for (integer s = 0; s < N; s++) begin
            exp_bit = (rst_str[N-1-s] == "1");
            chk(scan_out === exp_bit,
                $sformatf("S1: bit unload %0d (FF vi tri %0d) = %b, mong doi gia tri reset %b",
                          s, N-1-s, scan_out, exp_bit));
            shift(1'b0);
        end
        $display("S1 reset+unload: %0d bit da kiem", N);

        // ---- S2: chuoi gia ngau nhien ----
        lfsr = 16'hACE1;
        for (integer i = 0; i < N + EXTRA; i++) begin
            pat[i] = lfsr[0];
            lfsr = {lfsr[0] ^ lfsr[2] ^ lfsr[3] ^ lfsr[5], lfsr[15:1]};
        end
        run_pattern("S2 LFSR");
        $display("S2 shift-through LFSR: %0d nhip", N + EXTRA);

        // ---- S3: mau co dinh ----
        for (integer i = 0; i < N + EXTRA; i++) pat[i] = 1'b0;
        run_pattern("S3 all-0");
        for (integer i = 0; i < N + EXTRA; i++) pat[i] = 1'b1;
        run_pattern("S3 all-1");
        for (integer i = 0; i < N + EXTRA; i++) pat[i] = (i % 4) >= 2;
        run_pattern("S3 0011");
        $display("S3 mau 0000/1111/0011: xong");

        $display("--------------------------------------------------");
        if (errs == 0)
            $display("SCAN CHAIN TEST PASSED (%0d kiem tra, chuoi dai %0d FF)", checks, N);
        else
            $display("SCAN CHAIN TEST FAILED: %0d / %0d kiem tra loi", errs, checks);
        $display("--------------------------------------------------");
        if (errs != 0) $fatal(1, "SCAN CHAIN TEST FAILED");
        $finish;
    end

    initial begin
        #5_000_000;
        $fatal(1, "TIMEOUT");
    end
endmodule
