"""Render actual DisplayText emitted by the standalone scripts, with sample data."""

import re
import sys
from pathlib import Path

from PIL import Image, ImageDraw
from simulator import ROOT, render

# External Adafruit GFX classic 5x7 font, see docs/developpement.md.
source = Path(sys.argv[1]).read_text().split("PROGMEM = {", 1)[1].split("};", 1)[0]
font = [
    int(c, 16) for c in re.findall(r"0x([\da-fA-F]{2})", re.sub(r"//.*", "", source))
]
assert len(font) >= 128 * 5
colors = {
    0: "#000000",
    1: "#ffffff",
    2: "#ff2929",
    3: "#18ff49",
    4: "#1746ec",
    5: "#00f5ff",
    7: "#ffed00",
    14: "#c3c6c9",
    15: "#666b75",
    16: "#ffa100",
}


class Screen:
    def __init__(self):
        self.fg = colors[1]
        self.bg = colors[0]
        self.x = 0
        self.y = 0
        self.size = 1
        self.im = Image.new("RGB", (320, 170))
        self.d = ImageDraw.Draw(self.im)

    def paint(self, text):
        x, y, s = self.x, self.y, self.size
        assert (
            x >= 0 and x + len(text) * 6 * s <= 320 and 0 <= y and y + 8 * s <= 170
        ), (x, y, s, text)
        for char in text:
            self.d.rectangle((x, y, x + 6 * s - 1, y + 8 * s - 1), fill=self.bg)
            for col in range(5):
                code = font[ord(char) * 5 + col]
                for row in range(8):
                    if code & (1 << row):
                        self.d.rectangle(
                            (
                                x + col * s,
                                y + row * s,
                                x + (col + 1) * s - 1,
                                y + (row + 1) * s - 1,
                            ),
                            fill=self.fg,
                        )
            x += 6 * s
        self.x = x

    def command(self, line):
        for token in re.findall(r"\[[^]]*\]|[^\[\]]+", line):
            if token[0] != "[":
                self.paint(token)
                continue
            ops = token[1:-1]
            while ops:
                m = re.match(r"(Ci|Bi|[xzysfURKLhv])(\d+(?::\d+)*)?", ops)
                assert m, (ops, token)
                ops = ops[m.end() :]
                op = m[1]
                a, b, c = ([int(i) for i in m[2].split(":")] if m[2] else []) + [0] * (
                    3 - len(m[2].split(":")) if m[2] else 3
                )
                x, y = self.x, self.y
                if op == "Ci":
                    self.fg = colors[a]
                elif op == "Bi":
                    self.bg = colors[a]
                elif op == "x":
                    self.x = a
                elif op == "y":
                    self.y = a
                elif op == "s":
                    self.size = a
                elif op == "f":
                    assert a == 0
                elif op == "z":
                    self.d.rectangle((0, 0, 319, 169), fill=self.bg)
                    self.x = self.y = 0
                elif op in ["U", "R"]:
                    assert x + a <= 320 and y + b <= 170 and a > 0 and b > 0, (
                        op,
                        x,
                        y,
                        a,
                        b,
                    )
                    self.d.rounded_rectangle(
                        (x, y, x + a - 1, y + b - 1), radius=c, fill=self.fg
                    )
                elif op == "K":
                    assert 0 <= x - a and x + a < 320 and 0 <= y - a and y + a < 170
                    self.d.ellipse((x - a, y - a, x + a, y + a), fill=self.fg)
                elif op in ["h", "v", "L"]:
                    u, v = {"h": (x + a - 1, y), "v": (x, y + a - 1), "L": (a, b)}[op]
                    assert 0 <= u < 320 and 0 <= v < 170
                    self.d.line((x, y, u, v), fill=self.fg)


names = [
    "accueil",
    "puissance",
    "installation",
    "historique",
    "tempo",
    "budget",
    "diagnostic",
    "tarifs",
    "talon",
    "tension",
    "decalage",
]
assets = ROOT / "docs/images"
assets.mkdir(exist_ok=True, parents=True)
baseline = {}
for mode in ("local", "mqtt"):
    out = render(mode)
    frames = {}
    length = 0
    curve = out.split("FRAME 2\n")[1].split("FRAME 3\n")[0]
    assert len(re.findall(r"L[0-9]+:", curve)) == 287 and "24H" in curve
    assert "TIC ABSENTE" not in out and "ATTENTE INDEX" not in out
    for s in out.splitlines():
        if s.startswith("FRAME "):
            key = int(s.split()[1])
            screen = Screen()
            frames[key] = screen
        elif s.startswith("DisplayText "):
            assert len(s.encode()) < 240 and s.count("[") == s.count("]"), s
            length = max(length, len(s.encode()))
            screen.command(s[12:])
    assert len(frames) == 21 and all(pic.im.getbbox() for pic in frames.values())
    print(mode, len(frames), "frames, max bytes", length)
    for i, name in enumerate(names, 1):
        if mode == "local":
            baseline[i] = frames[i].im.tobytes()
        if mode == "mqtt" and i != 7:
            assert baseline[i] == frames[i].im.tobytes(), name
            continue
        target = assets / (
            f"{i:02}-{name}" + ("-mqtt" if mode == "mqtt" else "") + ".png"
        )
        img = frames[i].im.resize((640, 340), Image.Resampling.NEAREST)
        if "--check" in sys.argv:
            assert Image.open(target).convert("RGB").tobytes() == img.tobytes(), target
        else:
            img.save(target, optimize=True)
