//==============================================================================
// File      : tb_i2c_master.sv
// Mo ta     : Testbench tu kiem tra (self-checking) cho loi IP i2c_master
//   T17 matrix 34 cells; T18 register NACK; T19 repeated-START read-address NACK;
//   T20 finite pre-START hold; T21 last-write-byte NACK/recovery.
//   +SEED=<n>; +CORE_ONLY skips T17..T20 (T21 still runs).
//   +define+GLS: chay tren netlist cong (chi dung cong + day, khong doc tin hieu trong DUT).
//   Bus I2C co 5 slave:
//     - slave0: dia chi 0x50, 1 thanh ghi, khong stretching
//     - slave1: dia chi 0x3C, 1 thanh ghi, giu SCL 20us sau moi byte
//               (clock stretching), tra NACK o byte ghi thu 3
//     - eeprom: dia chi 0x54, mo phong EEPROM 24C02 (256 byte, con tro dia chi)
//   Cac test 1 byte:
//     T1 ghi 1 byte                 T5 clock stretching (slave1)
//     T2 doc lai byte vua ghi       T6 start khi dang busy bi bo qua
//     T3 ghi/doc 20 gia tri ngau nhien
//     T4 sai dia chi -> NACK        T7 reset giua giao dich
//   Cac test nhieu byte:
//     T8  ghi 8 byte vao thanh ghi 0x10 (use_reg = 1)
//     T9  doc 8 byte tu thanh ghi 0x10 (co repeated START)
//     T10 doc ngau nhien 1 byte (random read)
//     T11 doc tuan tu khong gui thanh ghi (use_reg = 0)
//     T12 slave tra NACK giua chung -> master dung, bao loi
//     T13 ghi/doc 16 byte voi thanh ghi va du lieu ngau nhien (5 lan)
//     T14 doc nhieu byte tu dia chi khong ton tai
//     T15 nbytes = 0 duoc hieu la 1 byte
//     T16 ghi/doc 255 byte, kiem du lieu va byte bao ve
//   Ngoai ra co bo giam sat (monitor) do thoi gian tren bus va so sanh voi
//   thong so Standard-mode trong chuan I2C (UM10204, bang 10).
//==============================================================================
`timescale 1ns/1ps
module tb_i2c_master;

    localparam SYS_CLK_HZ = 100_000_000;
    localparam I2C_HZ     = 100_000;
    localparam CLK_PERIOD = 10;            // 100 MHz

    // ---- tin hieu ket noi DUT ----
    logic       clk = 1'b0;
    logic       rst_n;
    logic       start;
    logic       rw;
    logic [6:0] slave_addr;
    logic       use_reg;
    logic [7:0] reg_addr;
    logic [7:0] nbytes;
    logic [7:0] wdata;
    wire        wdata_taken;
    wire  [7:0] rdata;
    wire        rdata_valid;
    wire        busy, done, ack_err;
    wire        scl_oe, sda_oe;

    // ---- bus I2C (open-drain + dien tro keo len) ----
    wire scl, sda;
    assign scl = scl_oe ? 1'b0 : 1'bz;
    assign sda = sda_oe ? 1'b0 : 1'bz;
    pullup (scl);
    pullup (sda);

    // Independent wire decoder; no DUT state/OE is used for M1 timing.
    i2c_bus_timing_monitor timing_mon(.rst_n(rst_n), .scl(scl), .sda(sda));

    // Mo hinh chuan + scoreboard (02_verif/tb/i2c_ref_model.sv): chi nhin cong
    // phia he thong va day SCL/SDA, doc lap voi cac check ben duoi.
    i2c_ref_model ref_model (
        .clk(clk), .rst_n(rst_n), .start(start), .rw(rw), .slave_addr(slave_addr),
        .use_reg(use_reg), .reg_addr(reg_addr), .nbytes(nbytes), .wdata(wdata),
        .wdata_taken(wdata_taken), .rdata(rdata), .rdata_valid(rdata_valid),
        .busy(busy), .done(done), .ack_err(ack_err), .scl(scl), .sda(sda));

    // Functional coverage (02_verif/tb/i2c_func_cov.sv), in ket qua o khoi final.
    // GLS (+define+GLS): netlist cong khong con ten thanh ghi ben trong -> bo qua.
`ifndef GLS
    i2c_func_cov #(.TAG("ip")) fcov (
        .clk(clk), .rst_n(rst_n), .start(start), .busy(busy), .rw(rw), .use_reg(use_reg),
        .nbytes(nbytes), .wdata(wdata), .wdata_taken(wdata_taken), .rdata(rdata),
        .rdata_valid(rdata_valid), .ack_err(ack_err), .state(dut.state), .stretch(dut.stretch),
        .rw_r(dut.rw_r), .reg_phase(dut.reg_phase), .byte_cnt(dut.byte_cnt));
`endif

    always #(CLK_PERIOD/2) clk = ~clk;

`ifndef GLS
    i2c_master #(
        .SYS_CLK_HZ (SYS_CLK_HZ),
        .I2C_HZ     (I2C_HZ)
    ) dut (
`else
    // netlist cong da tong hop voi dung gia tri mac dinh 100 MHz / 100 kHz
    i2c_master dut (
`endif
        .clk        (clk),
        .rst_n      (rst_n),
        .start      (start),
        .rw         (rw),
        .slave_addr (slave_addr),
        .use_reg    (use_reg),
        .reg_addr   (reg_addr),
        .nbytes     (nbytes),
        .wdata      (wdata),
        .wdata_taken(wdata_taken),
        .rdata      (rdata),
        .rdata_valid(rdata_valid),
        .busy       (busy),
        .done       (done),
        .ack_err    (ack_err),
        .scl_i      (scl),
        .scl_oe     (scl_oe),
        .sda_i      (sda),
        .sda_oe     (sda_oe)
    );

    i2c_slave_model #(.SLAVE_ADDR(7'h50), .INIT_DATA(8'h00), .STRETCH_NS(0))
        slave0 (.scl(scl), .sda(sda));

    i2c_slave_model #(.SLAVE_ADDR(7'h3C), .INIT_DATA(8'h77), .STRETCH_NS(20_000),
                      .NACK_ON_BYTE(3))
        slave1 (.scl(scl), .sda(sda));

    i2c_slave_model #(.SLAVE_ADDR(7'h54), .MODE(1))
        eeprom (.scl(scl), .sda(sda));

    //--------------------------------------------------------------------------
    // Dem loi
    //--------------------------------------------------------------------------
    integer err_cnt  = 0;
    integer test_cnt = 0;
    integer n_trans  = 0;          // so giao dich da phat ra
    integer n_sr     = 0;          // so lan repeated START mong doi
    integer test_id  = 0;          // nhan ca test cho phep kiem tren bus

    task automatic check(input logic cond, input string msg);
        test_cnt++;
        if (cond !== 1'b1) begin
            err_cnt++;
            $display("[%0t ns] ERROR: %s", $time, msg);
        end
    endtask

    //--------------------------------------------------------------------------
    // Cac task giao dich muc cao
    //--------------------------------------------------------------------------
    // Bo dem du lieu: wbuf = du lieu can ghi, rbuf = du lieu doc ve
    logic [7:0] wbuf [0:255];
    logic [7:0] rbuf [0:255];
    integer     n_taken = 0;       // so lan IP lay wdata
    integer     n_valid = 0;       // so byte IP doc ve
    logic       ack_err_at_done;   // ack_err chup dung luc done (dung cho T21)

    //--------------------------------------------------------------------------
    // Phan bo sung cho T17-T20 (ma tran do dai/mau du lieu, NACK, SCL bi giu)
    // Dat SAU khai bao wbuf/rbuf/n_taken/n_valid: SystemVerilog bat buoc khai
    // bao truoc khi dung (Icarus 13 tro len bao loi neu dao thu tu).
    //--------------------------------------------------------------------------
    integer seed = 1;              // hat giong ngau nhien (+SEED=...)
    integer seed_state, seed_discard;
    integer matrix_cells = 0;      // so o ma tran T17 da chay
    reg     ext_hold_scl = 0;      // 1: thiet bi ngoai giu SCL thap (T20)
    assign scl = ext_hold_scl ? 1'b0 : 1'bz;

    // Slave 0x55 NACK byte dia chi thanh ghi; slave 0x56 NACK ADDR+R sau Sr
    i2c_slave_model #(.SLAVE_ADDR(7'h55), .MODE(1), .NACK_ON_BYTE(1))   reject_reg   (.scl(scl), .sda(sda));
    i2c_slave_model #(.SLAVE_ADDR(7'h56), .MODE(1), .NACK_READ_ADDR(1)) reject_raddr (.scl(scl), .sda(sda));

    // Mot o ma tran: ghi len byte theo mau pat, doc lai va so sanh.
    //   regmode = 1: EEPROM 0x54, co dia chi thanh ghi (bat dau 0xF8, kiem tra quay vong 0xFF -> 0x00)
    //   regmode = 0: slave 0x50 mot thanh ghi (doc lai luon ra byte ghi cuoi)
    task matrix_cell(input integer len, input integer pat, input bit regmode);
        integer   actual;
        reg [7:0] base, expected;
        logic     err;             // giu ca X/Z cua ack_err qua task giao dich
        begin
            actual = (len == 0) ? 1 : len;
            base   = 8'hF8;
            for (integer j = 0; j < actual; j++) begin
                case (pat)
                    0:       wbuf[j] = 8'h00;
                    1:       wbuf[j] = 8'hFF;
                    2:       wbuf[j] = 8'h55;
                    3:       wbuf[j] = 8'hAA;
                    default: wbuf[j] = j[7:0] ^ 8'h3C;
                endcase
            end

            i2c_xfer(regmode ? 7'h54 : 7'h50, 0, regmode, base, len[7:0], err);
            check(err === 0 && n_taken == actual, "matrix write acknowledged and exact host byte count");
            if (regmode)
                for (integer j = 0; j < actual; j++)
                    check(eeprom.eeprom[(base + j) % 256] === wbuf[j],
                          "matrix memory content including address wrap");

            i2c_xfer(regmode ? 7'h54 : 7'h50, 1, regmode, base, len[7:0], err);
            check(err === 0 && n_valid == actual, "matrix read acknowledged and exact host byte count");
            for (integer j = 0; j < actual; j++) begin
                expected = regmode ? wbuf[j] : wbuf[actual - 1];
                check(rbuf[j] === expected,
                      $sformatf("matrix data len=%0d pat=%0d regmode=%b byte=%0d", len, pat, regmode, j));
            end

            matrix_cells++;
            $display("MATRIX_CELL len=%0d pat=%0d regmode=%b bytes=%0d", len, pat, regmode, actual);
        end
    endtask

    // Khi IP lay 1 byte -> dua byte ke tiep; khi IP doc xong 1 byte -> cat vao rbuf
    always @(posedge clk) begin
        if (wdata_taken) begin
            n_taken <= n_taken + 1;
            wdata   <= wbuf[(n_taken + 1) % 256];
        end
        if (rdata_valid) begin
            rbuf[n_valid % 256] <= rdata;
            n_valid <= n_valid + 1;
        end
    end

    // Giao dich tong quat: rd = 1 doc / 0 ghi, ureg = 1 co gui dia chi thanh ghi
    task automatic i2c_xfer(input [6:0] addr, input bit rd, input bit ureg,
                            input [7:0] radr, input [7:0] n, output logic nack);
        integer rd_before, rd_after;
        logic last_master_ack;
        @(posedge clk);
        while (busy) @(posedge clk);
        // Slave dem byte va lay mau ACK/NACK truc tiep tu SCL/SDA.
        case (addr)
            7'h50: rd_before = slave0.rd_cnt;
            7'h3C: rd_before = slave1.rd_cnt;
            7'h54: rd_before = eeprom.rd_cnt;
            default: rd_before = 0;
        endcase
        n_taken    <= 0;
        n_valid    <= 0;
        wdata      <= wbuf[0];
        start      <= 1'b1;
        rw         <= rd;
        slave_addr <= addr;
        use_reg    <= ureg;
        reg_addr   <= radr;
        nbytes     <= n;
        @(posedge clk);
        start      <= 1'b0;
        do @(posedge clk); while (!done);
        ack_err_at_done = ack_err;
        @(posedge clk);
        nack = ack_err;
        n_trans++;
        if (ureg && rd) n_sr++;
        if (rd && !nack && (addr == 7'h50 || addr == 7'h3C || addr == 7'h54)) begin
            case (addr)
                7'h50: begin rd_after = slave0.rd_cnt; last_master_ack = slave0.master_ack; end
                7'h3C: begin rd_after = slave1.rd_cnt; last_master_ack = slave1.master_ack; end
                7'h54: begin rd_after = eeprom.rd_cnt; last_master_ack = eeprom.master_ack; end
            endcase
            check(rd_after - rd_before == ((n == 0) ? 1 : n),
                  $sformatf("T%0d: slave %h gui %0d byte tren bus, mong doi %0d",
                            test_id, addr, rd_after - rd_before, (n == 0) ? 1 : n));
            check(last_master_ack === 1'b1,
                  $sformatf("T%0d: master phai NACK byte cuoi (slave %h, master_ack=%b)",
                            test_id, addr, last_master_ack));
            $display("    T%0d bus read: slave=%h bytes=%0d expected=%0d final_master_nack=%b",
                     test_id, addr, rd_after - rd_before, (n == 0) ? 1 : n, last_master_ack);
        end
    endtask

    // Ghi / doc 1 byte, khong co thanh ghi
    task automatic i2c_write(input [6:0] addr, input [7:0] data, output logic nack);
        wbuf[0] = data;
        i2c_xfer(addr, 1'b0, 1'b0, 8'h00, 8'd1, nack);
    endtask

    task automatic i2c_read(input [6:0] addr, output [7:0] data, output logic nack);
        i2c_xfer(addr, 1'b1, 1'b0, 8'h00, 8'd1, nack);
        data = rdata;
    endtask

    //--------------------------------------------------------------------------
    // Monitor bus: dem START/STOP va do thoi gian
    //--------------------------------------------------------------------------
    integer start_seen = 0, stop_seen = 0;
    realtime t_scl_rise = 0, t_scl_fall = 0, t_stop = -1.0e9, t_start = 0;
    realtime t_low_min = 1.0e9, t_high_min = 1.0e9;
    realtime t_hd_sta_min = 1.0e9, t_su_sto_min = 1.0e9, t_buf_min = 1.0e9;
    bit      after_start = 0;
    bit      mon_en      = 0;      // chi giam sat sau khi het reset lan dau
                                   // (tranh dem nham luc t=0 khi tin hieu x -> 1)
    initial begin
        @(posedge rst_n);
        mon_en = 1;
    end

    integer  sr_seen      = 0;     // so repeated START
    realtime t_su_sta_min = 1.0e9;
    bit      bus_busy     = 0;     // 1: dang giua START ... STOP

    always @(negedge rst_n) bus_busy = 0;

    always @(negedge sda) if (mon_en && scl === 1'b1) begin   // START
        start_seen++;
        if (bus_busy) begin                                    // repeated START
            sr_seen++;
            if ($realtime - t_scl_rise < t_su_sta_min) t_su_sta_min = $realtime - t_scl_rise;
        end else if ($realtime - t_stop < t_buf_min)
            t_buf_min = $realtime - t_stop;
        t_start     = $realtime;
        after_start = 1;
        bus_busy    = 1;
    end

    always @(posedge sda) if (mon_en && scl === 1'b1) begin   // STOP
        stop_seen++;
        bus_busy = 0;
        if ($realtime - t_scl_rise < t_su_sto_min) t_su_sto_min = $realtime - t_scl_rise;
        t_stop = $realtime;
    end

    integer scl_rise_cnt = 0;      // dem so xung SCL tren bus

    always @(posedge scl) begin
        scl_rise_cnt++;
        // chi tinh muc thap trong luc dang giao dich (khong tinh luc bus ranh)
        // bo qua khi dang reset (reset lam SCL len som, khong phai loi timing)
        if (rst_n && !after_start && (t_scl_fall > t_stop) && ($realtime - t_scl_fall < t_low_min))
            t_low_min = $realtime - t_scl_fall;
        t_scl_rise = $realtime;
    end

    always @(negedge scl) begin
        if (after_start) begin                             // canh xuong dau tien sau START
            if ($realtime - t_start < t_hd_sta_min) t_hd_sta_min = $realtime - t_start;
            after_start = 0;
        end else if (rst_n && ($realtime - t_scl_rise < t_high_min))
            t_high_min = $realtime - t_scl_rise;
        t_scl_fall = $realtime;
    end

    //--------------------------------------------------------------------------
    // Chuong trinh test chinh
    //--------------------------------------------------------------------------
    logic [7:0] rd;
    logic       nack;
    logic [7:0] val;
    realtime    t0, t_normal, t_stretch;

    // File VCD: mac dinh ghi o thu muc dang chay; doi bang +VCD=<duong_dan>
    // (run_sim.bat va verify_x016.py truyen +VCD=sim_out/tb_i2c_master.vcd)
    string vcd_file;
    initial begin
        if (!$value$plusargs("VCD=%s", vcd_file)) vcd_file = "tb_i2c_master.vcd";
        $dumpfile(vcd_file);
        // chi dump cac tin hieu can xem (khong dump clk de file VCD nho)
        $dumpvars(0, scl, sda, start, rw, slave_addr, use_reg, reg_addr, nbytes);
        $dumpvars(0, wdata, wdata_taken, rdata, rdata_valid, busy, done, ack_err);
`ifndef GLS
        $dumpvars(0, dut.state, dut.bit_cnt, dut.byte_cnt, dut.phase, dut.shreg, dut.stretch);
`endif
        $dumpvars(0, slave0.state, slave0.mem, slave1.state, slave1.mem, slave1.scl_oe);
        $dumpvars(0, eeprom.state, eeprom.ptr, eeprom.rd_cnt, eeprom.master_ack);
    end

    integer     wr_before;
    logic [7:0] radr;
    logic [7:0] guard_ff;
    integer     n;

    initial begin
        // +SEED=n chon hat giong ngau nhien; +CORE_ONLY bo qua T17-T20
        if (!$value$plusargs("SEED=%d", seed)) seed = 1;
        seed_state   = seed;
        seed_discard = $urandom(seed_state);
        $display("SEED %0d CORE_ONLY=%0d", seed, $test$plusargs("CORE_ONLY"));
        rst_n = 1'b0; start = 1'b0; rw = 1'b0; slave_addr = '0; wdata = '0;
        use_reg = 1'b0; reg_addr = '0; nbytes = 8'd1;
        repeat (10) @(posedge clk);
        rst_n = 1'b1;
        repeat (10) @(posedge clk);

        check(scl === 1'b1 && sda === 1'b1, "bus khong o trang thai ranh sau reset");

        // ---------------- T1: ghi 1 byte ----------------
        test_id = 1;
        $display("T1: ghi 0xA5 vao slave 0x50");
        t0 = $realtime;
        i2c_write(7'h50, 8'hA5, nack);
        t_normal = $realtime - t0;
        check(nack == 1'b0,          "T1: slave 0x50 khong ACK");
        check(slave0.mem == 8'hA5,   $sformatf("T1: slave0.mem = %h, mong doi A5", slave0.mem));
        check(slave1.mem == 8'h77,   "T1: slave1 bi ghi nham");

        // ---------------- T2: doc lai ----------------
        test_id = 2;
        $display("T2: doc lai tu slave 0x50");
        i2c_read(7'h50, rd, nack);
        check(nack == 1'b0,  "T2: slave 0x50 khong ACK");
        check(rd == 8'hA5,   $sformatf("T2: doc duoc %h, mong doi A5", rd));

        // ---------------- T3: ngau nhien ----------------
        test_id = 3;
        $display("T3: ghi/doc 20 gia tri ngau nhien");
        for (int i = 0; i < 20; i++) begin
            val = $urandom_range(0, 255);
            i2c_write(7'h50, val, nack);
            check(nack == 1'b0, $sformatf("T3[%0d]: ghi bi NACK", i));
            i2c_read(7'h50, rd, nack);
            check(nack == 1'b0 && rd == val,
                  $sformatf("T3[%0d]: ghi %h nhung doc %h", i, val, rd));
        end
        // gia tri bien: 0x00 va 0xFF
        i2c_write(7'h50, 8'h00, nack); i2c_read(7'h50, rd, nack);
        check(rd == 8'h00, "T3: loi voi gia tri 0x00");
        i2c_write(7'h50, 8'hFF, nack); i2c_read(7'h50, rd, nack);
        check(rd == 8'hFF, "T3: loi voi gia tri 0xFF");

        // ---------------- T4: sai dia chi ----------------
        test_id = 4;
        $display("T4: dia chi 0x23 khong ton tai -> phai NACK");
        i2c_write(7'h23, 8'h5A, nack);
        check(nack == 1'b1,         "T4: ghi sai dia chi nhung khong bao NACK");
        check(slave0.mem == 8'hFF,  "T4: slave0 bi ghi nham");
        i2c_read(7'h23, rd, nack);
        check(nack == 1'b1,         "T4: doc sai dia chi nhung khong bao NACK");
        i2c_write(7'h50, 8'h3C, nack);       // giao dich tiep theo phai binh thuong
        check(nack == 1'b0 && slave0.mem == 8'h3C, "T4: khong phuc hoi sau NACK");

        // ---------------- T5: clock stretching ----------------
        test_id = 5;
        $display("T5: slave 0x3C co clock stretching 20us");
        i2c_read(7'h3C, rd, nack);
        check(nack == 1'b0 && rd == 8'h77, $sformatf("T5: doc slave1 duoc %h, mong doi 77", rd));
        t0 = $realtime;
        i2c_write(7'h3C, 8'hC3, nack);
        t_stretch = $realtime - t0;
        check(nack == 1'b0 && slave1.mem == 8'hC3, "T5: ghi slave1 that bai");
        i2c_read(7'h3C, rd, nack);
        check(rd == 8'hC3, $sformatf("T5: doc lai slave1 duoc %h", rd));
        // moi lan slave giu SCL 20us thay vi muc thap binh thuong 5us -> dai them
        // 15us; giao dich ghi co 2 lan ACK -> dai them khoang 30us
        check(t_stretch > t_normal + 25_000,
              "T5: thoi gian giao dich khong tang -> master khong cho slave");
        $display("    thoi gian ghi: binh thuong %0.1f us, co stretching %0.1f us",
                 t_normal/1000.0, t_stretch/1000.0);

        // ---------------- T6: start khi dang busy ----------------
        test_id = 6;
        $display("T6: phat start khi dang busy -> phai bi bo qua");
        fork
            i2c_write(7'h50, 8'h11, nack);
            begin
                repeat (2000) @(posedge clk);       // dang giua giao dich
                start <= 1'b1; rw <= 1'b0; slave_addr <= 7'h50; wdata <= 8'h99;
                @(posedge clk);
                start <= 1'b0;
            end
        join
        check(slave0.mem == 8'h11, $sformatf("T6: slave0.mem = %h, mong doi 11", slave0.mem));
        repeat (1000) @(posedge clk);
        check(busy == 1'b0, "T6: master tu chay giao dich thu 2");

        // ---------------- T7: reset giua giao dich ----------------
        test_id = 7;
        $display("T7: reset giua giao dich");
        start <= 1'b1; rw <= 1'b0; slave_addr <= 7'h50; wdata <= 8'hEE;
        @(posedge clk); start <= 1'b0;
        // reset khi dang gui bit dia chi thu 3 (bit = 1, SCL dang thap)
        // -> SDA dang o muc 1 nen khi tha bus se khong tao ra STOP gia
`ifndef GLS
        wait (dut.state == 4'd2 && dut.bit_cnt == 3'd5 && dut.phase == 2'd3);
`else
        // GLS: chi nhin day. Sau START, canh xuong SCL thu 4 = bat dau Q3 cua bit
        // dia chi thu 3 (bit5) - cung thoi diem voi dieu kien RTL o tren.
        repeat (4) @(negedge scl);
`endif
        repeat (50) @(posedge clk);
        rst_n = 1'b0;
        repeat (5) @(posedge clk);
        check(scl === 1'b1 && sda === 1'b1 && busy == 1'b0, "T7: bus khong duoc tha sau reset");
        rst_n = 1'b1;
        n_trans++;                               // giao dich bi huy van co START
        repeat (1000) @(posedge clk);
        i2c_write(7'h50, 8'h42, nack);
        i2c_read (7'h50, rd, nack);
        check(nack == 1'b0 && rd == 8'h42, $sformatf("T7: sau reset doc duoc %h, mong doi 42", rd));

        // ================= CAC TEST NHIEU BYTE (EEPROM 0x54) =================

        // ---------------- T8: ghi 8 byte vao thanh ghi 0x10 ----------------
        test_id = 8;
        $display("T8: ghi 8 byte vao EEPROM 0x54, thanh ghi 0x10");
        for (int i = 0; i < 8; i++) wbuf[i] = $urandom_range(0, 255);
        i2c_xfer(7'h54, 1'b0, 1'b1, 8'h10, 8'd8, nack);
        check(nack == 1'b0, "T8: bi NACK");
        check(n_taken == 8, $sformatf("T8: IP lay %0d byte, mong doi 8", n_taken));
        for (int i = 0; i < 8; i++)
            check(eeprom.eeprom[8'h10 + i] == wbuf[i],
                  $sformatf("T8: eeprom[%h] = %h, mong doi %h", 8'h10 + i, eeprom.eeprom[8'h10 + i], wbuf[i]));
        check(eeprom.eeprom[8'h0F] == 8'hF0 && eeprom.eeprom[8'h18] == 8'hE7,
              "T8: ghi tran ra ngoai vung 0x10..0x17");

        // ---------------- T9: doc 8 byte co repeated START ----------------
        test_id = 9;
        $display("T9: doc 8 byte tu thanh ghi 0x10 (repeated START)");
        n = sr_seen;
        i2c_xfer(7'h54, 1'b1, 1'b1, 8'h10, 8'd8, nack);
        check(nack == 1'b0, "T9: bi NACK");
        check(n_valid == 8, $sformatf("T9: nhan %0d byte, mong doi 8", n_valid));
        check(sr_seen == n + 1, "T9: khong thay repeated START tren bus");
        for (int i = 0; i < 8; i++)
            check(rbuf[i] == wbuf[i], $sformatf("T9: byte %0d doc %h, mong doi %h", i, rbuf[i], wbuf[i]));
        check(rdata == wbuf[7], "T9: rdata khong giu byte cuoi");

        // ---------------- T10: doc ngau nhien 1 byte ----------------
        test_id = 10;
        $display("T10: doc 1 byte tai thanh ghi 0x13");
        i2c_xfer(7'h54, 1'b1, 1'b1, 8'h13, 8'd1, nack);
        check(nack == 1'b0 && n_valid == 1 && rbuf[0] == wbuf[3],
              $sformatf("T10: doc %h, mong doi %h", rbuf[0], wbuf[3]));

        // ---------------- T11: doc tuan tu (khong gui thanh ghi) ----------------
        test_id = 11;
        $display("T11: doc tuan tu 4 byte tu vi tri con tro hien tai (0x14)");
        i2c_xfer(7'h54, 1'b1, 1'b0, 8'h00, 8'd4, nack);
        check(nack == 1'b0 && n_valid == 4, "T11: so byte doc sai");
        for (int i = 0; i < 4; i++)
            check(rbuf[i] == wbuf[4 + i], $sformatf("T11: byte %0d doc %h, mong doi %h", i, rbuf[i], wbuf[4 + i]));

        // ---------------- T12: slave NACK giua chung ----------------
        test_id = 12;
        $display("T12: ghi 5 byte vao slave 0x3C, slave NACK o byte thu 3");
        for (int i = 0; i < 5; i++) wbuf[i] = 8'hA1 + i;
        wr_before = slave1.wr_cnt;
        n         = scl_rise_cnt;
        i2c_xfer(7'h3C, 1'b0, 1'b0, 8'h00, 8'd5, nack);
        check(nack == 1'b1, "T12: khong bao loi khi slave NACK");
        // dia chi 9 xung + 3 byte x 9 xung + 1 xung cua STOP = 37
        check(scl_rise_cnt - n == 37,
              $sformatf("T12: co %0d xung SCL, mong doi 37 (master phai dung sau NACK)", scl_rise_cnt - n));
        check(slave1.wr_cnt - wr_before == 3,
              $sformatf("T12: master gui %0d byte, mong doi dung lai sau byte 3", slave1.wr_cnt - wr_before));
        check(slave1.mem == 8'hA2, $sformatf("T12: slave1.mem = %h, mong doi A2", slave1.mem));
        check(scl === 1'b1 && sda === 1'b1, "T12: bus khong ve trang thai ranh");

        // ---------------- T13: ngau nhien ----------------
        test_id = 13;
        $display("T13: 5 lan ghi/doc tu 1..16 byte, thanh ghi ngau nhien");
        for (int k = 0; k < 5; k++) begin
            radr = $urandom_range(0, 255);
            n    = $urandom_range(1, 16);
            for (int i = 0; i < n; i++) wbuf[i] = $urandom_range(0, 255);
            i2c_xfer(7'h54, 1'b0, 1'b1, radr, n[7:0], nack);
            check(nack == 1'b0 && n_taken == n, $sformatf("T13[%0d]: ghi loi", k));
            i2c_xfer(7'h54, 1'b1, 1'b1, radr, n[7:0], nack);
            check(nack == 1'b0 && n_valid == n, $sformatf("T13[%0d]: doc loi", k));
            for (int i = 0; i < n; i++)
                check(rbuf[i] == wbuf[i],
                      $sformatf("T13[%0d]: reg %h + %0d: doc %h, mong doi %h", k, radr, i, rbuf[i], wbuf[i]));
        end

        // ---------------- T14: doc nhieu byte tu dia chi khong ton tai ----------------
        test_id = 14;
        $display("T14: doc 4 byte tu dia chi 0x23 (khong ton tai)");
        i2c_xfer(7'h23, 1'b1, 1'b1, 8'h00, 8'd4, nack);
        n_sr--;                                  // NACK o byte dia chi -> khong co Sr
        check(nack == 1'b1 && n_valid == 0, "T14: phai NACK va khong co byte nao");

        // ---------------- T15: nbytes = 0 duoc hieu la 1 ----------------
        test_id = 15;
        $display("T15: nbytes = 0 -> ghi 1 byte");
        wbuf[0] = 8'h5C;
        i2c_xfer(7'h50, 1'b0, 1'b0, 8'h00, 8'd0, nack);
        check(nack == 1'b0 && slave0.mem == 8'h5C && n_taken == 1, "T15: nbytes = 0 xu ly sai");

        // ---------------- T16: gioi han 255 byte ----------------
        test_id = 16;
        $display("T16: ghi/doc 255 byte EEPROM tu 0x00, mau i ^ 0x5A");
        guard_ff = eeprom.eeprom[8'hFF];
        // T13 co dia chi ngau nhien: so sanh voi gia tri truoc T16, khong gia dinh 0xFF chua tung bi ghi.
        for (int i = 0; i < 255; i++) wbuf[i] = i[7:0] ^ 8'h5A;
        wr_before = eeprom.wr_cnt;
        i2c_xfer(7'h54, 1'b0, 1'b1, 8'h00, 8'd255, nack);
        check(nack == 1'b0, "T16: ghi 255 byte bi NACK");
        check(n_taken == 255, $sformatf("T16: IP lay %0d byte, mong doi 255", n_taken));
        check(eeprom.wr_cnt - wr_before == 256,
              "T16: bus phai co 1 byte con tro va 255 byte du lieu ghi");
        for (int i = 0; i < 255; i++)
            check(eeprom.eeprom[i] === wbuf[i],
                  $sformatf("T16: ghi eeprom[%0d] = %h, mong doi %h", i, eeprom.eeprom[i], wbuf[i]));
        check(eeprom.eeprom[8'hFF] === guard_ff, "T16: ghi tran vao byte bao ve 0xFF");
        $display("    T16 write: taken=%0d bus_bytes=%0d first=%h last=%h guard_ff=%h",
                 n_taken, eeprom.wr_cnt - wr_before, eeprom.eeprom[0],
                 eeprom.eeprom[254], eeprom.eeprom[255]);
        i2c_xfer(7'h54, 1'b1, 1'b1, 8'h00, 8'd255, nack);
        check(nack == 1'b0, "T16: doc 255 byte bi NACK");
        check(n_valid == 255, $sformatf("T16: nhan %0d byte, mong doi 255", n_valid));
        for (int i = 0; i < 255; i++)
            check(rbuf[i] === wbuf[i],
                  $sformatf("T16: byte %0d doc %h, mong doi %h", i, rbuf[i], wbuf[i]));
        check(eeprom.eeprom[8'hFF] === guard_ff, "T16: byte bao ve 0xFF bi thay doi sau doc");
        $display("    T16 read: valid=%0d first=%h last=%h", n_valid, rbuf[0], rbuf[254]);

        if (!$test$plusargs("CORE_ONLY")) begin
            // ---- T17: ma tran do dai 0/1/2/8 byte x 4 mau x 2 che do, them 254/255 byte ----
            test_id = 17;
            $display("T17: ma tran mau du lieu va bien so byte");
            for (integer mode = 0; mode < 2; mode++)
                for (integer pat = 0; pat < 4; pat++) begin
                    matrix_cell(0, pat, mode[0]);
                    matrix_cell(1, pat, mode[0]);
                    matrix_cell(2, pat, mode[0]);
                    matrix_cell(8, pat, mode[0]);
                end
            matrix_cell(254, 4, 1);
            matrix_cell(255, 4, 1);

            // ---- T18: slave NACK byte dia chi thanh ghi -> dung truoc khi gui du lieu ----
            test_id = 18;
            $display("T18: slave NACK byte dia chi thanh ghi");
            wbuf[0] = 8'h5A;
            i2c_xfer(7'h55, 0, 1, 8'h12, 8'd2, nack);
            check(nack === 1 && reject_reg.wr_cnt == 1, "register-byte NACK stops before any data");
            check(scl === 1 && sda === 1, "bus idle after register-byte NACK");

            // ---- T19: slave NACK ADDR+R sau repeated START -> khong tra du lieu ----
            test_id = 19;
            $display("T19: slave NACK dia chi doc sau repeated START");
            i2c_xfer(7'h56, 1, 1, 8'h12, 8'd2, nack);
            check(nack === 1 && n_valid == 0 && reject_raddr.wr_cnt == 1, "read-address NACK returns no payload");
            repeat (1000) @(posedge clk);
            check(ack_err === 1, "ack_err remains set while idle after NACK");

            // ---- T20: thiet bi ngoai giu SCL thap truoc START trong 2000 chu ky ----
            test_id = 20;
            $display("T20: SCL bi giu thap mot luc truoc START");
            ext_hold_scl = 1;
            wbuf[0] = 8'h69;
            fork
                begin
                    i2c_xfer(7'h50, 0, 0, 0, 1, nack);
                    check(nack === 0 && slave0.mem === 8'h69, "transaction recovers after finite external stall");
                end
                begin
                    repeat (2000) @(posedge clk);
                    check(busy === 1 && done === 0, "held SCL prevents early completion");
                    ext_hold_scl = 0;
                end
            join
            check(ack_err === 0, "next accepted transaction clears ack_err");
        end
        $display("MATRIX_CELLS %0d", matrix_cells);

        // ---------------- Kiem tra giao thuc tren bus ----------------
        repeat (1000) @(posedge clk);
        // T21: existing slave1 rejects payload byte 3. Request exactly 3,
        // unlike T12 (3/5), and observe the transaction result at done.
        test_id=21;
        $display("T21: slave NACK byte ghi cuoi (3/3), STOP and recovery");
        wbuf[0]=8'h61; wbuf[1]=8'h62; wbuf[2]=8'h63;
        wr_before=slave1.wr_cnt; n=stop_seen;
        i2c_xfer(7'h3C,0,0,0,3,nack);
        check(ack_err_at_done===1'b1,"T21: ack_err must be 1 at done for final-byte NACK");
        check(nack===1'b1,"T21: final-byte NACK result must remain set");
        check(slave1.wr_cnt-wr_before==3,"T21: exactly 3 payload bytes on wire");
        check(stop_seen==n+1,"T21: one STOP after final-byte NACK");
        check(scl===1'b1 && sda===1'b1 && busy===1'b0,"T21: bus and master idle");
        check(slave1.mem===8'h62,"T21: NACKed last byte not stored by slave");
        fork
            begin i2c_write(7'h50,8'h6B,nack); end
            begin
                wait(start===1'b1); @(posedge clk); #1;
                check(ack_err===1'b0,"T21: accepted next start clears ack_err");
            end
        join
        check(nack===1'b0 && ack_err_at_done===1'b0 && slave0.mem===8'h6B,
              "T21: next transaction completes normally");
        $display("T21_RESULT checks=8 final_nack=1 recovery_byte=%h",slave0.mem);

        $display("Kiem tra giao thuc:");
        $display("    so giao dich = %0d, START = %0d (repeated START = %0d), STOP = %0d",
                 n_trans, start_seen, sr_seen, stop_seen);
        check(sr_seen    == n_sr,           "so repeated START sai");
        check(start_seen == n_trans + n_sr, "so START khac so giao dich");
        check(stop_seen  == n_trans - 1,    "so STOP sai (giao dich bi reset khong co STOP)");
        check(slave0.start_cnt == start_seen, "slave0 dem START khac monitor");

        $display("Thoi gian tren bus (Standard-mode, UM10204):");
        $display("    tLOW    min = %6.2f us  (yeu cau >= 4.70)", t_low_min/1000.0);
        $display("    tHIGH   min = %6.2f us  (yeu cau >= 4.00)", t_high_min/1000.0);
        $display("    tHD;STA min = %6.2f us  (yeu cau >= 4.00)", t_hd_sta_min/1000.0);
        $display("    tSU;STO min = %6.2f us  (yeu cau >= 4.00)", t_su_sto_min/1000.0);
        $display("    tBUF    min = %6.2f us  (yeu cau >= 4.70)", t_buf_min/1000.0);
        $display("    tSU;STA min = %6.2f us  (yeu cau >= 4.70, repeated START)", t_su_sta_min/1000.0);
        $display("    f_SCL ~ %0.1f kHz", 1.0e6 / (t_low_min + t_high_min));
        check(t_su_sta_min >= 4700, "vi pham tSU;STA");
        check(t_low_min    >= 4700, "vi pham tLOW");
        check(t_high_min   >= 4000, "vi pham tHIGH");
        check(t_hd_sta_min >= 4000, "vi pham tHD;STA");
        check(t_su_sto_min >= 4000, "vi pham tSU;STO");
        check(t_buf_min    >= 4700, "vi pham tBUF");

        timing_mon.report();
        check(timing_mon.period_n>0 && timing_mon.period_errors==0,"M1: SCL period >= 10000 ns within a byte");
        check(timing_mon.setup_n>0 && timing_mon.setup_errors==0,"M1: tSU;DAT >= 250 ns on bus");
        check(timing_mon.hold_n>0 && timing_mon.hold_errors==0,"M1: tHD;DAT >= 0, SDA stable high except valid START/STOP");
        check(timing_mon.vd_dat_n>0 && timing_mon.vd_dat_errors==0,"M1: master tVD;DAT <= 3450 ns");
        check(timing_mon.vd_ack_n>0 && timing_mon.vd_ack_errors==0,"M1: master tVD;ACK <= 3450 ns");

`ifdef I2C_ASSERT
        // Ket qua cua bo kiem tra SVA gan trong IP (rtl/i2c_master_sva.sv)
        $display("SVA: %0d lan vi pham assertion (15 assertion A1..A15)", dut.u_sva.err_cnt);
        check(dut.u_sva.err_cnt == 0, "co assertion SVA bi vi pham");
`else
        $display("SVA: khong bat (bien dich them -DI2C_ASSERT de bat)");
`endif

        // Ket qua mo hinh chuan: in rieng, khong cong vao test_cnt de so phep
        // kiem van so sanh duoc voi ban nop; sai khac -> ca TB that bai.
        ref_model.report();
        if (ref_model.n_err != 0) err_cnt++;

        $display("--------------------------------------------------");
        if (err_cnt == 0)
            $display("ALL TESTS PASSED (%0d kiem tra)", test_cnt);
        else
            $display("FAILED: %0d / %0d kiem tra bi loi", err_cnt, test_cnt);
        $display("--------------------------------------------------");
        if (err_cnt != 0) $fatal(1, "IP TEST FAILED: %0d kiem tra bi loi", err_cnt);
        $finish;
    end

    // Chong treo mo phong
    initial begin
        #1_500_000_000;
        $fatal(1, "ERROR: TIMEOUT - mo phong bi treo");
    end

endmodule

// Wire-only Standard-mode timing monitor (1 ns units / 1 ps precision).
// A bit is committed at the following falling edge, so the clock raised for
// STOP/repeated START is not incorrectly counted as another data bit. Address
// and R/W are decoded from SDA; tVD is measured only for controller-owned
// address/write bits and controller ACK/NACK after target read data.
// Unchanged SDA is already valid at the falling edge (tVD=0). For transitions,
// use the last bus transition during LOW, including any transient/glitch.
// Reset aborts the in-flight bit without erasing cumulative measurements.
module i2c_bus_timing_monitor(input wire rst_n, scl, sda);
    bit ready=0, active=0, address_byte=1, reading=0, pending=0;
    bit prior_rise_valid=0, low_valid=0, high_violation_pending=0;
    integer bit_index=0;
    reg [7:0] shift=0;
    reg sampled_sda;
    realtime last_sda=0, low_edge=0, rise_edge=0, previous_rise=0;
    realtime setup_value=0, vd_value=0, high_change=0;
    realtime period_min=1.0e12, setup_min=1.0e12, hold_min=1.0e12;
    realtime vd_dat_max=0, vd_ack_max=0;
    integer period_n=0, setup_n=0, hold_n=0, vd_dat_n=0, vd_ack_n=0;
    integer period_errors=0, setup_errors=0, hold_errors=0, vd_dat_errors=0, vd_ack_errors=0;
    initial begin @(posedge rst_n); ready=1; end
    always @(negedge rst_n) begin
        active=0; pending=0; bit_index=0; address_byte=1; reading=0;
        low_valid=0; prior_rise_valid=0; high_violation_pending=0;
    end
    always @(sda) begin
        if(ready && rst_n && scl===1'b1) begin
            if(active && bit_index!=0) begin
                hold_errors++; high_change=$realtime; high_violation_pending=1;
                $display("M1_ERROR group=HOLD time_ns=%0.3f bit_index=%0d",$realtime,bit_index);
            end
            if(sda===1'b0) begin
                active=1; address_byte=1; reading=0; bit_index=0; shift=0;
                pending=0; low_valid=0; prior_rise_valid=0;
            end else if(sda===1'b1) begin
                active=0; pending=0; prior_rise_valid=0;
            end
        end else if(ready && rst_n && active && scl===1'b0 && low_valid) begin
            hold_n++;
            if($realtime-low_edge<hold_min) hold_min=$realtime-low_edge;
        end
        last_sda=$realtime;
    end
    always @(posedge scl) begin
        rise_edge=$realtime;
        // Resolve SDA changes at the same timestamp before taking the sample.
        #0.001;
        if(ready && rst_n && active && low_valid) begin
            pending=1; sampled_sda=sda;
            setup_value=rise_edge-last_sda;
            vd_value=(last_sda>low_edge) ? last_sda-low_edge : 0;
        end
    end
    always @(negedge scl) begin
        if(high_violation_pending && rst_n) begin
            if(high_change-$realtime<hold_min) hold_min=high_change-$realtime;
            hold_n++; high_violation_pending=0;
        end
        if(ready && rst_n && active && pending) begin
            setup_n++;
            if(setup_value<setup_min) setup_min=setup_value;
            if(setup_value<250) begin setup_errors++; $display("M1_ERROR group=SETUP value_ns=%0.3f",setup_value); end
            if(bit_index>0 && prior_rise_valid) begin
                period_n++;
                if(rise_edge-previous_rise<period_min) period_min=rise_edge-previous_rise;
                if(rise_edge-previous_rise<10000) begin period_errors++; $display("M1_ERROR group=PERIOD value_ns=%0.3f",rise_edge-previous_rise); end
            end
            if(bit_index<8 && (address_byte || !reading)) begin
                vd_dat_n++;
                if(vd_value>vd_dat_max) vd_dat_max=vd_value;
                if(vd_value>3450) begin vd_dat_errors++; $display("M1_ERROR group=VD_DAT value_ns=%0.3f",vd_value); end
            end else if(bit_index==8 && !address_byte && reading) begin
                vd_ack_n++;
                if(vd_value>vd_ack_max) vd_ack_max=vd_value;
                if(vd_value>3450) begin vd_ack_errors++; $display("M1_ERROR group=VD_ACK value_ns=%0.3f",vd_value); end
            end
            if(bit_index<8) shift={shift[6:0],sampled_sda};
            if(bit_index==7 && address_byte) reading=sampled_sda;
            previous_rise=rise_edge; prior_rise_valid=1;
            if(bit_index==8) begin bit_index=0; address_byte=0; prior_rise_valid=0; end
            else bit_index++;
        end
        pending=0; low_edge=$realtime;
        if(ready && rst_n && active) low_valid=1;
    end
    task report;
        $display("M1_TIMING period_min_ns=%0.3f limit_min=10000 samples=%0d errors=%0d",period_min,period_n,period_errors);
        $display("M1_TIMING setup_min_ns=%0.3f limit_min=250 samples=%0d errors=%0d",setup_min,setup_n,setup_errors);
        $display("M1_TIMING hold_min_ns=%0.3f limit_min=0 samples=%0d errors=%0d",hold_min,hold_n,hold_errors);
        $display("M1_TIMING vd_dat_max_ns=%0.3f limit_max=3450 samples=%0d errors=%0d",vd_dat_max,vd_dat_n,vd_dat_errors);
        $display("M1_TIMING vd_ack_max_ns=%0.3f limit_max=3450 samples=%0d errors=%0d",vd_ack_max,vd_ack_n,vd_ack_errors);
    endtask
endmodule
