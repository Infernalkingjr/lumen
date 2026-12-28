"""Listens to one audio file and prints what it found as JSON.

    python3 hum_analyse.py FILE [beats]

Hum runs this as a program of its own, at low priority, so the window and the
music never wait for it. It needs ffmpeg, which gst-libav brings along.
"""
import array
import json
import math
import re
import subprocess
import sys

RATE = 12000
HOP = 60  # samples: 5 ms
FRAME = HOP / RATE
SILENT = 10 ** (-50 / 20) * 32768
WINDOW = 40.0  # seconds at each end that are searched for a beat
SLOWEST, FASTEST = 0.86, 0.33  # seconds a beat can last: 70 to 180 a minute


def listen(path, beats):
    """(what ffmpeg said about loudness, the sound in three bands or nothing)"""
    command = ["ffmpeg", "-nostdin", "-hide_banner", "-threads", "1", "-i", path]
    if beats:
        command += [
            "-filter_complex",
            "[0:a:0]asplit=2[loud][mono];[loud]ebur128=peak=sample:framelog=quiet[l];"
            f"[mono]aresample={RATE},aformat=channel_layouts=mono,asplit=3[a][b][c];"
            "[a]lowpass=150[low];[b]highpass=150,lowpass=2000[mid];[c]highpass=2000[high];"
            "[low][mid][high]join=inputs=3:channel_layout=2.1[bands]",
            "-map", "[l]", "-f", "null", "-",
            "-map", "[bands]", "-f", "s16le", "pipe:1",
        ]
    else:
        command += ["-map", "0:a:0", "-af", "ebur128=peak=sample:framelog=quiet", "-f", "null", "-"]
    result = subprocess.run(command, capture_output=True, timeout=300)
    samples = array.array("h")
    samples.frombytes(result.stdout[:len(result.stdout) // 6 * 6])
    return result.stderr.decode(errors="replace"), samples


def loudness(said):
    """(loudness in LUFS, highest peak in dB), or None for silence and failures."""
    summary = said.rpartition("Summary:")[2]
    loud = re.search(r"I:\s+(-?[\d.]+) LUFS", summary)
    peak = re.search(r"Peak:\s+(-?[\d.]+|-inf) dBFS", summary)
    if not loud or not peak or float(loud[1]) < -60:
        return None
    return float(loud[1]), float(peak[1])


def energies(samples):
    """The power of each band in every 5 ms."""
    bands = []
    for band in range(3):
        one = samples[band::3]
        bands.append([
            math.sumprod(piece, piece) / HOP
            for piece in (one[i:i + HOP] for i in range(0, len(one) - HOP + 1, HOP))
        ])
    return bands


def onsets(bands, start, end):
    """How much louder each moment is than the one before, bass counting most."""
    total = [0.0] * (end - start)
    for band, weight in zip(bands, (1.5, 1.0, 0.7)):
        piece = band[start:end]
        scale = 20 / (sum(piece) / len(piece) + 1)
        height = [math.log1p(e * scale) for e in piece]
        for i in range(2, len(height)):
            rise = height[i] - height[i - 2]
            if rise > 0:
                total[i] += weight * rise
    smooth = [0.0] * len(total)
    for i in range(1, len(total) - 1):
        smooth[i] = (total[i - 1] + 2 * total[i] + total[i + 1]) / 4
    return smooth


def find_beat(onset):
    """(seconds between beats, seconds to the first one) when the beat is steady
    enough to mix by, else None."""
    n = len(onset)
    if n * FRAME < 15:
        return None
    mean = sum(onset) / n
    if mean <= 0:
        return None
    flat = [v - mean for v in onset]
    low, high = int(FASTEST / FRAME), int(SLOWEST / FRAME)
    alike = {
        lag: math.sumprod(flat[:n - lag], flat[lag:]) / (n - lag)
        for lag in range(low, min(high * 4, n // 2) + 1)
    }

    def score(lag):
        tempo = math.log2(lag * FRAME / 0.5)
        around = (max(alike.get(lag * k + d, 0) for d in range(-k, k + 1)) for k in (2, 3, 4))
        return (alike[lag] + sum(around)) * math.exp(-tempo * tempo / 2)

    lag = max(range(low, high + 1), key=score)
    if alike[lag] <= 0.1 * math.sumprod(flat, flat) / n:
        return None
    period = float(lag)

    def strength(phase, period):
        return sum(onset[int(phase + k * period)] for k in range(int((n - 1 - phase) / period)))

    # A first guess from the busiest ten seconds, then every beat has its say.
    phase = max(range(int(period)), key=lambda p: strength(p, period) if n * FRAME < 12 else
                sum(onset[int(p + k * period)] for k in range(int(10 / FRAME / period))))
    phase = float(phase)
    count, hits = 0, []
    for reach in (12, 24, 200):  # beats
        hits, count = [], 0
        slack = max(4, int(period * 0.1))
        for k in range(reach):
            middle = phase + k * period
            if middle + slack >= n:
                break
            count += 1
            first = max(0, int(middle) - slack)
            spot = max(range(first, int(middle) + slack + 1), key=onset.__getitem__)
            if onset[spot] > 1.5 * mean:
                hits.append((k, float(spot)))
        if len(hits) < 8:
            return None
        period, phase = line(hits)
        off = sorted(abs(phase + k * period - spot) for k, spot in hits)
        near = off[int(len(off) * 0.8)] + 1
        period, phase = line([h for h in hits if abs(phase + h[0] * period - h[1]) <= near])
    close = [h for h in hits if abs(phase + h[0] * period - h[1]) * FRAME <= 0.02]
    on = sum(onset[min(n - 1, int(phase + k * period + 0.5))] for k in range(count)) / count
    if count < 20 or len(close) < 0.75 * count or on < 3 * mean:
        return None
    if not low <= period <= high:
        return None
    return period * FRAME, (phase % period) * FRAME


def line(points):
    """The straight line through (beat number, frame): (frames per beat, offset)."""
    n = len(points)
    mk, ms = sum(k for k, _ in points) / n, sum(s for _, s in points) / n
    wide = sum((k - mk) ** 2 for k, _ in points) or 1
    slope = sum((k - mk) * (s - ms) for k, s in points) / wide
    return slope, ms - slope * mk


def analyse(path, beats=True):
    said, samples = listen(path, beats)
    found = loudness(said)
    result = {"loud": found and found[0], "peak": found and found[1]}
    if not beats or found is None:
        return result
    bands = energies(samples)
    whole = [sum(parts) for parts in zip(*bands)]
    heard = [i for i, power in enumerate(whole) if power > SILENT ** 2]
    if not heard:
        return result
    first, last = heard[0], heard[-1] + 1
    result.update(first=round(first * FRAME, 3), last=round(last * FRAME, 3))
    size = int(WINDOW / FRAME)
    for name, start, end in (
        ("head", first, min(last, first + size)), ("tail", max(first, last - size), last)
    ):
        beat = find_beat(onsets(bands, start, end)) if end - start > 100 else None
        # A beat as (seconds between beats, a moment in the song with one).
        result[name] = beat and [round(beat[0], 5), round(start * FRAME + beat[1], 4)]
    return result


if __name__ == "__main__":
    print(json.dumps(analyse(sys.argv[1], "beats" in sys.argv[2:])))
