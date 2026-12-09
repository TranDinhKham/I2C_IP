//==============================================================================
// File      : i2c_ref_model.sv
// Mo ta     : Mo hinh chuan (golden/reference model) muc giao dich + scoreboard
//             cho loi i2c_master. CHI dung cho mo phong.
//
// Nguyen tac doc lap:
//   - Chi quan sat cong phia he thong (start, rw, slave_addr, use_reg, reg_addr,
//     nbytes, wdata, wdata_taken, rdata, rdata_valid, busy, done, ack_err)
//     va hai day bus SCL/SDA. KHONG doc bat ky tin hieu ben trong DUT.
//   - Tu mo ta giao dich (chot luc start duoc nhan) va phan hoi cua slave tren
//     day, mo hinh SINH RA chuoi su kien bus mong doi theo dac ta:
//        Ghi truc tiep : S AW a D0 a ... Dn a P
//        Ghi thanh ghi : S AW a R a D0 a ... Dn a P
//        Doc truc tiep : S AR a D0 A ... Dn NA P
//        Doc thanh ghi : S AW a R a Sr AR a D0 A ... Dn NA P
//        (a = ACK/NACK do slave lai; NACK -> master phai phat P ngay)
//     va du doan cac dau ra: ack_err tai done, so xung wdata_taken,
//     so xung rdata_valid va gia tri rdata.
//   - Bo giai ma bus (decoder) bien SCL/SDA thanh su kien START/STOP/BYTE(9 bit);
//     scoreboard so tung su kien voi mo hinh.
//
// Phan dinh ai lai bit:
//   master lai : bit dia chi + R/W, byte thanh ghi, byte du lieu ghi, A/NA khi doc,
//                vi tri START / Sr / STOP  -> SO SANH voi mo hinh
//   slave lai  : ACK/NACK khi ghi, byte du lieu khi doc -> la DAU VAO cua mo hinh
//
// Du lieu ghi: theo hop dong giao dien (xem i2c_master.v), byte thu k ma host
// cung cap la gia tri wdata tai canh clk ma IP lay byte (xung wdata_taken thu k).
//
// Ket qua: task report() in
//   REF_MODEL giao_dich=.. huy_do_reset=.. so_sanh=.. sai=..
//   REF_MODEL_PASSED | REF_MODEL_FAILED
//==============================================================================
`timescale 1ns/1ps
module i2c_ref_model #(
    parameter integer DONE_TIMEOUT_CLK = 100_000,  // cho done sau STOP (chu ky clk)
    parameter integer VERBOSE          = 0
)(
    input wire       clk,
    input wire       rst_n,
    input wire       start,
    input wire       rw,
    input wire [6:0] slave_addr,
    input wire       use_reg,
    input wire [7:0] reg_addr,
    input wire [7:0] nbytes,
    input wire [7:0] wdata,
    input wire       wdata_taken,
    input wire [7:0] rdata,
    input wire       rdata_valid,
    input wire       busy,
    input wire       done,
    input wire       ack_err,
    input wire       scl,
    input wire       sda
);
    localparam integer EV_START = 1, EV_STOP = 2, EV_BYTE = 3;

    integer n_txn = 0;        // giao dich da kiem xong
    integer n_abort = 0;      // giao dich bi reset cat ngang
    integer n_cmp = 0;        // so phep so sanh
    integer n_err = 0;        // so sai khac
    integer n_done_total = 0; // so xung done quan sat duoc

    task automatic cmp(input logic cond, input string what);
        n_cmp++;
        if (cond !== 1'b1) begin
            n_err++;
            if (n_err <= 50) $display("[%0t ns] REF_MODEL_MISMATCH: %s", $time, what);
        end
    endtask

    //==========================================================================
    // 1) Phia he thong: mo ta giao dich, du lieu host, dau ra cua IP
    //==========================================================================
    // Moi muc trong hang doi gan ma giao dich (id) de hai giao dich sat nhau
    // khong lan du lieu cua nhau.
    // mo ta giao dich: {id[15:0], rw, use_reg, addr[6:0], reg[7:0], n_eff[8:0]}
    logic [41:0] desc_q [$];
    logic [23:0] host_q [$];      // {id, byte ghi host cung cap} theo xung wdata_taken
    logic [23:0] rd_q   [$];      // {id, rdata} tai moi xung rdata_valid
    logic [16:0] done_q [$];      // {id, ack_err} tai moi xung done
    logic [15:0] acc_id = 16'd0;  // id giao dich duoc nhan gan nhat
    logic [7:0]  wdata_prev = 8'h00;
    event        desc_e;

    always @(posedge clk) begin
        if (rst_n) begin
            if (wdata_taken) host_q.push_back({acc_id, wdata_prev});
            if (rdata_valid) rd_q.push_back({acc_id, rdata});
            if (done) begin
                done_q.push_back({acc_id, ack_err});
                n_done_total++;
            end
            if (start && !busy) begin                     // start duoc nhan (dac ta)
                acc_id = acc_id + 16'd1;
                desc_q.push_back({acc_id, rw, use_reg, slave_addr, reg_addr,
                                  (nbytes == 8'd0) ? 9'd1 : {1'b0, nbytes}});
                ->desc_e;
            end
        end
        wdata_prev <= wdata;
    end

    // Tien ich tren hang doi co gan id (which: 0 host, 1 rd, 2 done).
    // Icarus khong cho cat bit truc tiep tren phan tu hang doi -> chep ra bien tam.
    function automatic integer cnt_id(input logic [15:0] id, input integer which);
        integer i, c;
        logic [23:0] e;
        logic [16:0] f;
        c = 0;
        if (which == 0) begin
            for (i = 0; i < host_q.size(); i++) begin e = host_q[i]; if (e[23:8] == id) c++; end
        end else if (which == 1) begin
            for (i = 0; i < rd_q.size(); i++) begin e = rd_q[i]; if (e[23:8] == id) c++; end
        end else begin
            for (i = 0; i < done_q.size(); i++) begin f = done_q[i]; if (f[16:1] == id) c++; end
        end
        cnt_id = c;
    endfunction
    // phan tu thu k co id (which: 0 host, 1 rd); khong co -> 'x
    function automatic [7:0] get_id(input logic [15:0] id, input integer which, input integer k);
        integer i, c;
        logic [23:0] e;
        c = 0; get_id = 8'hxx;
        if (which == 0) begin
            for (i = 0; i < host_q.size(); i++) begin
                e = host_q[i];
                if (e[23:8] == id) begin if (c == k) get_id = e[7:0]; c++; end
            end
        end else begin
            for (i = 0; i < rd_q.size(); i++) begin
                e = rd_q[i];
                if (e[23:8] == id) begin if (c == k) get_id = e[7:0]; c++; end
            end
        end
    endfunction
    function automatic logic done_ack(input logic [15:0] id);
        integer i;
        logic [16:0] f;
        done_ack = 1'bx;
        for (i = 0; i < done_q.size(); i++) begin f = done_q[i]; if (f[16:1] == id) done_ack = f[0]; end
    endfunction
    task automatic purge_id(input logic [15:0] id);
        logic [23:0] e;
        logic [16:0] f;
        bit go;
        go = 1;
        while (go && host_q.size() > 0) begin e = host_q[0]; if (e[23:8] <= id) e = host_q.pop_front(); else go = 0; end
        go = 1;
        while (go && rd_q.size() > 0)   begin e = rd_q[0];   if (e[23:8] <= id) e = rd_q.pop_front();   else go = 0; end
        go = 1;
        while (go && done_q.size() > 0) begin f = done_q[0]; if (f[16:1] <= id) f = done_q.pop_front(); else go = 0; end
    endtask

    //==========================================================================
    // 2) Bo giai ma bus: SCL/SDA -> su kien
    //    ma su kien: [19:18] loai, BYTE: [8:1] gia tri, [0] bit thu 9;
    //                START/STOP: [3:0] = so canh len SCL ke tu byte truoc
    //==========================================================================
    integer    ev_q [$];
    event      ev_e;
    bit        in_frame = 0;
    integer    bitn = 0;
    logic [8:0] sh9 = 9'h0;

    always @(negedge sda) if (rst_n && scl === 1'b1) begin
        ev_q.push_back((EV_START << 18) | (in_frame ? bitn : 0));
        in_frame = 1; bitn = 0; sh9 = 0;
        ->ev_e;
    end
    always @(posedge sda) if (rst_n && scl === 1'b1 && in_frame) begin
        ev_q.push_back((EV_STOP << 18) | bitn);
        in_frame = 0; bitn = 0;
        ->ev_e;
    end
    always @(posedge scl) if (rst_n && in_frame) begin
        sh9  = {sh9[7:0], (sda === 1'b0) ? 1'b0 : 1'b1};
        bitn = bitn + 1;
        if (bitn == 9) begin
            ev_q.push_back((EV_BYTE << 18) | sh9);
            bitn = 0;
            ->ev_e;
        end
    end

    //==========================================================================
    // 3) Mo hinh chuan + so sanh
    //==========================================================================
    integer cur_ev;
    bit     active = 0;

    task automatic next_ev(output integer ev);
        while (ev_q.size() == 0) @(ev_e);
        ev = ev_q.pop_front();
    endtask

    function automatic string ev_str(input integer ev);
        case (ev >> 18)
            EV_START: ev_str = $sformatf("START(bit=%0d)", ev & 15);
            EV_STOP:  ev_str = $sformatf("STOP(bit=%0d)", ev & 15);
            EV_BYTE:  ev_str = $sformatf("BYTE %h/%s", ev[8:1], ev[0] ? "NACK" : "ACK");
            default:  ev_str = "?";
        endcase
    endfunction

    // master phai gui byte v; tra ve bit thu 9 (do slave lai: 0 ACK, 1 NACK)
    task automatic exp_master_byte(input [7:0] v, input string what, output bit slave_nack);
        next_ev(cur_ev);
        cmp((cur_ev >> 18) == EV_BYTE,
            $sformatf("%s: mong doi BYTE %h, thay %s", what, v, ev_str(cur_ev)));
        cmp(((cur_ev >> 1) & 8'hFF) == v,
            $sformatf("%s: byte tren bus %h, mo hinh %h", what, cur_ev[8:1], v));
        slave_nack = ((cur_ev >> 18) == EV_BYTE) ? cur_ev[0] : 1'b1;
    endtask

    // slave gui byte; master phai lai bit thu 9 = master_nack
    task automatic exp_slave_byte(input bit master_nack, input string what, output [7:0] v);
        next_ev(cur_ev);
        cmp((cur_ev >> 18) == EV_BYTE,
            $sformatf("%s: mong doi BYTE tu slave, thay %s", what, ev_str(cur_ev)));
        v = (cur_ev >> 1) & 8'hFF;
        cmp(cur_ev[0] == master_nack,
            $sformatf("%s: master lai %s, mo hinh %s", what,
                      cur_ev[0] ? "NACK" : "ACK", master_nack ? "NACK" : "ACK"));
    endtask

    task automatic exp_cond(input integer kind, input integer bits, input string what);
        next_ev(cur_ev);
        cmp((cur_ev >> 18) == kind && (cur_ev & 15) == bits,
            $sformatf("%s: mong doi %s, thay %s", what,
                      ev_str((kind << 18) | bits), ev_str(cur_ev)));
    endtask

    logic [41:0] d;
    logic [15:0] tid;
    bit          t_rw, t_ureg, nk;
    logic [6:0]  t_addr;
    logic [7:0]  t_reg, v;
    integer      t_n, k, sent, timeout, exp_taken, n_host, n_rd, junk;
    logic [7:0]  bus_rd [$];
    bit          exp_nack;

    initial forever begin
        while (desc_q.size() == 0) @(desc_e);
        begin : one_txn
            d = desc_q.pop_front();
            {tid, t_rw, t_ureg, t_addr, t_reg} = d[41:9];
            t_n = d[8:0];
            active = 1;
            // bus phai im lang giua hai giao dich
            if (ev_q.size() > 0 && (ev_q[0] >> 18) != EV_START)
                cmp(1'b0, $sformatf("co su kien bus ngoai giao dich: %s", ev_str(ev_q[0])));
            while (ev_q.size() > 0 && (ev_q[0] >> 18) != EV_START) junk = ev_q.pop_front();
            bus_rd.delete();
            exp_nack = 0; sent = 0; exp_taken = 0;
            if (VERBOSE) $display("[%0t] REF txn %0d rw=%b reg=%b addr=%h r=%h n=%0d", $time, tid, t_rw, t_ureg, t_addr, t_reg, t_n);

            exp_cond(EV_START, 0, "START");
            // byte dia chi: co thanh ghi -> luon W truoc
            exp_master_byte({t_addr, (t_ureg ? 1'b0 : t_rw)}, "byte dia chi", nk);
            if (nk) exp_nack = 1;
            if (!exp_nack && t_ureg) begin
                exp_master_byte(t_reg, "byte dia chi thanh ghi", nk);
                if (nk) exp_nack = 1;
                if (!exp_nack && t_rw) begin
                    exp_cond(EV_START, 1, "repeated START");
                    exp_master_byte({t_addr, 1'b1}, "byte dia chi doc sau Sr", nk);
                    if (nk) exp_nack = 1;
                end
            end
            if (!exp_nack) begin
                if (!t_rw) begin
                    for (k = 0; k < t_n && !exp_nack; k++) begin
                        cmp(cnt_id(tid, 0) > k,
                            $sformatf("byte ghi %0d da len bus nhung host chua cung cap (wdata_taken thieu)", k));
                        exp_master_byte(get_id(tid, 0, k), $sformatf("byte du lieu ghi %0d/%0d", k, t_n), nk);
                        sent++;
                        if (nk) exp_nack = 1;
                    end
                end else begin
                    for (k = 0; k < t_n; k++) begin
                        exp_slave_byte(k == t_n - 1, $sformatf("byte doc %0d/%0d", k, t_n), v);
                        bus_rd.push_back(v);
                    end
                end
            end
            exp_cond(EV_STOP, 1, exp_nack ? "STOP sau NACK" : "STOP");

            // ---- dau ra phia he thong ----
            timeout = 0;
            while (cnt_id(tid, 2) == 0 && timeout < DONE_TIMEOUT_CLK) begin @(posedge clk); timeout++; end
            @(posedge clk);
            cmp(cnt_id(tid, 2) == 1, $sformatf("so xung done cua giao dich = %0d, mong doi 1", cnt_id(tid, 2)));
            cmp(done_ack(tid) === exp_nack,
                $sformatf("ack_err tai done = %b, mo hinh %0d", done_ack(tid), exp_nack));
            // so xung wdata_taken: byte dau lay luc start, sau do IP lay truoc
            // 1 byte (buffer 1 byte) khi bat dau gui moi byte du lieu.
            n_host = cnt_id(tid, 0);
            if (!t_rw) begin
                exp_taken = (sent == 0) ? 1 : ((sent + 1 < t_n) ? sent + 1 : t_n);
                cmp(n_host == exp_taken,
                    $sformatf("so xung wdata_taken = %0d, mo hinh %0d (n=%0d, gui %0d byte)",
                              n_host, exp_taken, t_n, sent));
            end else
                cmp(n_host == 0, "giao dich doc nhung co xung wdata_taken");
            n_rd = cnt_id(tid, 1);
            cmp(n_rd == bus_rd.size(),
                $sformatf("so xung rdata_valid = %0d, so byte doc tren bus = %0d", n_rd, bus_rd.size()));
            for (k = 0; k < bus_rd.size() && k < n_rd; k++)
                cmp(get_id(tid, 1, k) === bus_rd[k],
                    $sformatf("rdata byte %0d = %h, byte tren bus = %h", k, get_id(tid, 1, k), bus_rd[k]));
            purge_id(tid);
            n_txn++;
            active = 0;
        end
    end

    // Reset: huy giao dich dang kiem, xoa hang doi
    always @(negedge rst_n) begin
        if (active) begin n_abort++; active = 0; end
        disable one_txn;
        desc_q.delete(); host_q.delete(); rd_q.delete(); done_q.delete(); ev_q.delete();
        acc_id = acc_id + 16'd1;   // xung con sot cua giao dich bi huy khong gan vao giao dich sau
        in_frame = 0; bitn = 0;
    end

    task report;
        integer w;
        // cho giao dich cuoi kiem xong (toi da 1000 chu ky clk)
        w = 0;
        while ((active || desc_q.size() > 0) && w < 1000) begin @(posedge clk); w++; end
        // so chu ky cho nay lam $finish cua TB muon hon w chu ky clk (review dung de doi chieu)
        $display("REF_MODEL_REPORT_WAIT clk=%0d", w);
        cmp(desc_q.size() == 0 && !active, "con giao dich chua kiem khi ket thuc");
        cmp(n_done_total == n_txn, $sformatf("so xung done %0d khac so giao dich %0d", n_done_total, n_txn));
        $display("REF_MODEL giao_dich=%0d huy_do_reset=%0d so_sanh=%0d sai=%0d", n_txn, n_abort, n_cmp, n_err);
        if (n_err == 0 && n_txn > 0) $display("REF_MODEL_PASSED");
        else                         $display("REF_MODEL_FAILED");
    endtask
endmodule
