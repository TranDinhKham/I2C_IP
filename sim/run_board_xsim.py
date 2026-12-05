"""Board-level XSim (RTL, optionally X009 routed timing netlist), each in a fresh ASCII directory.

Set VIVADO_BIN to the Vivado 2023.2 bin folder if it is not C:/Xilinx/Vivado/2023.2/bin.
Work folder: I2C_WORK_ROOT (default D:/ if it exists, otherwise the system temp folder; must be an ASCII path).
Windows only (calls the Vivado .bat launchers through cmd.exe).
"""
from pathlib import Path
import datetime,hashlib,json,os,shutil,subprocess,tempfile,time,re,argparse
IP=Path(__file__).resolve().parents[1];E=IP/'evidence';BIN=Path(os.environ.get('VIVADO_BIN','C:/Xilinx/Vivado/2023.2/bin'))
def work_root():
 """Thu muc lam viec ASCII: I2C_WORK_ROOT > D:/ (neu co) > thu muc tam cua he thong."""
 if os.environ.get('I2C_WORK_ROOT'):return Path(os.environ['I2C_WORK_ROOT'])
 return Path('D:/') if Path('D:/').is_dir() else Path(tempfile.gettempdir())
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--timing',action='store_true',help='Also run slow full SDF timing-check simulation');ap.add_argument('--timeout',type=int,default=3600);ap.add_argument('--task-id',default='X016',help='Evidence prefix, default X016');args=ap.parse_args();assert args.timeout>0
 assert re.fullmatch(r'X\d{3}',args.task_id),'Invalid task ID'
 stamp=datetime.datetime.now().strftime('%Y%m%d_%H%M%S');prefix=args.task_id+'-xsim-'+stamp
 work=work_root()/('i2c_xsim_'+args.task_id+'_'+stamp);work.mkdir(exist_ok=False)
 old=json.loads((E/'X009-summary.json').read_text(encoding='utf-8'))
 assert sha(IP/'rtl/i2c_master.v')==old['rtl_sha256']
 records=[];sources={'sim/run_board_xsim.py':sha(Path(__file__))}
 def run(mode,stage,args,cwd,timeout=420):
  cmd=['cmd.exe','/d','/c',str(BIN/(stage+'.bat')),*args];before=time.monotonic()
  log=E/f'{prefix}-{mode}-{stage}.log'
  print(f'{mode} {stage} START',flush=True)
  with log.open('wb') as f:
   p=subprocess.Popen(cmd,cwd=cwd,stdout=f,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
   try:rc=p.wait(timeout=timeout)
   except subprocess.TimeoutExpired:
    # Stop only this invocation and descendants; preserve its partial log.
    subprocess.run(['taskkill','/PID',str(p.pid),'/T','/F'],capture_output=True,creationflags=subprocess.CREATE_NO_WINDOW);rc=None
  txt=log.read_text(encoding='utf-8',errors='replace')
  bad=re.findall(r'^.*(?:\bERROR\b|\bFAILED\b|\bTIMEOUT\b|\bFATAL\b).*$',txt,re.M)
  accepted=rc==0 and not bad
  records.append(dict(mode=mode,stage=stage,command=cmd,cwd=str(cwd),exit=rc,seconds=round(time.monotonic()-before,3),log=log.name,accepted=accepted,diagnostic_lines=bad))
  (E/f'{prefix}-runs.json').write_text(json.dumps(records,indent=2),encoding='utf-8')
  print(f'{mode} {stage} exit={rc} seconds={records[-1]["seconds"]}',flush=True)
  if not accepted:raise RuntimeError(f'{mode}/{stage} failed; inspect {log}')
  return txt
 for mode in ['rtl']+(['timing'] if args.timing else []):
  d=work/mode;d.mkdir()
  files=['tb/tb_board_xsim.sv','tb/i2c_slave_model.sv']
  if mode=='rtl':files+=['rtl/i2c_master.v','rtl/i2c_master_sva.sv','fpga/basys3_top.v','fpga/debounce.v']
  for rel in files:
   src=IP/rel;shutil.copyfile(src,d/src.name);sources[rel]=sha(src)
  if mode=='timing':
   for name in ['basys3_top_timesim.v','basys3_top_timesim.sdf']:
    src=E/('X009-'+name);assert sha(src)==old['artifacts'][src.name]['sha256'];shutil.copyfile(src,d/name);sources[src.name]=sha(src)
  defines=['-d','I2C_ASSERT'] if mode=='rtl' else []
  verilog=[Path(f).name for f in files]
  if mode=='timing':verilog+=['basys3_top_timesim.v']
  run(mode,'xvlog',['--sv',*defines,*verilog],d)
  elab=['--debug','typical','--relax','--mt','2','-s','board_'+mode,'work.tb_board_xsim']
  if mode=='timing':elab+=['work.glbl','-L','simprims_ver','-L','unisims_ver','-L','secureip','--maxdelay']
  run(mode,'xelab',elab,d)
  (d/'run.tcl').write_text('open_vcd board.vcd\n'+''.join('log_vcd /tb_board_xsim/'+n+'\nlog_wave /tb_board_xsim/'+n+'\n' for n in ['btnC','btnU','sw','led','scl','sda','scenario'])+'run all\nclose_vcd\nquit\n',encoding='ascii')
  txt=run(mode,'xsim',['board_'+mode,'--tclbatch','run.tcl','--wdb','board.wdb'],d,args.timeout)
  assert re.search(r'^BOARD_XSIM_PASSED\s*$',txt,re.M),txt[-3000:]
  assert not re.search(r'^ERROR:|BOARD_XSIM_FAILED|BOARD_XSIM_TIMEOUT',txt,re.M)
  if mode=='rtl':assert re.search(r'^SVA:\s+0 violations\s*$',txt,re.M),'Missing zero-SVA result'
  for n in ['board.vcd','board.wdb']:
   assert (d/n).stat().st_size>0;shutil.copyfile(d/n,E/f'{prefix}-{mode}-{n}')
  # A read-only WDB GUI launcher is created after the batch succeeds.
  print(mode+' BOARD_XSIM_PASSED',flush=True)
 for rel,expected in sources.items():
  if '/' in rel:assert sha(IP/rel)==expected,'Source changed during XSim: '+rel
 result=dict(result=args.task_id+'_XSIM_PASSED',prefix=prefix,modes=['rtl']+(['timing'] if args.timing else []),work=str(work),sources=sources,runs=records,rtl_sha256=old['rtl_sha256'],debounce_cycles=1000000,clock_ns=10)
 (E/f'{prefix}-summary.json').write_text(json.dumps(result,indent=2),encoding='utf-8')
 (E/'xsim-latest.json').write_text(json.dumps({'summary':prefix+'-summary.json'},indent=2),encoding='utf-8')
 print(json.dumps(dict(result=result['result'],work=str(work))),flush=True)
if __name__=='__main__':main()
