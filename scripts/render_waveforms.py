"""Render the recorded XSim VCD into two GitHub-friendly SVG timing views."""
from pathlib import Path
from html import escape

ROOT = Path(__file__).resolve().parents[1]
VCD = ROOT / "docs/waveforms/rv32im_smoke.vcd"
OUT = ROOT / "docs/figures"


def read_vcd(path):
    names, events = {}, {}
    time = 0
    for line in path.read_text().splitlines():
        line = line.strip()
        if line.startswith("$var "):
            fields = line.split()
            names[fields[4]] = fields[3]
            events[fields[3]] = []
        elif line.startswith("#"):
            time = int(line[1:]) / 1000  # XSim capture uses 1 ps units
        elif line and line[0] in "01xz" and len(line) == 2:
            events[line[1]].append((time, line[0]))
        elif line.startswith("b"):
            value, key = line[1:].split()
            events[key].append((time, value))
    return {name: events[key] for name, key in names.items()}


def render(data, start, end, filename, title):
    signals = ["clk", "rst_n", "muldiv_busy", "md_start", "md_done",
               "md_wb_valid", "state", "pc_out", "instr_out"]
    left, right, top, row = 158, 1040, 84, 44
    height = top + len(signals) * row + 34
    x = lambda t: left + (t - start) * (right - left) / (end - start)
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="1060" height="{height}" viewBox="0 0 1060 {height}">',
             f'<rect width="1060" height="{height}" rx="12" fill="#0b1727"/>',
             f'<text x="20" y="30" fill="#e6f4ff" font-family="sans-serif" font-size="19" font-weight="bold">{escape(title)}</text>',
             '<text x="20" y="51" fill="#8faac4" font-family="sans-serif" font-size="12">Recorded XSim behavioral simulation · time in ns</text>']
    for i in range(9):
        t = start + (end - start) * i / 8
        px = x(t)
        parts.append(f'<path d="M{px:.1f} 76 V{height-20}" stroke="#263a50"/>')
        parts.append(f'<text x="{px:.1f}" y="71" text-anchor="middle" fill="#9bb2c9" font-family="monospace" font-size="11">{t:g}</text>')
    for i, name in enumerate(signals):
        y = top + i * row
        parts.append(f'<text x="14" y="{y+20}" fill="#d6e7f7" font-family="monospace" font-size="13">{name}</text>')
        ev = data[name]
        initial = "x"
        for t, value in ev:
            if t <= start:
                initial = value
        points = [(start, initial)] + [(t, v) for t, v in ev if start < t < end]
        points.append((end, points[-1][1]))
        if name in ("state", "pc_out", "instr_out"):
            for (a, value), (b, _) in zip(points, points[1:]):
                if b <= a:
                    continue
                x1, x2 = x(a), x(b)
                parts.append(f'<rect x="{x1:.1f}" y="{y+6}" width="{x2-x1:.1f}" height="25" fill="#12354a" stroke="#43c7dc" stroke-width="1"/>')
                label = value
                if all(c in "01" for c in value):
                    n = int(value, 2)
                    label = ({0: "IDLE", 1: "MUL_RUN", 2: "DIV_RUN", 3: "DIV_SIGN", 4: "DONE"}.get(n, str(n))
                             if name == "state" else f"{n:08X}")
                if x2 - x1 > len(label) * 7 + 8:
                    parts.append(f'<text x="{(x1+x2)/2:.1f}" y="{y+23}" text-anchor="middle" fill="#aeeaf2" font-family="monospace" font-size="11">{escape(label)}</text>')
        else:
            path = ""
            for (a, value), (b, _) in zip(points, points[1:]):
                level = y + (7 if value == "1" else 30)
                path += f' M{x(a):.1f},{level} H{x(b):.1f}'
                if b < end:
                    next_value = next(v for t, v in points if t == b)
                    path += f' V{y + (7 if next_value == "1" else 30)}'
            parts.append(f'<path d="{path}" stroke="#42e4b0" stroke-width="2" fill="none"/>')
    parts.append('</svg>')
    (OUT / filename).write_text("\n".join(parts), encoding="utf-8")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    data = read_vcd(VCD)
    render(data, 40, 200, "wave-multiply.svg", "Multiply and pipeline stall")
    render(data, 110, 490, "wave-divide.svg", "Iterative divide and writeback")
