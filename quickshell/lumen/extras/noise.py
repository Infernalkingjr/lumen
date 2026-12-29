#!/usr/bin/python3 -I
"""Makes the sounds of the noise mixer: noise.py FOLDER. Everything is made here from random numbers, nothing is a recording.
Each is 24 seconds that go on without a seam, about 1.5 MB. What's there already stays."""
import array, math, os, random, sys, wave

RATE, LONG, SEAM = 32000, 24, 2


def low(x, hz):
    """Only what's below hz."""
    k = 1 - math.exp(-2 * math.pi * hz / RATE); y = 0.0; out = []
    for v in x:
        y += k * (v - y); out.append(y)
    return out


def high(x, hz):
    return [a - b for a, b in zip(x, low(x, hz))]


def white(n):
    r = random.random
    return [r() * 2 - 1 for _ in range(n)]


def swell(n, parts):
    """A slow line between 0 and 1. The parts fit in the loop a whole number of times, so it's the same at both ends."""
    out = []
    for i in range(n):
        t = i / (LONG * RATE) * 2 * math.pi
        out.append(sum(a * math.sin(k * t + p) for k, a, p in parts))
    a, b = min(out), max(out)
    return [(v - a) / (b - a) for v in out]


def rain(n):
    x = high(low(white(n), 7000), 500); body = low(white(n), 300)
    out = [a + b * 0.6 for a, b in zip(x, body)]
    for _ in range(LONG * 26):          # single drops
        at, f, loud = random.randrange(n - 900), random.uniform(1400, 4200), random.uniform(0.1, 0.5) ** 1.5
        for i in range(800):
            out[at + i] += loud * math.sin(2 * math.pi * f * i / RATE * (1 + i / 4000)) * math.exp(-i / 130)
    return out


def waves(n):
    s = swell(n, [(3, 1, 0), (5, 0.35, 2)]); deep, foam = low(low(white(n), 420), 420), high(low(white(n), 5000), 900)
    return [a * 3.2 * (0.25 + 0.75 * v) + b * 0.55 * v ** 3 for a, b, v in zip(deep, foam, s)]


def wind(n):
    s = swell(n, [(2, 1, 0), (5, 0.6, 1), (9, 0.35, 4)]); a, b = low(low(white(n), 260), 260), high(low(low(white(n), 900), 900), 350)
    return [x * 3 * (0.4 + 0.6 * v) + y * 1.6 * v ** 2 for x, y, v in zip(a, b, s)]


def fire(n):
    s = swell(n, [(4, 1, 0), (7, 0.7, 2), (13, 0.5, 1)]); out = [a * 2.6 * (0.6 + 0.4 * v) for a, v in zip(low(low(white(n), 180), 260), s)]
    for _ in range(LONG * 11):          # crackles, some of them close together
        at = random.randrange(n - 9000)
        for _ in range(random.choice((1, 1, 1, 3, 6))):
            loud, long, w = random.uniform(0.15, 1) ** 2, random.uniform(12, 70), white(400)
            for i in range(400):
                out[at + i] += loud * w[i] * math.exp(-i / long)
            at = min(at + random.randrange(300, 1500), n - 500)
    return out


def deep(n):
    return low(low(white(n), 90), 700)


def make(name, path):
    random.seed(name)
    n, seam = LONG * RATE, SEAM * RATE
    x = {"rain": rain, "waves": waves, "wind": wind, "fire": fire, "deep": deep}[name](n + seam)
    # the end fades into the start, so there's no click when it goes round
    for i in range(seam):
        f = i / seam; x[i] = x[i] * math.sqrt(f) + x[n + i] * math.sqrt(1 - f)
    x = x[:n]
    # equally loud, by how loud it is on the whole and not by its loudest click
    k = 0.11 / math.sqrt(sum(v * v for v in x) / n)
    d = array.array("h", (int(max(-1, min(1, math.tanh(v * k * 1.2))) * 32000) for v in x))
    with wave.open(path + ".new", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(d.tobytes())
    os.replace(path + ".new", path)


os.makedirs(sys.argv[1], exist_ok=True)
for name in ("rain", "waves", "wind", "fire", "deep"):
    path = os.path.join(sys.argv[1], name + ".wav")
    if not os.path.exists(path):
        make(name, path)
    print(name, flush=True)
