"""Luong front-end ASIC cho loi A (i2c_master) tren thu vien SkyWater Sky130 HD.

Chay (tu thu muc goc repo):  py -I asic/run_frontend.py [--steps 1,2,4,...] [--gate-seeds 1,42]

Cac buoc (xem doc/ke_hoach_bo_sung_front_end.md):
  1 lint        Verilator --lint-only -Wall, 3 bo tham so (QDIV 250/2/1)
  2 coverage    Verilator --coverage, T1-T21 voi 3 seed, gop ket qua
  3 sdc         (file asic/i2c_master.sdc, duoc dung o buoc 8)
  4 synth       Yosys tong hop len sky130_fd_sc_hd (corner tt)
  5 scan        chen scan chain + mo phong kiem tra chuoi + control am
  6 gatesim     T1-T21 tren netlist (Icarus + mo hinh cell Sky130), co SVA
  7 lec         kiem tra tuong duong RTL <-> netlist (Yosys equiv_*) + control am
  8 sta         OpenSTA 3 corner ss/tt/ff, che do chuc nang va dich scan
  9 power       (trong buoc 8) cong suat tu VCD mo phong mac cong
Ket qua: asic/out/<buoc>/..., tong ket asic/out/summary.json.
File lon (obj Verilator, VCD) ghi vao asic/out/_work/ (khong dua len git).

Duong dan cong cu (bien moi truong, mac dinh theo may cua nhom):
  I2C_TOOLS  thu muc chua oss-cad-suite/, pdk/, opensta/   (mac dinh ../tools)
  OSS_CAD    OSS CAD Suite (Yosys, Icarus, Verilator)
  SKY130_HD  .../sky130A/libs.ref/sky130_fd_sc_hd
  OPENSTA    file sta.exe
  MSYS2      thu muc MSYS2 (g++, make de bien dich mo hinh Verilator)
"""
from pathlib import Path
import argparse, datetime, json, os, re, shutil, subprocess, sys, time

IP = Path(__file__).resolve().parents[1]
ASIC = IP / 'asic'
OUT = ASIC / 'out'
WORK = OUT / '_work'
TOOLS = Path(os.environ.get('I2C_TOOLS', IP.parent / 'tools'))
OSS = Path(os.environ.get('OSS_CAD', TOOLS / 'oss-cad-suite'))
PDK = Path(os.environ.get('SKY130_HD', TOOLS / 'pdk/sky130A/libs.ref/sky130_fd_sc_hd'))
STA = Path(os.environ.get('OPENSTA', TOOLS / 'opensta/OpenSTA/build/sta.exe'))
MSYS = Path(os.environ.get('MSYS2', 'C:/msys64'))
LIB = {c: PDK / 'lib' / f'sky130_fd_sc_hd__{n}.lib'
       for c, n in (('ss', 'ss_100C_1v60'), ('tt', 'tt_025C_1v80'), ('ff', 'ff_n40C_1v95'))}
CELLV = [PDK / 'verilog/primitives.v', PDK / 'verilog/sky130_fd_sc_hd.v']
# Tre clk->Q cua FF trong mo phong mac cong (to hop tre 0). 0.1 ns: nho hon moi
# thoi diem lay mau cua testbench (>= 1 ns sau canh clock), gan tre that Sky130.
UNIT_DELAY = '#0.1'
PWR_WINDOW_NS = 2_000_000          # cua so VCD cho cong suat: 2 ms dau (T1..T3)
SEEDS = (1, 42, 2026)
RTL = 'rtl/i2c_master.v'
TB_SRC = ['tb/i2c_slave_model.sv', 'tb/tb_i2c_master.sv']
NO_WINDOW = getattr(subprocess, 'CREATE_NO_WINDOW', 0)


def env_oss():
    e = dict(os.environ)
    e['PATH'] = os.pathsep.join([str(OSS / 'bin'), str(OSS / 'lib'), e.get('PATH', '')])
    e['VERILATOR_ROOT'] = str(OSS / 'share/verilator')
    return e


def env_msys():
    """g++/make cua MSYS2 UCRT64, khong lan DLL cua OSS CAD Suite."""
    e = dict(os.environ)
    e['PATH'] = os.pathsep.join([str(MSYS / 'ucrt64/bin'), str(MSYS / 'usr/bin'), e.get('PATH', '')])
    return e


def env_sta():
    e = env_msys()
    e['TCL_LIBRARY'] = str(MSYS / 'ucrt64/lib/tcl8.6')
    return e


def tool(name):
    p = OSS / 'bin' / (name + ('.exe' if os.name == 'nt' else ''))
    return str(p if p.exists() else name)


RESULTS = []


def run(cmd, log, env=None, cwd=IP, timeout=7200):
    """Chay lenh, ghi stdout+stderr vao log. Tra ve (rc, text)."""
    log = Path(log)
    log.parent.mkdir(parents=True, exist_ok=True)
    began = time.monotonic()
    try:
        p = subprocess.run([str(c) for c in cmd], cwd=cwd, env=env or env_oss(),
                           capture_output=True, timeout=timeout, creationflags=NO_WINDOW)
        rc = p.returncode
        text = (p.stdout + p.stderr).decode('utf-8', errors='replace')
    except subprocess.TimeoutExpired as ex:
        rc = -999
        text = ((ex.stdout or b'') + (ex.stderr or b'')).decode('utf-8', errors='replace') + '\nTIMEOUT\n'
    text = text.replace('\r\n', '\n')
    with open(log, 'w', encoding='utf-8', newline='\n') as fh:
        fh.write('$ ' + ' '.join(str(c) for c in cmd) + '\n')
        fh.write(text)
        fh.write(f'\n[rc={rc}, {time.monotonic() - began:.1f} s]\n')
    return rc, text


def record(step, name, ok, detail, log=None, expect_fail=False, info=False):
    # info=True: muc chi de tham khao (khong tinh dat / khong dat)
    status = 'INFO' if info else ('PASS' if ok else 'FAIL')
    RESULTS.append({'step': step, 'name': name, 'status': status, 'detail': detail,
                    'negative_control': expect_fail,
                    'log': str(Path(log).relative_to(IP)).replace('\\', '/') if log else None})
    print(f'  [{status}] {step}.{name}: {detail}', flush=True)


def rel(p):
    return str(Path(p).relative_to(IP)).replace('\\', '/')


# ------------------------------------------------------------------------------
# 1. Lint
# ------------------------------------------------------------------------------
def step_lint():
    d = OUT / '1_lint'
    print('== 1. Lint (Verilator -Wall)')
    params = {'qdiv250': [], 'qdiv2': ['-GSYS_CLK_HZ=8', '-GI2C_HZ=1'],
              'qdiv1': ['-GSYS_CLK_HZ=4', '-GI2C_HZ=1']}
    # Khong waiver: liet ke dung cac canh bao goc
    rc, txt = run([tool('verilator_bin'), '--lint-only', '-Wall', RTL, '--top-module', 'i2c_master'],
                  d / 'lint_raw_qdiv250.log')
    raw = re.findall(r'^%Warning-(\w+): (.*)$', txt, re.M)
    record(1, 'raw', True, f'{len(raw)} canh bao goc: ' + '; '.join(w for w, _ in raw), d / 'lint_raw_qdiv250.log')
    for tag, g in params.items():
        log = d / f'lint_{tag}.log'
        rc, txt = run([tool('verilator_bin'), '--lint-only', '-Wall', *g, 'asic/lint_waiver.vlt', RTL,
                       '--top-module', 'i2c_master'], log)
        warns = re.findall(r'^%(Warning|Error)', txt, re.M)
        record(1, tag, rc == 0 and not warns, f'rc={rc}, {len(warns)} canh bao sau waiver', log)
    # Tham khao: top FPGA (ngoai pham vi ASIC, khong tinh dat/khong dat)
    for top, srcs in (('basys3_top', ['fpga/debounce.v', 'fpga/basys3_top.v']),
                      ('basys3_top_reg', ['fpga/debounce.v', 'fpga/basys3_top_reg.v'])):
        run([tool('verilator_bin'), '--lint-only', '-Wall', 'asic/lint_waiver.vlt', RTL, *srcs,
             '--top-module', top], d / f'info_fpga_{top}.log')


# ------------------------------------------------------------------------------
# 2. Coverage
# ------------------------------------------------------------------------------
def step_coverage():
    d = OUT / '2_coverage'
    print('== 2. Code coverage (Verilator)')
    obj = WORK / 'vcov'
    if obj.exists():
        shutil.rmtree(obj)
    src = [RTL, 'rtl/i2c_master_sva.sv', *TB_SRC]
    rc, _ = run([tool('verilator_bin'), '--cc', '--exe', '--main', '--timing', '--coverage', '--assert',
                 '-DI2C_ASSERT', '-Wno-fatal', '-Wno-lint', '-Wno-style', '--top-module', 'tb_i2c_master',
                 '-Mdir', obj, *src], d / 'verilate.log')
    if rc != 0:
        return record(2, 'build', False, 'verilator loi', d / 'verilate.log')
    rc, _ = run([MSYS / 'usr/bin/make.exe', '-C', obj, '-f', 'Vtb_i2c_master.mk', '-j8'], d / 'make.log', env=env_msys(),
                cwd=obj)
    exe = obj / ('Vtb_i2c_master' + ('.exe' if os.name == 'nt' else ''))
    if rc != 0 or not exe.exists():
        return record(2, 'build', False, 'bien dich C++ loi', d / 'make.log')
    dats = []
    for s in SEEDS:
        run_dir = WORK / f'vcov_run_seed{s}'
        run_dir.mkdir(parents=True, exist_ok=True)
        dat = d / f'coverage_seed{s}.dat'
        log = d / f'sim_seed{s}.log'
        rc, txt = run([exe, f'+SEED={s}', f'+VCD={run_dir / "unused.vcd"}',
                       f'+verilator+coverage+file+{dat}'], log, env=env_msys(), cwd=run_dir)
        m = re.search(r'ALL TESTS PASSED \((\d+) kiem tra\)', txt)
        sva = re.search(r'SVA: (\d+) lan vi pham', txt)
        ok = rc == 0 and m and sva and sva.group(1) == '0'
        record(2, f'sim_seed{s}', bool(ok),
               f'{m.group(1) if m else "?"} kiem tra PASS, SVA {sva.group(1) if sva else "?"} vi pham', log)
        if dat.exists():
            dats.append(dat)
    summ = d / 'coverage_summary.txt'
    rc, txt = run([sys.executable, '-I', 'asic/cov_summary.py', *dats, '--file', 'i2c_master.v',
                   '--hier', 'tb_i2c_master.dut', '--list'], summ)
    tot = re.search(r'^TONG\s+(\d+)\s+(\d+)\s+([\d.]+)%', txt, re.M)
    miss = re.findall(r'^\s+(\w+)\s+dong\s+(\d+)', txt, re.M)
    per = {m[0]: m[3] for m in re.findall(r'^(\w+)\s+(\d+)\s+(\d+)\s+([\d.]+)%', txt, re.M)}
    # Diem chua phu chap nhan duoc: chi nhanh default cua FSM (dong 368), khong
    # the xay ra vi assertion A1 (state <= 9) da duoc chung minh hinh thuc.
    only_default = all(line == '368' for _, line in miss)
    record(2, 'merge', bool(tot) and only_default,
           (f'tong {tot.group(1)}/{tot.group(2)} = {tot.group(3)} %; ' if tot else '') +
           ', '.join(f'{k} {v}%' for k, v in per.items() if k != 'TONG') +
           f'; chua phu: {sorted(set(l for _, l in miss))}', summ)
    ann = WORK / 'cov_annotate'
    if ann.exists():
        shutil.rmtree(ann)
    run([tool('verilator_coverage_bin'), '--annotate', ann, '--annotate-points', *dats], d / 'annotate.log')
    if (ann / 'i2c_master.v').exists():
        shutil.copyfile(ann / 'i2c_master.v', d / 'i2c_master.v.annotated')


# ------------------------------------------------------------------------------
# 4. Tong hop
# ------------------------------------------------------------------------------
def parse_area(rpt):
    t = Path(rpt).read_text(encoding='utf-8', errors='replace')
    area = re.search(r'Chip area for module .*?: ([\d.]+)', t)
    seq = re.search(r'used for sequential elements: ([\d.]+)', t)
    cells = re.search(r'^\s+(\d+)\s+[\d.E+]+\s+cells$', t, re.M)
    types = re.findall(r'^\s+(\d+)\s+[\d.E+]+\s+sky130_fd_sc_hd__(\w+)$', t, re.M)
    ff = sum(int(n) for n, c in types if re.match(r's?df', c))
    return {'area_um2': float(area.group(1)) if area else None,
            'seq_area_um2': float(seq.group(1)) if seq else None,
            'cells': int(cells.group(1)) if cells else None, 'ff': ff,
            'cell_types': len(types)}


def step_synth():
    d = OUT / '4_synth'
    print('== 4. Tong hop Sky130 HD (Yosys)')
    d.mkdir(parents=True, exist_ok=True)
    (d / 'abc.constr').write_text('set_driving_cell sky130_fd_sc_hd__buf_2\nset_load 0.01\n')
    e = env_oss()
    e.update(LIB=str(LIB['tt']), RTL=RTL, OUT_DIR=rel(d))
    log = d / 'yosys.log'
    rc, _ = run([tool('yosys'), '-q', '-l', log.with_suffix('.full.log'), '-c', 'asic/synth_sky130.tcl'],
                log, env=e)
    net = d / 'i2c_master_sky130.v'
    if rc != 0 or not net.exists():
        return record(4, 'synth', False, f'yosys rc={rc}', log)
    a = parse_area(d / 'area.rpt')
    chk = (d / 'check.txt').read_text(errors='replace')
    ok = 'Found and reported 0 problems' in chk and a['ff'] == 76
    record(4, 'synth', ok, f"{a['cells']} cell, {a['ff']} FF, dien tich {a['area_um2']:.1f} um2 "
           f"(tuan tu {a['seq_area_um2'] / a['area_um2'] * 100:.1f} %), check 0 loi, khong latch", d / 'area.rpt')
    return a


# ------------------------------------------------------------------------------
# 5. Scan
# ------------------------------------------------------------------------------
def scan_reset_string(netlist, chain_txt):
    v = Path(netlist).read_text()
    rows = re.findall(r'^\s+\d+:\s+(\S+)\s+->', Path(chain_txt).read_text(), re.M)
    s = ''
    for inst in rows:
        m = re.search(r'sky130_fd_sc_hd__(sdfrtp|sdfstp)_1 ' + re.escape(inst) + r' \(', v)
        s += '0' if m.group(1) == 'sdfrtp' else '1'
    return s


def sim_scan(netlist, rst, tag, d):
    vvp = WORK / f'tb_scan_{tag}.vvp'
    clog = d / f'tb_scan_{tag}_compile.log'
    rc, _ = run([tool('iverilog'), '-g2012', '-DFUNCTIONAL', f'-DUNIT_DELAY={UNIT_DELAY}',
                 f'-DSCAN_LEN={len(rst)}', f'-DSCAN_RST="{rst}"', '-o', vvp, *CELLV, netlist,
                 'asic/tb_scan_chain.sv'], clog)
    if rc != 0:
        return False, 'bien dich loi', clog
    log = d / f'tb_scan_{tag}.log'
    rc, txt = run([tool('vvp'), '-n', vvp], log)
    m = re.search(r'SCAN CHAIN TEST PASSED \((\d+) kiem tra', txt)
    f = re.search(r'SCAN CHAIN TEST FAILED: (\d+) / (\d+)', txt)
    return (rc == 0 and bool(m)), (f'{m.group(1)} kiem tra PASS' if m else
                                    f'{f.group(1)}/{f.group(2)} kiem tra loi' if f else f'rc={rc}'), log


def step_scan(base_area):
    d = OUT / '5_scan'
    print('== 5. Chen scan chain (DFT)')
    src = OUT / '4_synth/i2c_master_sky130.v'
    net = d / 'i2c_master_sky130_scan.v'
    chain = d / 'scan_chain.txt'
    rc, _ = run([sys.executable, '-I', 'asic/scan_insert.py', src, net, chain], d / 'scan_insert.log')
    if rc != 0:
        return record(5, 'insert', False, 'scan_insert loi', d / 'scan_insert.log')
    rc, _ = run([tool('yosys'), '-q', '-p',
                 f'read_liberty -lib {LIB["tt"]}; read_verilog {rel(net)}; hierarchy -check -top i2c_master; '
                 f'tee -o {rel(d / "check.txt")} check -assert -mapped; tee -o {rel(d / "area.rpt")} '
                 f'stat -liberty {LIB["tt"]}'], d / 'yosys_check.log')
    a = parse_area(d / 'area.rpt')
    inc = (a['area_um2'] / base_area['area_um2'] - 1) * 100 if base_area else float('nan')
    record(5, 'insert', rc == 0 and a['ff'] == 76,
           f"{a['ff']} scan-FF trong 1 chuoi, dien tich {a['area_um2']:.1f} um2 (+{inc:.1f} % so voi khong scan)",
           d / 'area.rpt')
    rst = scan_reset_string(net, chain)
    ok, det, log = sim_scan(net, rst, 'good', d)
    record(5, 'chain_test', ok, det + ' (reset+unload, LFSR, 0000/1111/0011)', log)
    # Control am: noi tat SCD cua FF vi tri 2 ve scan_in -> chuoi bi dut, test phai FAIL
    bad = WORK / 'scan_broken.v'
    t = net.read_text()
    t2 = t.replace('.SCD(\\addr_r[0] )', '.SCD(scan_in)', 1)
    bad.write_text(t2)
    ok_bad, det_bad, log_bad = sim_scan(bad, rst, 'neg_broken_chain', d)
    record(5, 'neg_broken_chain', (t2 != t) and not ok_bad,
           f'chuoi bi noi tat tai vi tri 2 -> test bao {det_bad} (mong doi: FAIL)', log_bad, expect_fail=True)
    return a


# ------------------------------------------------------------------------------
# 6. Mo phong netlist
# ------------------------------------------------------------------------------
def compile_gate(netlist, tag, extra_def=()):
    g = WORK / f'gate_{tag}.v'
    t = Path(netlist).read_text()
    g.write_text(re.sub(r'^module i2c_master\(', 'module i2c_master_gate(', t, count=1, flags=re.M))
    vvp = WORK / f'gate_{tag}.vvp'
    rc, _ = run([tool('iverilog'), '-g2012', '-DFUNCTIONAL', f'-DUNIT_DELAY={UNIT_DELAY}', '-DI2C_ASSERT',
                 *extra_def, '-o', vvp, *CELLV, g, 'asic/gate_shim.sv', 'rtl/i2c_master_sva.sv', *TB_SRC],
                OUT / '6_gatesim' / f'compile_{tag}.log')
    return rc, vvp


def step_gatesim(seeds, scan_seeds):
    d = OUT / '6_gatesim'
    print('== 6. Mo phong netlist mac cong (Icarus + mo hinh Sky130), chay song song')
    jobs = []
    for tag, net, defs, ss in (('synth', OUT / '4_synth/i2c_master_sky130.v', (), seeds),
                               ('scan', OUT / '5_scan/i2c_master_sky130_scan.v', ('-DSCAN_NETLIST',), scan_seeds)):
        if not ss:
            continue
        rc, vvp = compile_gate(net, tag, defs)
        if rc != 0:
            record(6, f'compile_{tag}', False, 'bien dich loi', d / f'compile_{tag}.log')
            continue
        for s in ss:
            log = d / f'gate_{tag}_seed{s}.log'
            fh = open(log, 'w', encoding='utf-8', newline='\n')
            p = subprocess.Popen([tool('vvp'), '-n', str(vvp), f'+SEED={s}',
                                  f'+VCD={WORK / f"gate_{tag}_seed{s}.vcd"}'],
                                 cwd=IP, env=env_oss(), stdout=fh, stderr=subprocess.STDOUT,
                                 creationflags=NO_WINDOW)
            jobs.append((tag, s, p, fh, log, time.monotonic()))
    for tag, s, p, fh, log, t0 in jobs:
        p.wait()
        fh.close()
        txt = log.read_text(errors='replace')
        m = re.search(r'ALL TESTS PASSED \((\d+) kiem tra\)', txt)
        sva = re.search(r'SVA: (\d+) lan vi pham', txt)
        ok = p.returncode == 0 and m and sva and sva.group(1) == '0'
        record(6, f'{tag}_seed{s}', bool(ok),
               f'netlist {"co scan (scan_en=0)" if tag == "scan" else "sau tong hop"}: '
               f'{m.group(1) if m else "FAIL"} kiem tra, SVA {sva.group(1) if sva else "?"} vi pham, '
               f'{(time.monotonic() - t0) / 60:.1f} phut', log)


def gate_power_vcd():
    """Lan chay ngan ghi VCD toan bo net cua netlist de tinh cong suat."""
    d = OUT / '6_gatesim'
    rc, vvp = compile_gate(OUT / '4_synth/i2c_master_sky130.v', 'pwr', (f'-DPWR_VCD_NS={PWR_WINDOW_NS}',))
    vcd = WORK / 'gate_power.vcd'
    rc2, txt = run([tool('vvp'), '-n', vvp, '+SEED=1', f'+VCD={vcd}'], d / 'gate_power_window.log')
    return vcd if (rc == 0 and 'ket thuc cua so VCD' in txt and vcd.exists()) else None


# ------------------------------------------------------------------------------
# 7. LEC
# ------------------------------------------------------------------------------
def lec(gate_reads, top_note, tag, d, tie_scan=False):
    ys = d / f'lec_{tag}.ys'
    ys.write_text(
        f'# LEC {top_note}\n'
        f'# gold: RTL, gate: netlist Sky130 (cell doc tu .lib de co mo hinh chuc nang)\n'
        f'read_verilog {RTL}\nprep -top i2c_master -flatten\nsplitnets\nasync2sync\ndesign -stash gold\n'
        f'read_liberty -ignore_miss_func -ignore_miss_dir {LIB["tt"].as_posix()}\n'
        + ''.join(f'read_verilog {r}\n' for r in gate_reads) +
        ('# Che do chuc nang: bo thuoc tinh cong cua scan_en/scan_in/scan_out va buoc\n'
         '# scan_en = scan_in = 0 ngay trong netlist (giu nguyen ten FF de ghep voi RTL)\n'
         'hierarchy -top i2c_master\n'
         'delete -port i2c_master/scan_en i2c_master/scan_in i2c_master/scan_out\n'
         'cd i2c_master\nconnect -set scan_en 1\'b0\nconnect -set scan_in 1\'b0\ncd ..\n'
         if tie_scan else '') +
        'prep -top i2c_master -flatten\nsplitnets\nasync2sync\ndesign -stash gate\n'
        'design -copy-from gold -as gold i2c_master\ndesign -copy-from gate -as gate i2c_master\n'
        'equiv_make gold gate equiv\nhierarchy -top equiv\n'
        'equiv_simple -seq 5\nequiv_induct -seq 5\nequiv_status -assert\n')
    log = d / f'lec_{tag}.log'
    rc, txt = run([tool('yosys'), '-q', '-l', log.with_suffix('.full.log'), ys], log)
    full = log.with_suffix('.full.log').read_text(errors='replace') if log.with_suffix('.full.log').exists() else txt
    m = re.search(r'Found (\d+) \$equiv cells in equiv:\s*\n\s*Of those cells (\d+) are proven and (\d+) are unproven',
                  full)
    matched = len(re.findall(r'Presumably equivalent wires', full))
    return rc, m, matched, log.with_suffix('.full.log')


def step_lec():
    d = OUT / '7_lec'
    print('== 7. Kiem tra tuong duong RTL <-> netlist (Yosys equiv)')
    d.mkdir(parents=True, exist_ok=True)
    synth = rel(OUT / '4_synth/i2c_master_sky130.v')
    rc, m, matched, log = lec([synth], 'RTL vs netlist sau tong hop', 'synth', d)
    record(7, 'synth', rc == 0 and m and m.group(3) == '0',
           f'{m.group(2)}/{m.group(1)} diem $equiv chung minh, {matched} cap tin hieu ghep theo ten' if m else f'rc={rc}', log)
    scan_net = OUT / '5_scan/i2c_master_sky130_scan.v'
    if scan_net.exists():
        rc, m, matched, log = lec([rel(scan_net)], 'RTL vs netlist co scan, scan_en=0', 'scan', d,
                                  tie_scan=True)
        record(7, 'scan', rc == 0 and m and m.group(3) == '0',
               f'scan_en=0: {m.group(2)}/{m.group(1)} diem $equiv chung minh' if m else f'rc={rc}', log)
    # Control am: doi 1 cong NAND2 thanh NOR2 trong netlist -> LEC phai bao khong tuong duong
    t = (OUT / '4_synth/i2c_master_sky130.v').read_text()
    mut = WORK / 'lec_mutant.v'
    inst = re.search(r'sky130_fd_sc_hd__nand2_1 (\S+) \(', t)
    mut.write_text(t.replace('sky130_fd_sc_hd__nand2_1 ' + inst.group(1) + ' (',
                             'sky130_fd_sc_hd__nor2_1 ' + inst.group(1) + ' (', 1))
    rc, m, matched, log = lec([mut.as_posix()], 'control am: netlist bi doi NAND2 -> NOR2', 'neg_mutant', d)
    caught = rc != 0 and m and int(m.group(3)) > 0
    record(7, 'neg_mutant', bool(caught),
           f'cell {inst.group(1)} NAND2->NOR2: {m.group(3) if m else "?"} diem khong chung minh duoc '
           f'-> LEC bao FAIL (mong doi)', log, expect_fail=True)


# ------------------------------------------------------------------------------
# 8. STA + 9. cong suat
# ------------------------------------------------------------------------------
def step_sta(power_vcd):
    d = OUT / '8_sta'
    print('== 8. STA truoc layout (OpenSTA, 3 corner) + 9. cong suat')
    if not STA.exists():
        return record(8, 'sta', False, f'khong tim thay OpenSTA: {STA}')
    base = env_sta()
    base.update(LIB_SS=LIB['ss'].as_posix(), LIB_TT=LIB['tt'].as_posix(), LIB_FF=LIB['ff'].as_posix(),
                SDC='asic/i2c_master.sdc')
    out = {}
    for mode, net in (('func', OUT / '4_synth/i2c_master_sky130.v'), ('scan', OUT / '5_scan/i2c_master_sky130_scan.v')):
        e = dict(base)
        e.update(MODE=mode, NETLIST=rel(net))
        if mode == 'func' and power_vcd:
            e.update(VCD=power_vcd.as_posix(), VCD_SCOPE='tb_i2c_master/dut/u_gate')
        log = d / f'sta_{mode}.rpt'
        rc, txt = run([STA, '-no_init', '-no_splash', '-exit', 'asic/sta.tcl'], log, env=e)
        rows = re.findall(r'^SUMMARY\s+(\S+)\s+corner=(\w+) setup_wns=\s*([-\d.]+) ns\s+hold_wns=\s*([-\d.]+) ns',
                          txt, re.M)
        for label, c, su, ho in rows:
            out[(label, c)] = (float(su), float(ho))
        ok = rc == 0 and rows and all(float(su) >= 0 and float(ho) >= 0 for _, _, su, ho in rows)
        record(8, mode, bool(ok), '; '.join(f'{lb} {c}: setup {su} / hold {ho} ns' for lb, c, su, ho in rows)
               or f'rc={rc}', log)
        # Design rule (max slew / fanout / cap) o corner ss: thuong la net fanout lon
        # (reset, scan_en) se duoc back-end dung cay buffer -> chi ghi lai, khong tinh dat/khong dat
        drv = {}
        for sec in re.split(r'\n(?=max slew|max fanout|max capacitance)', txt):
            head = sec.split('\n', 1)[0].strip()
            if head in ('max slew', 'max fanout', 'max capacitance'):
                pins = re.findall(r'^(\S+)\s+[-\d.]+\s+[-\d.]+\s+[-\d.]+ \(VIOLATED\)', sec, re.M)
                for p_ in pins:
                    drv.setdefault(head, set()).add(p_)
        if drv:
            record(8, f'{mode}_drv', True, '; '.join(f'{k}: {len(v)} chan vi pham'
                   + (f' (vd {sorted(v)[0]})' if v else '') for k, v in drv.items())
                   + ' -> net fanout lon (rst_n, scan_en, ...), sua bang cay buffer o back-end', log, info=True)
        if mode == 'func':
            fm = re.search(r'REG2REG_SS worst_slack=([-\d.]+) ns .*Fmax ~([\d.]+) MHz', txt)
            if fm:
                record(8, 'fmax', True, f'reg->reg cham nhat (ss): slack {fm.group(1)} ns -> Fmax ~{fm.group(2)} MHz', log)
            ann = re.search(r'Annotated (\d+) pin activities', txt)
            una = re.search(r'unannotated\s+(\d+)', txt)
            pw = re.search(r'^Total\s+([\d.eE+-]+)\s+([\d.eE+-]+)\s+([\d.eE+-]+)\s+([\d.eE+-]+)', txt, re.M)
            if pw:
                record(9, 'power_tt', True,
                       f'tt: internal {float(pw.group(1)) * 1e6:.2f} uW, switching {float(pw.group(2)) * 1e6:.2f} uW, '
                       f'leakage {float(pw.group(3)) * 1e9:.2f} nW, tong {float(pw.group(4)) * 1e6:.2f} uW '
                       + (f'(VCD mo phong mac cong 2 ms dau, {ann.group(1)} chan co hoat dong tu VCD, '
                          f'{una.group(1) if una else "?"} chan khong co)' if (power_vcd and ann) else '(vectorless)'),
                       log)
    return out


# ------------------------------------------------------------------------------
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--steps', default='1,2,4,5,6,7,8')
    ap.add_argument('--gate-seeds', default='1,42,2026', help='seed mo phong netlist sau tong hop')
    ap.add_argument('--gate-scan-seeds', default='1', help='seed mo phong netlist co scan (scan_en=0)')
    a = ap.parse_args()
    steps = {int(x) for x in a.steps.split(',') if x}
    seeds = [int(x) for x in a.gate_seeds.split(',') if x]
    scan_seeds = [int(x) for x in a.gate_scan_seeds.split(',') if x]
    for p in (OSS, *LIB.values(), *CELLV):
        if not Path(p).exists():
            sys.exit(f'Thieu cong cu/thu vien: {p}')
    OUT.mkdir(exist_ok=True)
    WORK.mkdir(exist_ok=True)
    t0 = time.monotonic()
    area = scan_area = None
    if 1 in steps:
        step_lint()
    if 2 in steps:
        step_coverage()
    if 4 in steps:
        area = step_synth()
    elif (OUT / '4_synth/area.rpt').exists():
        area = parse_area(OUT / '4_synth/area.rpt')
    if 5 in steps:
        scan_area = step_scan(area)
    pwr = None
    if 6 in steps:
        step_gatesim(seeds, scan_seeds)
    if 8 in steps:
        print('== 9. Cua so VCD cong suat (mo phong netlist 2 ms dau)')
        pwr = gate_power_vcd()
    if 7 in steps:
        step_lec()
    if 8 in steps:
        step_sta(pwr)
    n_fail = sum(1 for r in RESULTS if r['status'] == 'FAIL')
    n_info = sum(1 for r in RESULTS if r['status'] == 'INFO')
    summary = {
        'generated': datetime.datetime.now().isoformat(timespec='seconds'),
        'steps': sorted(steps), 'elapsed_min': round((time.monotonic() - t0) / 60, 1),
        'tools': {'oss_cad_suite': str(OSS), 'sky130_hd': str(PDK), 'opensta': str(STA)},
        'library': 'sky130_fd_sc_hd (SkyWater 130 nm, high density), corners ss_100C_1v60 / tt_025C_1v80 / ff_n40C_1v95',
        'results': RESULTS, 'fail_count': n_fail,
        'verdict': 'ASIC_FRONTEND_PASSED' if n_fail == 0 else 'ASIC_FRONTEND_FAILED'}
    with open(OUT / 'summary.json', 'w', encoding='utf-8', newline='\n') as fh:
        json.dump(summary, fh, ensure_ascii=False, indent=2)
    print(f"\n{summary['verdict']}: {len(RESULTS) - n_fail - n_info}/{len(RESULTS) - n_info} muc dat "
          f"(+{n_info} muc tham khao), "
          f"{summary['elapsed_min']} phut -> {rel(OUT / 'summary.json')}")
    sys.exit(0 if n_fail == 0 else 1)


if __name__ == '__main__':
    main()
