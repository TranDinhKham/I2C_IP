"""Mutation check: three one-line RTL faults and whether the testbench catches them.

Each mutant changes exactly one line of rtl/i2c_master.v in a temporary copy:
  late_data  : SCL pulled low one quarter early in ADDR/WRITE -> SDA changes 5 us after SCL falls (tVD;DAT)
  fast_clk   : QDIV divides by 5 instead of 4 -> SCL period 8 us (> 100 kHz)
  final_nack : ack_err ignores a NACK on the last written byte
final_nack is also run against the testbench before X016 (sim/mutants/tb_i2c_master_truoc_X016.sv)
to show that it slipped through the old test set.
Tool paths: IVERILOG_BIN (default C:/iverilog/bin, otherwise iverilog found in PATH).
Work folder: I2C_WORK_ROOT (default D:/ if it exists, otherwise the system temp folder).
Writes evidence/C003-mutants-<timestamp>-*.
"""
from pathlib import Path
import datetime, hashlib, json, os, re, shutil, subprocess, tempfile

IP = Path(__file__).resolve().parents[1]
E = IP / 'evidence'


def tool_dir(env, default, exe):
    """Thu muc chua cong cu: bien moi truong > duong dan mac dinh > tim trong PATH."""
    if os.environ.get(env):
        return Path(os.environ[env])
    if Path(default).is_dir():
        return Path(default)
    found = shutil.which(exe)
    return Path(found).parent if found else Path(default)


def work_root():
    """Thu muc lam viec ASCII: I2C_WORK_ROOT > D:/ (neu co) > thu muc tam cua he thong."""
    if os.environ.get('I2C_WORK_ROOT'):
        return Path(os.environ['I2C_WORK_ROOT'])
    return Path('D:/') if Path('D:/').is_dir() else Path(tempfile.gettempdir())


IVBIN = tool_dir('IVERILOG_BIN', 'C:/iverilog/bin', 'iverilog')
MUTANTS = {
    'late_data': ("                        2'd2: scl_oe_r <= 1'b1;            // SCL xuong\n                        2'd3: begin\n                            if (bit_cnt == 3'd0) begin\n                                sda_oe_r <= 1'b0;          // tha SDA cho slave ACK",
                  "                        2'd1: scl_oe_r <= 1'b1;            // SCL xuong\n                        2'd3: begin\n                            if (bit_cnt == 3'd0) begin\n                                sda_oe_r <= 1'b0;          // tha SDA cho slave ACK"),
    'fast_clk': ("(SYS_CLK_HZ / I2C_HZ) / 4 : 0;", "(SYS_CLK_HZ / I2C_HZ) / 5 : 0;"),
    'final_nack': None,  # handled below: only inside S_WRITE_ACK
}
RUNS = [  # name, rtl, testbench, plusargs, expect_fail
    ('good-seed-99', 'rtl/i2c_master.v', 'tb/tb_i2c_master.sv', ['+SEED=99'], False),
    ('mut-late-data', 'mut_late_data.v', 'tb/tb_i2c_master.sv', ['+SEED=1', '+CORE_ONLY'], True),
    ('mut-fast-clk', 'mut_fast_clk.v', 'tb/tb_i2c_master.sv', ['+SEED=1', '+CORE_ONLY'], True),
    ('mut-final-nack-tb-truoc-X016', 'mut_final_nack.v', 'sim/mutants/tb_i2c_master_truoc_X016.sv', ['+SEED=1'], False),
    ('mut-final-nack-tb-X016', 'mut_final_nack.v', 'tb/tb_i2c_master.sv', ['+SEED=1', '+CORE_ONLY'], True),
]

def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def main():
    tag = datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
    prefix = 'C003-mutants-' + tag
    work = work_root() / ('i2c_mutants_' + tag); work.mkdir(parents=True, exist_ok=False)
    rtl = (IP / 'rtl/i2c_master.v').read_text(encoding='utf-8')
    files = {}
    for name, rep in MUTANTS.items():
        if rep is None:
            before, after = rtl.split('S_WRITE_ACK: begin', 1)
            changed = after.replace("2'd1: ack_err  <= sda_in;", "2'd1: ack_err  <= sda_in && !last_byte;", 1)
            text = before + 'S_WRITE_ACK: begin' + changed
        else:
            assert rtl.count(rep[0]) == 1, name
            text = rtl.replace(rep[0], rep[1])
        assert text != rtl
        (work / f'mut_{name}.v').write_text(text, encoding='utf-8')
        files[f'mut_{name}.v'] = sha(work / f'mut_{name}.v')
    results = []
    for name, src, tb, plus, expect_fail in RUNS:
        d = work / name; (d / 'sim_out').mkdir(parents=True)
        rtl_path = IP / src if src.startswith('rtl/') else work / src
        cmd = [str(IVBIN / 'iverilog'), '-g2012', '-Wall', '-DI2C_ASSERT', '-s', 'tb_i2c_master', '-o', 'sim.vvp',
               str(rtl_path), str(IP / 'rtl/i2c_master_sva.sv'), str(IP / 'tb/i2c_slave_model.sv'), str(IP / tb)]
        c = subprocess.run(cmd, cwd=d, capture_output=True, text=True)
        r = subprocess.run([str(IVBIN / 'vvp'), '-n', 'sim.vvp', *plus], cwd=d, capture_output=True, text=True, errors='replace')
        out = c.stdout + c.stderr + r.stdout + r.stderr + f'\nEXIT={r.returncode}\n'
        log = E / f'{prefix}-{name}.log'; log.write_text(out, encoding='utf-8')
        passed = 'ALL TESTS PASSED' in out and r.returncode == 0
        m1 = sorted(set(re.findall(r'M1_ERROR group=(\w+)', out)))
        fails = [l for l in out.splitlines() if 'FAILED' in l][-3:]
        caught = not passed
        results.append(dict(run=name, rtl=src, testbench=tb, plusargs=plus, exit=r.returncode,
                            all_tests_passed=passed, caught=caught, expected_caught=expect_fail,
                            m1_error_groups=m1, failed_lines=fails, log=log.name,
                            ok=(caught == expect_fail)))
        print(f'{name}: exit={r.returncode} caught={caught} expected={expect_fail}', flush=True)
    summary = dict(result='MUTANTS_AS_EXPECTED' if all(x['ok'] for x in results) else 'MUTANTS_UNEXPECTED',
                   rtl_sha256=sha(IP / 'rtl/i2c_master.v'), mutant_sha256=files,
                   old_testbench_sha256=sha(IP / 'sim/mutants/tb_i2c_master_truoc_X016.sv'), runs=results)
    (E / f'{prefix}-summary.json').write_text(json.dumps(summary, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(summary['result'], flush=True)
    raise SystemExit(summary['result'] != 'MUTANTS_AS_EXPECTED')

if __name__ == '__main__':
    main()
