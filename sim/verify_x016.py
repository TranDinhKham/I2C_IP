"""Full M1/M2 regression in an exclusive ASCII snapshot, with new evidence.

No shared sim_out is written. --ip-only is a development run, never a release.
All three final seeds run T1..T21 (no CORE_ONLY). Formal and negative controls
are kept distinct from functional PASS and are described in the summary.
"""
from pathlib import Path
import argparse, datetime, hashlib, json, os, re, shutil, subprocess, tempfile, time

IP=Path(__file__).resolve().parents[1]
E=IP/'evidence'
EXE='.exe' if os.name=='nt' else ''

def tool_dir(env,default,exe):
    """Thu muc chua cong cu: bien moi truong > duong dan mac dinh > tim trong PATH."""
    if os.environ.get(env):return Path(os.environ[env])
    if Path(default).is_dir():return Path(default)
    found=shutil.which(exe)
    return Path(found).parent if found else Path(default)

def find_yosys():
    if os.environ.get('YOSYS'):return Path(os.environ['YOSYS'])
    pip_yosys=Path(os.environ.get('APPDATA',''))/'Python/Python314/Scripts/yowasp-yosys.exe'
    if pip_yosys.is_file():return pip_yosys
    found=shutil.which('yowasp-yosys') or shutil.which('yosys')
    return Path(found) if found else pip_yosys

def work_root():
    """Thu muc lam viec ASCII: I2C_WORK_ROOT > D:/ (neu co) > thu muc tam cua he thong."""
    if os.environ.get('I2C_WORK_ROOT'):return Path(os.environ['I2C_WORK_ROOT'])
    return Path('D:/') if Path('D:/').is_dir() else Path(tempfile.gettempdir())

# Tool paths: override with IVERILOG_BIN / YOSYS / I2C_WORK_ROOT environment variables.
IVBIN=tool_dir('IVERILOG_BIN','C:/iverilog/bin','iverilog')
IVER=IVBIN/('iverilog'+EXE)
VVP=IVBIN/('vvp'+EXE)
YOSYS=find_yosys()
NO_WINDOW=getattr(subprocess,'CREATE_NO_WINDOW',0)
SOURCES=['rtl/i2c_master.v','rtl/i2c_master_sva.sv','tb/i2c_slave_model.sv',
 'tb/tb_i2c_master.sv','tb/tb_i2c_timing_control.sv','tb/tb_basys3_top.sv',
 'tb/tb_basys3_top_reg.sv','tb/tb_i2c_param.sv','tb/tb_i2c_stretch.sv','tb/tb_i2c_reset.sv',
 'fpga/basys3_top.v','fpga/basys3_top_reg.v','fpga/debounce.v','formal/i2c_formal.ys','sim/verify_x016.py']

def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    ap=argparse.ArgumentParser();ap.add_argument('--ip-only',action='store_true');args=ap.parse_args()
    tag=datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
    prefix='X016-'+('development-' if args.ip_only else 'final-')+tag
    work=work_root()/('i2c_check_X016_'+tag);work.mkdir(exist_ok=False)
    (work/'sim_out').mkdir()
    hashes={};records=[];failures=[];artifacts={}
    for rel in SOURCES:
        dst=work/rel;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(IP/rel,dst);hashes[rel]=sha(dst)
    def run(name,command,marker=None,negative=False,sva=False,timeout=900):
        began=time.monotonic();timed_out=False
        try:
            proc=subprocess.run([str(x) for x in command],cwd=work,capture_output=True,timeout=timeout,
                                creationflags=NO_WINDOW)
            rc=proc.returncode;out=(proc.stdout+proc.stderr).decode('utf-8',errors='replace')
        except subprocess.TimeoutExpired as exc:
            timed_out=True;rc=None;out=((exc.stdout or b'')+(exc.stderr or b'')).decode('utf-8',errors='replace')+'\nRUNNER_TIMEOUT\n'
        log=E/f'{prefix}-{name}.log';log.write_text(out,encoding='utf-8')
        candidates=[line for line in out.splitlines() if re.search(r'\b(?:ERROR|FAILED|TIMEOUT|FATAL)\b|M1_ERROR|CHECK_FAIL',line,re.I)]
        progress=[]
        if name.startswith('formal-') and 'Induction step proven: SUCCESS!' in out and rc==0:
            progress=[line for line in candidates if line=='Induction step failed. Incrementing induction length.']
        bad=[line for line in candidates if line not in progress]
        sva_values=re.findall(r'(?:SVA:\s*(\d+)|\bsva=(\d+))',out,re.I)
        sva_zero=bool(sva_values) and all(int(a or b)==0 for a,b in sva_values)
        accepted=(rc is not None and rc!=0 if negative else rc==0) and not timed_out
        accepted=accepted and (marker is None or marker in out) and (negative or not bad) and (not sva or sva_zero)
        if negative and ('RUNNER_TIMEOUT' in out or 'TIMING_CONTROL_MISSED' in out):accepted=False
        item=dict(name=name,command=[str(x) for x in command],cwd=str(work),exit=rc,
                  expected_exit='nonzero' if negative else 0,marker=marker,accepted=accepted,
                  seconds=round(time.monotonic()-began,3),log=log.name,negative_control=negative,
                  diagnostic_lines=bad,classified_formal_progress=progress,sva_required=sva,
                  sva_zero_observed=sva_zero if sva else None,
                  result_lines=[line for line in out.splitlines() if re.search(r'PASSED|RESULT|SUMMARY|SVA:|M1_TIMING|TIMING_CONTROL_DETECTED|so giao dich|Induction step proven',line)])
        records.append(item)
        if not accepted:failures.append(name)
        (E/f'{prefix}-runs.json').write_text(json.dumps(records,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
        print(f'{name}: exit={rc} accepted={accepted} seconds={item["seconds"]}',flush=True)
        return out,accepted
    def sim(name,top,tb,extra=(),source='rtl/i2c_master.v',negative=False,marker=None,plus=(),sva=True):
        _,ok=run(name+'-compile',[IVER,'-g2012','-Wall','-DI2C_ASSERT','-s',top,'-o',name+'.vvp',source,'rtl/i2c_master_sva.sv','tb/i2c_slave_model.sv',*extra,tb])
        return run(name,[VVP,'-n',name+'.vvp',*plus],marker,negative,sva) if ok else ('',False)
    def preserve(name,src):
        if src.is_file():
            dst=E/f'{prefix}-{name}';shutil.copyfile(src,dst);artifacts[dst.name]={'sha256':sha(dst),'bytes':dst.stat().st_size}
    seeds=[1] if args.ip_only else [1,42,2026]
    run('icarus-version',[IVER,'-V'])
    for seed in seeds:
        sim(f'ip-seed-{seed}','tb_i2c_master','tb/tb_i2c_master.sv',marker='ALL TESTS PASSED',
            plus=(f'+SEED={seed}','+VCD=sim_out/tb_i2c_master.vcd'))
        preserve(f'ip-seed-{seed}.vcd',work/'sim_out/tb_i2c_master.vcd')
    if not args.ip_only:
        sim('board','tb_basys3_top','tb/tb_basys3_top.sv',extra=('fpga/basys3_top.v','fpga/debounce.v'),marker='BOARD TEST PASSED',
            plus=('+VCD=sim_out/tb_basys3_top.vcd',))
        preserve('board.vcd',work/'sim_out/tb_basys3_top.vcd')
        sim('board-reg','tb_basys3_top_reg','tb/tb_basys3_top_reg.sv',extra=('fpga/basys3_top_reg.v','fpga/debounce.v'),
            marker='BOARD REG TEST PASSED',plus=('+VCD=sim_out/tb_basys3_top_reg.vcd',))
        preserve('board-reg.vcd',work/'sim_out/tb_basys3_top_reg.vcd')
        for name,top in [('param','param_probe'),('stretch','stretch_probe'),('reset','reset_probe')]:
            sim(name,top,'tb/tb_i2c_'+name+'.sv',marker={'param':'PARAM_FUNCTIONAL_PROBE_PASSED','stretch':'STRETCH_PROBE_PASSED','reset':'RESET_PROBE_PASSED'}[name])
            preserve(name+'.vcd',work/(name+'_probe.vcd'))
        _,ok=run('timing-control-compile',[IVER,'-g2012','-Wall','-s','tb_i2c_timing_control','-o','timing-control.vvp','tb/tb_i2c_master.sv','tb/tb_i2c_timing_control.sv'])
        if ok:
            run('timing-good',[VVP,'-n','timing-control.vvp','+TARGET=GOOD'],'TIMING_GOOD_CONTROL_PASSED')
            for target in ['PERIOD','SETUP','HOLD','VD_DAT','VD_ACK']:
                run('negative-timing-'+target.lower(),[VVP,'-n','timing-control.vvp','+TARGET='+target],'TIMING_CONTROL_DETECTED target='+target,negative=True)
        original=(work/'rtl/i2c_master.v').read_text(encoding='utf-8-sig')
        for label,expr in [('payload',"shreg ^ 8'h01"),('x',"8'hxx"),('z',"8'hzz")]:
            mutant=original.replace('rdata       <= shreg;','rdata       <= '+expr+';');assert mutant!=original
            dest=work/f'rtl/mutant_{label}.v';dest.write_text(mutant,encoding='utf-8');hashes[f'rtl/mutant_{label}.v']=sha(dest)
            sim('negative-'+label,'param_probe','tb/tb_i2c_param.sv',source=f'rtl/mutant_{label}.v',negative=True,marker='PARAM_FUNCTIONAL_PROBE_FAILED')
        # Preserve the byte-final ACK/NACK checker control on current RTL.
        mutant=original.replace('sda_oe_r    <= ~last_byte;',"sda_oe_r    <= 1'b1;")
        assert mutant!=original
        (work/'rtl/mutant_read_ack.v').write_text(mutant,encoding='utf-8');hashes['rtl/mutant_read_ack.v']=sha(work/'rtl/mutant_read_ack.v')
        sim('negative-read-ack','param_probe','tb/tb_i2c_param.sv',source='rtl/mutant_read_ack.v',negative=True,marker='PARAM_FUNCTIONAL_PROBE_FAILED',sva=False)
        # Only final write ACK errors are suppressed; T21 must fail explicitly.
        before,after=original.split('S_WRITE_ACK: begin',1)
        changed=after.replace("2'd1: ack_err  <= sda_in;","2'd1: ack_err  <= sda_in && !last_byte;",1)
        assert changed!=after
        (work/'rtl/mutant_final_nack.v').write_text(before+'S_WRITE_ACK: begin'+changed,encoding='utf-8');hashes['rtl/mutant_final_nack.v']=sha(work/'rtl/mutant_final_nack.v')
        sim('negative-final-nack','tb_i2c_master','tb/tb_i2c_master.sv',source='rtl/mutant_final_nack.v',negative=True,marker='T21: ack_err must be 1 at done',plus=('+SEED=1','+CORE_ONLY'),sva=False)
        for label,sys_hz,i2c_hz in [('zero-sys',0,100000),('negative-sys',-1,100000),('zero-i2c',100000000,0),('negative-i2c',100000000,-1),('qdiv-zero',399999,100000),('overflow-denominator',2147483647,600000000)]:
            (work/'invalid.sv').write_text(f'module invalid; i2c_master #(.SYS_CLK_HZ({sys_hz}),.I2C_HZ({i2c_hz})) dut(); endmodule\n',encoding='ascii')
            sim('invalid-'+label,'invalid','invalid.sv',negative=True,marker='I2C_CONFIG_REJECTED',sva=False)
        run('yosys-version',[YOSYS,'-V'])
        for q in [1,2]:
            formal=(work/'formal/i2c_formal.ys').read_text().replace('-set SYS_CLK_HZ 8',f'-set SYS_CLK_HZ {4*q}')
            script=work/f'formal-q{q}.ys';script.write_text(formal,encoding='ascii')
            run(f'formal-q{q}',[YOSYS,'-Q','-T','-s',script.name],'Induction step proven: SUCCESS!',timeout=240)
    for rel in SOURCES:
        if sha(IP/rel)!=hashes[rel]:failures.append('source-changed-during-run:'+rel)
    summary=dict(result=('X016_DEVELOPMENT_PASSED' if args.ip_only else 'X016_REGRESSION_PASSED') if not failures else 'X016_REGRESSION_FAILED',
                 prefix=prefix,work=str(work),sources=hashes,runs=records,failures=failures,artifacts=artifacts,
                 seeds=seeds,core_only_for_positive_runs=False,formal_scope='15 safety assertions at QDIV1/2; not payload/liveness/QDIV250',
                 rtl_sha256=hashes['rtl/i2c_master.v'],board_xsim='Separate run_board_xsim.py record required before release',
                 timing_reference='https://www.nxp.com/docs/en/user-guide/UM10204.pdf Table 11 / Figure 38; ideal digital bus')
    (E/f'{prefix}-summary.json').write_text(json.dumps(summary,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
    print(json.dumps({k:summary[k] for k in ['result','prefix','failures']},ensure_ascii=False),flush=True)
    raise SystemExit(bool(failures))

if __name__=='__main__':main()
