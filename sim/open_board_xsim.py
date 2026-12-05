"""Open the latest successful RTL board simulation in the XSim GUI, paused after B1.

Set VIVADO_BIN to the Vivado 2023.2 bin folder if it is not C:/Xilinx/Vivado/2023.2/bin.
Windows only (calls the Vivado .bat launchers through cmd.exe).
"""
from pathlib import Path
import argparse,json,os,subprocess
IP=Path(__file__).resolve().parents[1];E=IP/'evidence';BIN=Path(os.environ.get('VIVADO_BIN','C:/Xilinx/Vivado/2023.2/bin'))
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--replay',action='store_true',help='Open recorded WDB instead of an active simulation');args=ap.parse_args()
 pointer=json.loads((E/'xsim-latest.json').read_text(encoding='utf-8'))
 summary=json.loads((E/pointer['summary']).read_text(encoding='utf-8'));assert summary['result'].endswith('_XSIM_PASSED')
 d=Path(summary['work'])/'rtl';assert (d/'board.wdb').is_file()
 script=d/('gui-replay.tcl' if args.replay else 'gui-live.tcl')
 if args.replay:
  tcl='open_wave_database {'+str(d/'board.wdb').replace('\\','/')+'}\n'
 else:tcl=''
 tcl+='create_wave_config board_demo\n'
 for n in ['scenario','sw','btnC','btnU','led','scl','sda']:
  tcl+='add_wave -radix '+('hex' if n in ['scenario','sw','led'] else 'bin')+' /tb_board_xsim/'+n+'\n'
  if not args.replay:tcl+='log_wave /tb_board_xsim/'+n+'\n'
 if not args.replay:tcl+='run 12 ms\n'
 tcl+='save_wave_config {'+str(d/'board-demo.wcfg').replace('\\','/')+'}\n'
 script.write_text(tcl,encoding='ascii')
 if args.replay:cmd=['cmd.exe','/d','/c',str(BIN/'vivado.bat'),'-mode','gui','-source',script.name,'-log','replay-view.log','-journal','replay-view.jou']
 else:cmd=['cmd.exe','/d','/c',str(BIN/'xsim.bat'),'board_rtl','--gui','--tclbatch',script.name,'--wdb','interactive.wdb']
 with (d/'gui-launch.log').open('wb') as log:
  proc=subprocess.Popen(cmd,cwd=d,stdout=log,stderr=subprocess.STDOUT,creationflags=subprocess.CREATE_NO_WINDOW)
 result={'work':str(d),'mode':'replay' if args.replay else 'active RTL simulation','command':cmd,'pid':proc.pid,'initial_pause_ms':None if args.replay else 12}
 (E/'xsim-last-gui.json').write_text(json.dumps(result,indent=2),encoding='utf-8');print(json.dumps(result))
if __name__=='__main__':main()
