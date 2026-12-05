"""Decode and plot existing board-level VCD without changing the simulation."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

spec = importlib.util.spec_from_file_location("ip_waveforms", Path(__file__).with_name("plot_vcd.py"))
reader = importlib.util.module_from_spec(spec)
spec.loader.exec_module(reader)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("vcd", type=Path)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--json", type=Path, required=True)
    args = parser.parse_args()
    vcd = reader.VCD(args.vcd)
    end = max(events[-1][0] for _, events in vcd.signals.values() if events)
    data, markers = vcd.decode(0, end)
    observed = [(item["byte"], item["ack"]) for item in data]
    assert observed == [(0xA0, 0), (0x5A, 0), (0xA1, 0), (0x5A, 1), (0xA2, 1)], observed
    assert [item["kind"] for item in markers] == ["START", "STOP"] * 3
    pulses = [tick for tick, value in vcd.signal("dut.start_pulse")[1] if value == "1"]
    assert len(pulses) == 3
    sw_values = [(tick, int(value, 2)) for tick, value in vcd.signal("sw")[1] if "x" not in value and "z" not in value and int(value, 2)]
    assert [value for _, value in sw_values] == [0x505A, 0xD05A, 0x5133]
    assert all(sw_values[i][0] < pulses[i] < markers[2*i]["tick"] for i in range(3))
    reset_ticks = [tick for tick, value in vcd.signal("btnU")[1] if tick > pulses[2] and value == "1"]
    assert len(reset_ticks) == 1
    led_events = [(tick, int(value, 2)) for tick, value in vcd.signal("led")[1] if "x" not in value and "z" not in value]
    assert any(value == 0x4000 and markers[1]["tick"] <= tick <= pulses[1] for tick, value in led_events)
    assert any(value == 0x405A and markers[3]["tick"] <= tick <= pulses[2] for tick, value in led_events)
    assert any(value & 0x8000 and pulses[2] <= tick < reset_ticks[0] for tick, value in led_events)
    assert vcd.at("led", end) == 0
    width, height, left, right = 2400, 1480, 300, 2330
    image = Image.new("RGB", (width, height), "#f8fafc")
    draw = ImageDraw.Draw(image)
    fonts = {size: ImageFont.truetype("C:/Windows/Fonts/arial.ttf", size) for size in (21, 24, 27, 42)}
    ink, muted, blue, red = "#102638", "#506579", "#087c9b", "#bd3f38"
    x = lambda tick: left + tick / end * (right-left)
    us = lambda tick: tick * vcd.scale_ms * 1000
    draw.text((55, 32), "Board-level simulation | B1 write, B2 read, B3 address NACK, B4 reset", font=fonts[42], fill=ink)
    draw.text((55, 94), f"Source: {args.vcd.name} | Absolute time in microseconds | 3 start pulses and 3 bus transactions", font=fonts[27], fill=muted)
    labels = ["B1: SW=505A, write 5A", "B2: SW=D05A, read 5A", "B3: SW=5133, no target at 51"]
    for label, ((tick, _), stop) in zip(labels, zip(sw_values, [sw_values[1][0], sw_values[2][0], reset_ticks[0]])):
        xp, xq = x(tick), x(stop)
        draw.rectangle((xp, 150, xq, 193), outline="#b8c8d4", fill="#edf4f8", width=2)
        tw = draw.textbbox((0,0), label, font=fonts[24])[2]
        draw.text(((xp+xq-tw)/2, 158), label, font=fonts[24], fill=ink)
    for item in data:
        xp, xq = x(item["start_tick"]), x(item["ack_tick"])
        color = red if item["ack"] else blue
        draw.rounded_rectangle((xp-3, 213, xq+3, 268), radius=5, outline=color, width=2, fill="white")
        label = f"{item['byte']:02X} / {'NACK' if item['ack'] else 'ACK'}"
        tw = draw.textbbox((0,0),label,font=fonts[24])[2]
        draw.text(((xp+xq-tw)/2, 228),label,font=fonts[24],fill=color)
    names = ["btnC", "btnU", "sw", "dut.start_pulse", "scl", "sda", "led", "led[15]"]
    top0, row_h = 350, 108
    bottom = top0 + len(names)*row_h
    for i in range(11):
        tick = end*i/10
        xp = x(tick)
        draw.line((xp,top0-8,xp,bottom),fill="#d9e2e9")
        draw.text((xp-34,bottom+15),f"{us(tick):.1f}",font=fonts[24],fill=muted)
    for row,name in enumerate(names):
        top=top0+row*row_h
        draw.text((35,top+24),name,font=fonts[27],fill=ink)
        source_name="led" if name=="led[15]" else name
        bits,events=vcd.signal(source_name)
        if name=="led[15]": bits=1
        def sample(tick):
            value=vcd.at(source_name,tick)
            return None if value is None else (value >> 15) & 1 if name=="led[15]" else value
        changes=[(0,sample(0))]+[(tick,sample(tick)) for tick,_ in events if 0<tick<end]+[(end,sample(end))]
        for (tick,value),(next_tick,next_value) in zip(changes,changes[1:]):
            xp,xq=x(tick),x(next_tick)
            if bits==1:
                y=lambda val: top+(16 if val==1 else 65 if val==0 else 40)
                draw.line((xp,y(value),xq,y(value)),fill=blue,width=3)
                draw.line((xq,y(value),xq,y(next_value)),fill=blue,width=3)
                if value==1 and name=="dut.start_pulse": draw.line((xp,top+14,xp,top+67),fill=red,width=3)
            else:
                draw.rectangle((xp,top+16,xq,top+65),outline=blue,width=2)
                label="X" if value is None else f"{value:04X}"
                tw=draw.textbbox((0,0),label,font=fonts[24])[2]
                if xq-xp>tw+14: draw.text(((xp+xq-tw)/2,top+27),label,font=fonts[24],fill=ink)
        draw.line((left,top+87,right,top+87),fill="#e4ebf0")
    for item in markers:
        xp=x(item["tick"])
        y=284 if item["kind"]=="START" else 316
        draw.line((xp,y-4,xp,bottom),fill="#c46b23",width=2)
        label=item["kind"]
        tw=draw.textbbox((0,0),label,font=fonts[21])[2]
        draw.text((max(left,min(xp-tw/2,right-tw)),y),label,font=fonts[21],fill="#9b4e11")
    reset_x=x(reset_ticks[0])
    draw.line((reset_x,top0-5,reset_x,bottom),fill=red,width=2)
    draw.text((right-210,1328),"B4 reset -> LED=0000",font=fonts[21],fill=red)
    draw.text((55,1290),"Bus: A0/ACK, 5A/ACK | A1/ACK, 5A/NACK | A2/NACK. A read-ending NACK is normal; address NACK sets LED15.",font=fonts[24],fill=ink)
    draw.text((55,1368),"LED[15]=ack_err, LED[14]=done flag, LED[13]=busy, LED[7:0]=read byte. Red ticks preserve one-clock start pulses at this scale.",font=fonts[24],fill=muted)
    draw.text((55,1413),"Digital simulation only: DB_CNT=200; no analog pull-up/rise-time model. This figure uses an existing PASS VCD, not a new test run.",font=fonts[24],fill=muted)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    image.save(args.output,dpi=(200,200))
    report={"source":str(args.vcd),"source_sha256":hashlib.sha256(args.vcd.read_bytes()).hexdigest(),"end_us":us(end),"start_pulses_us":[us(tick) for tick in pulses],"sw_changes":[{"time_us":us(tick),"value_hex":f"{value:04X}"} for tick,value in sw_values],"bytes":[{"value_hex":f"{item['byte']:02X}","ack":item["ack"],"ack_us":us(item["ack_tick"])} for item in data],"markers":[{"kind":item["kind"],"time_us":us(item["tick"])} for item in markers],"b4_reset_us":us(reset_ticks[0]),"led_final_hex":f"{vcd.at('led',end):04X}","checks":"3 start pulses; expected 5 byte/ACK groups; 3 START/STOP pairs; B1 LED4000, B2 LED405A, B3 LED15 asserted, B4 clears LED"}
    args.json.write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(report,indent=2))


if __name__ == "__main__":
    main()
