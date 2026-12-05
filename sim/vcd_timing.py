"""Independent wire-level timing analysis from a tb_i2c_master VCD (usage: py sim/vcd_timing.py <file.vcd> ...).
Different algorithm from the TB monitor: no bit/byte decoding, global bounds.
- Segments: START (SDA 1->0 while SCL=1) .. STOP (SDA 0->1 while SCL=1) or next START.
- period: every pair of consecutive SCL rises inside one segment, INCLUDING across byte
  boundaries (TB monitor only measures within a byte). Stretch only lengthens.
- setup: SCL rise - last SDA change before it, for every rise in a segment.
- vd: for every SCL low phase in a segment, last SDA change in that phase - SCL fall,
  for ALL bits (master and slave), so it is a stronger bound than master-only tVD.
- high-change: SDA changes while SCL=1 must all be START/Sr/STOP.
"""
import sys, re
def parse(path):
    ids={}; scope=[]; ts=None; ev=[]; t=0
    with open(path) as f:
        hdr=True
        for line in f:
            if hdr:
                if line.startswith('$timescale'):
                    m=re.search(r'(\d+)\s*(s|ms|us|ns|ps|fs)', line+next(f)); ts=(int(m.group(1)), m.group(2))
                elif line.startswith('$scope'): scope.append(line.split()[2])
                elif line.startswith('$upscope'): scope.pop()
                elif line.startswith('$var'):
                    p=line.split(); 
                    if len(scope)==1 and p[4] in ('scl','sda'): ids[p[3]]=p[4]
                elif line.startswith('$enddefinitions'): hdr=False
                continue
            line=line.strip()
            if not line: continue
            if line[0]=='#': t=int(line[1:]); continue
            if line[0] in '01xzXZ' and line[1:] in ids: ev.append((t,ids[line[1:]],line[0]))
    mult={'s':1e9,'ms':1e6,'us':1e3,'ns':1,'ps':1e-3,'fs':1e-6}[ts[1]]*ts[0]
    return [(a*mult,b,c) for a,b,c in ev]
def analyze(path):
    ev=parse(path)
    v={'scl':'1','sda':'1'}
    seg=False; last_rise=None; last_fall=None; last_sda=None; low_last=None
    per=[]; per_xbyte_note=None; setup=[]; vd=[]; bad_high=[]; starts=stops=0; ambiguous=0
    i=0; n=len(ev)
    while i<n:
        t=ev[i][0]; grp=[]
        while i<n and ev[i][0]==t: grp.append(ev[i]); i+=1
        old=dict(v)
        for _,s,val in grp: v[s]=val
        scl_ch = old['scl']!=v['scl']; sda_ch = old['sda']!=v['sda']
        if scl_ch and sda_ch: ambiguous+=1
        if sda_ch and not scl_ch:
            if v['scl']=='1':
                if old['sda']=='1' and v['sda']=='0':
                    starts+=1; seg=True; last_rise=None
                elif old['sda']=='0' and v['sda']=='1':
                    stops+=1; seg=False; last_rise=None
                else: bad_high.append((t,old['sda'],v['sda']))
            else:
                if seg and last_fall is not None: low_last=t
            last_sda=t
        if sda_ch and scl_ch: last_sda=t
        if scl_ch and v['scl']=='1' and old['scl']=='0':
            if seg:
                if last_rise is not None: per.append((t-last_rise,t))
                if last_sda is not None: setup.append((t-last_sda,t))
                if last_fall is not None: vd.append(((low_last-last_fall) if low_last is not None else 0.0,t))
            last_rise=t if seg else None; low_last=None
        if scl_ch and v['scl']=='0' and old['scl']=='1':
            last_fall=t; low_last=None
    def mn(x): return min(x)[0] if x else None
    def mx(x): return max(x)[0] if x else None
    print(f'file={path}')
    print(f'events={len(ev)} START+Sr={starts} STOP={stops} same_timestamp_scl_sda_changes={ambiguous}')
    print(f'period_all_rises_in_segment min_ns={mn(per)} samples={len(per)} below_10000={sum(1 for a,_ in per if a<10000)}')
    print(f'setup_all_rises min_ns={mn(setup)} samples={len(setup)} below_250={sum(1 for a,_ in setup if a<250)}')
    print(f'vd_all_low_phases max_ns={mx(vd)} samples={len(vd)} above_3450={sum(1 for a,_ in vd if a>3450)}')
    print(f'sda_change_while_scl_high_not_start_stop={len(bad_high)}')
    for a,t in sorted(per)[:3]: print(f'  shortest period {a:.3f} ns at {t:.0f} ns')
    for a,t in sorted(vd,reverse=True)[:3]: print(f'  largest vd {a:.3f} ns at {t:.0f} ns')
if __name__=='__main__':
    for p in sys.argv[1:]: analyze(p)
