#!/usr/bin/env python3
"""Makes the two menu sounds: a soft tick on moving, a small harp pluck on OK (no dependencies).

    python3 -I tools/make-menu-sounds.py [out_dir]
"""
import math
import struct
import sys
import wave
from pathlib import Path

RATE = 44100


def pluck(freq, seconds, decay, gain, start=0.0):
    """A string: a few harmonics, the high ones dying first."""
    out = [0.0] * int(start * RATE)
    for i in range(int(seconds * RATE)):
        t = i / RATE
        s = sum(math.sin(math.tau * freq * h * t) * math.exp(-t * decay * h) / h ** 1.6 for h in (1, 2, 3, 4))
        out.append(gain * s * min(1.0, t / 0.002) * min(1.0, (seconds - t) / 0.01))
    return out


def save(path, *layers):
    n = max(map(len, layers))
    mix = [sum(layer[i] for layer in layers if i < len(layer)) for i in range(n)]
    with wave.open(str(path), "wb") as w:
        w.setparams((1, 2, RATE, n, "NONE", ""))
        w.writeframes(b"".join(struct.pack("<h", round(max(-1.0, min(1.0, s)) * 32767)) for s in mix))


out = Path(sys.argv[1] if len(sys.argv) > 1 else "audio/effects")
save(out / "menu-move.wav", pluck(880.0, 0.09, 45.0, 0.16))
save(out / "menu-ok.wav", pluck(587.33, 0.5, 9.0, 0.24), pluck(880.0, 0.5, 9.0, 0.24, 0.07))
