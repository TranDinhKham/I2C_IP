"""Reproducible I2C waveforms from VCD; uses the already-installed Pillow."""
import argparse
import bisect
import hashlib
import json
import os
import re
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

# Font cho hinh: bien moi truong I2C_FONT > Arial (Windows/macOS) > DejaVu (Linux)
# > font mac dinh cua Pillow. Truoc day chi chay duoc tren Windows.
FONT_CANDIDATES = [
    "C:/Windows/Fonts/arial.ttf",
    "/Library/Fonts/Arial.ttf",
    "/System/Library/Fonts/Supplemental/Arial.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    "/usr/share/fonts/TTF/DejaVuSans.ttf",
    "DejaVuSans.ttf",
    "arial.ttf",
]


def load_font(size):
    paths = ([os.environ["I2C_FONT"]] if os.environ.get("I2C_FONT") else []) + FONT_CANDIDATES
    for path in paths:
        try:
            return ImageFont.truetype(path, size)
        except OSError:
            continue
    try:
        return ImageFont.load_default(size=size)  # Pillow >= 10.1
    except TypeError:
        return ImageFont.load_default()


class VCD:
    def __init__(self, path):
        self.path = Path(path)
        self.signals = {}
        ids, scopes = {}, []
        self.scale_ms = None
        lines = self.path.read_text(encoding="utf-8-sig").splitlines()
        header = True
        tick = 0
        for index, line in enumerate(lines):
            line = line.strip()
            if header:
                fields = line.split()
                if line.startswith("$timescale"):
                    token = line.replace("$timescale", "").replace("$end", "").strip()
                    if not token:
                        token = lines[index + 1].strip()
                    match = re.fullmatch(r"(\d+)\s*(s|ms|us|ns|ps|fs)", token)
                    if not match:
                        raise ValueError("Unsupported VCD timescale: " + token)
                    self.scale_ms = int(match[1]) * {"s": 1e3, "ms": 1, "us": 1e-3, "ns": 1e-6, "ps": 1e-9, "fs": 1e-12}[match[2]]
                elif line.startswith("$scope"):
                    scopes.append(fields[2])
                elif line.startswith("$upscope"):
                    scopes.pop()
                elif line.startswith("$var"):
                    name = ".".join(scopes + [fields[4]])
                    values = ids.setdefault(fields[3], [])
                    self.signals[name] = (int(fields[2]), values)
                elif line.startswith("$enddefinitions"):
                    header = False
                continue
            if not line or line.startswith("$"):
                continue
            if line.startswith("#"):
                tick = int(line[1:])
                continue
            if line[0] in "bB":
                value, code = line[1:].split()
            elif line[0] in "01xXzZ":
                value, code = line[0], line[1:]
            else:
                continue
            if code in ids:
                ids[code].append((tick, value.lower()))
        if self.scale_ms is None:
            raise ValueError("Missing timescale")

    def signal(self, short):
        names = [key for key in self.signals if key == short or key.endswith("." + short)]
        if len(names) != 1:
            raise ValueError(f"Signal {short!r} is missing or ambiguous: {names}")
        return self.signals[names[0]]

    def at(self, name, tick):
        events = self.signal(name)[1]
        index = bisect.bisect_right(events, (tick, "~")) - 1
        value = events[index][1] if index >= 0 else "x"
        return None if "x" in value or "z" in value else int(value, 2)

    def transaction(self, case):
        config = {"T8": (0x54, 0, 1, 0x10, 8), "T9": (0x54, 1, 1, 0x10, 8), "T12": (0x3C, 0, 0, 0, 5)}[case]
        fields = ["slave_addr", "rw", "use_reg", "reg_addr", "nbytes"]
        candidates = [tick for tick, value in self.signal("start")[1] if value == "1" and tuple(self.at(name, tick) for name in fields) == config]
        if len(candidates) != 1:
            raise ValueError(f"Expected one {case} command, found {len(candidates)}")
        begin = candidates[0]
        end = next(tick for tick, value in self.signal("done")[1] if tick > begin and value == "1")
        return begin, end

    def decode(self, begin, end):
        times = sorted({tick for name in ("scl", "sda") for tick, _ in self.signal(name)[1] if begin <= tick <= end})
        old_scl, old_sda = self.at("scl", begin - 1), self.at("sda", begin - 1)
        active, bits, bit_times, markers, data = False, [], [], [], []
        for tick in times:
            scl, sda = self.at("scl", tick), self.at("sda", tick)
            if old_sda == 1 and sda == 0 and old_scl == scl == 1:
                markers.append({"kind": "Sr" if active else "START", "tick": tick})
                active, bits, bit_times = True, [], []
            elif old_sda == 0 and sda == 1 and old_scl == scl == 1:
                markers.append({"kind": "STOP", "tick": tick})
                active, bits, bit_times = False, [], []
            elif active and old_scl == 0 and scl == 1:
                if sda not in (0, 1):
                    raise ValueError("Unknown SDA on an SCL rising edge")
                bits.append(sda)
                bit_times.append(tick)
                if len(bits) == 9:
                    value = sum(bit << (7 - i) for i, bit in enumerate(bits[:8]))
                    data.append({"byte": value, "ack": bits[8], "start_tick": bit_times[0], "ack_tick": bit_times[-1]})
                    bits, bit_times = [], []
            old_scl, old_sda = scl, sda
        return data, markers


def plot(vcd, begin, end, names, title, output, data, markers, conclusion):
    width, height, left, right = 2400, 1320, 330, 2330
    image = Image.new("RGB", (width, height), "#f8fafc")
    draw = ImageDraw.Draw(image)
    fonts = {size: load_font(size) for size in (19, 23, 26, 31, 44)}
    ink, muted, blue, red = "#102638", "#506579", "#087c9b", "#bd3f38"
    x = lambda tick: left + (tick - begin) / (end - begin) * (right - left)
    draw.text((64, 38), title, font=fonts[44], fill=ink)
    draw.text((64, 101), f"Source: {vcd.path.name}  |  Absolute time (ms)  |  Ideal digital bus", font=fonts[26], fill=muted)
    row_top, row_height = 360, 108
    plot_bottom = row_top + len(names) * row_height
    for i in range(11):
        tick = begin + (end - begin) * i / 10
        xp = x(tick)
        draw.line((xp, row_top - 12, xp, plot_bottom), fill="#d9e2e9", width=1)
        draw.text((xp - 38, plot_bottom + 18), f"{tick * vcd.scale_ms:.3f}", font=fonts[23], fill=muted)
    for row, name in enumerate(names):
        top = row_top + row * row_height
        draw.text((38, top + 24), name, font=fonts[26], fill=ink)
        draw.line((left, top + 87, right, top + 87), fill="#e4ebf0", width=1)
        bits, events = vcd.signal(name)
        changes = [(begin, vcd.at(name, begin))] + [(tick, vcd.at(name, tick)) for tick, _ in events if begin < tick < end] + [(end, vcd.at(name, end))]
        if bits == 1:
            y = lambda value: top + (16 if value == 1 else 65 if value == 0 else 40)
            for (tick, value), (next_tick, next_value) in zip(changes, changes[1:]):
                draw.line((x(tick), y(value), x(next_tick), y(value)), fill=blue, width=3)
                draw.line((x(next_tick), y(value), x(next_tick), y(next_value)), fill=blue, width=3)
                if value == 1 and name in ("rdata_valid", "wdata_taken", "ack_err"):
                    draw.line((x(tick), top + 14, x(tick), top + 67), fill=red, width=3)
        else:
            for (tick, value), (next_tick, _) in zip(changes, changes[1:]):
                x0, x1 = x(tick), x(next_tick)
                draw.rectangle((x0, top + 16, x1, top + 65), outline=blue, width=2)
                if x1 - x0 > 40:
                    label = "x" if value is None else str(value) if name in ("dut.state", "eeprom.rd_cnt") else f"{value:02X}"
                    text_box = draw.textbbox((0, 0), label, font=fonts[23])
                    text_width = text_box[2] - text_box[0]
                    if text_width + 10 < x1 - x0:
                        draw.text(((x0 + x1 - text_width) / 2, top + 27), label, font=fonts[23], fill=ink)
    for index, item in enumerate(data):
        xp, xq = x(item["start_tick"]), x(item["ack_tick"])
        color = red if item["ack"] else blue
        draw.rounded_rectangle((xp - 4, 207, xq + 4, 274), radius=6, fill="#ffffff", outline=color, width=2)
        text = f"{item['byte']:02X} / {'N' if item['ack'] else 'A'}"
        tw = draw.textbbox((0, 0), text, font=fonts[23])[2]
        draw.text(((xp + xq - tw) / 2, 228), text, font=fonts[23], fill=color)
    for item in markers:
        xp = x(item["tick"])
        draw.line((xp, 295, xp, plot_bottom), fill="#c46b23", width=2)
        label = item["kind"]
        tw = draw.textbbox((0, 0), label, font=fonts[23])[2]
        draw.text((max(left, min(xp - tw / 2, right - tw)), 302), label, font=fonts[23], fill="#9b4e11")
    draw.text((64, 163), "Bus decoder: HEX byte / A = ACK (SDA=0), N = NACK (SDA=1), sampled on SCL rising edges", font=fonts[26], fill=ink)
    draw.text((64, 1182), conclusion, font=fonts[26], fill=ink)
    draw.text((64, 1230), "FSM: 0 IDLE  1 START  2 ADDR  3 ADDR_ACK  4 WRITE  5 WRITE_ACK  6 READ  7 READ_ACK  8 STOP  9 RESTART", font=fonts[23], fill=muted)
    draw.text((64, 1270), "Narrow handshake pulses are marked with vertical ticks; their width is below the overview scale. No analog rise-time model.", font=fonts[23], fill=muted)
    output.parent.mkdir(parents=True, exist_ok=True)
    image.save(output, dpi=(200, 200))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("vcd", type=Path)
    parser.add_argument("--case", choices=("T9", "T12"), default="T9")
    parser.add_argument("--start-ms", type=float)
    parser.add_argument("--end-ms", type=float)
    parser.add_argument("--signals", nargs="+")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--json", type=Path, required=True)
    args = parser.parse_args()
    vcd = VCD(args.vcd)
    command, done = vcd.transaction(args.case)
    data, markers = vcd.decode(command, done)
    margin = round(0.002 / vcd.scale_ms)
    begin = markers[0]["tick"] - margin if args.start_ms is None else round(args.start_ms / vcd.scale_ms)
    end = markers[-1]["tick"] + margin if args.end_ms is None else round(args.end_ms / vcd.scale_ms)
    if begin >= end:
        raise ValueError("Window start must precede end")
    if args.case == "T9":
        write_command, write_done = vcd.transaction("T8")
        written, _ = vcd.decode(write_command, write_done)
        expected = [0xA8, 0x10, 0xA9] + [item["byte"] for item in written[2:]]
        assert [item["byte"] for item in data] == expected and len(data) == 11, "T9 bus bytes differ from T8 write"
        assert [item["ack"] for item in data] == [0] * 10 + [1], "T9 ACK/NACK mismatch"
        assert [item["kind"] for item in markers] == ["START", "Sr", "STOP"], "T9 bus conditions mismatch"
        valid_ticks = [tick for tick, value in vcd.signal("rdata_valid")[1] if command <= tick <= done and value == "1"]
        assert [vcd.at("rdata", tick) for tick in valid_ticks] == expected[3:], "T9 output data mismatch"
        names = ["scl", "sda", "rdata", "rdata_valid", "dut.state", "eeprom.master_ack", "eeprom.rd_cnt"]
        conclusion = "Observed: repeated START, 8 matching data bytes, ACK on bytes 1-7, NACK on byte 8, then STOP."
        title = "T9 | 8-byte EEPROM read with repeated START"
    else:
        assert [item["byte"] for item in data] == [0x78, 0xA1, 0xA2, 0xA3], "T12 byte sequence mismatch"
        assert [item["ack"] for item in data] == [0, 0, 0, 1], "T12 slave NACK mismatch"
        assert [item["kind"] for item in markers] == ["START", "STOP"], "T12 bus conditions mismatch"
        names = ["scl", "sda", "wdata", "wdata_taken", "ack_err", "dut.state"]
        conclusion = "Observed: A1 ACK, A2 ACK, A3 NACK, then STOP; A4 and A5 are absent from the bus."
        title = "T12 | Slave NACK on the third write byte"
    plot(vcd, begin, end, args.signals or names, title, args.output, data, markers, conclusion)
    report = {"case": args.case, "source": str(args.vcd), "source_sha256": hashlib.sha256(args.vcd.read_bytes()).hexdigest(), "timescale_ms_per_tick": vcd.scale_ms, "command_ms": command * vcd.scale_ms, "done_ms": done * vcd.scale_ms, "window_ms": [begin * vcd.scale_ms, end * vcd.scale_ms], "bytes": data, "markers": markers, "conclusion": conclusion, "output": str(args.output)}
    args.json.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"case": args.case, "command_ms": report["command_ms"], "done_ms": report["done_ms"], "bytes": [f"{item['byte']:02X}/{'N' if item['ack'] else 'A'}" for item in data], "markers": [item["kind"] for item in markers], "output": str(args.output)}))


if __name__ == "__main__":
    main()
