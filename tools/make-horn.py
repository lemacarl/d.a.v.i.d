#!/usr/bin/env python3
"""Makes audio/effects/horn.ogg: a ram's horn, two notes, all synthesised here (no samples).
Run: python3 tools/make-horn.py   (needs numpy and ffmpeg)"""
import subprocess
import numpy as np

RATE = 44100


def note(start_hz, hz, sec):
    n = int(sec * RATE)
    t = np.arange(n) / RATE
    f = hz + (start_hz - hz) * np.exp(-t * 16) + 2.2 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t - 0.3, 0, 1)
    phase = 2 * np.pi * np.cumsum(f) / RATE
    env = np.minimum(1, t / 0.07) * np.minimum(1, (sec - t) / 0.18)
    out = np.zeros(n)
    for k in range(1, 15):
        # The higher overtones come in as the breath grows.
        out += np.sin(k * phase + 0.4 * k) * np.exp(-0.32 * abs(k - 3)) * env ** (1 + 0.12 * k)
    breath = np.convolve(np.random.default_rng(1).normal(size=n), np.ones(12) / 12, "same")
    return np.tanh(0.5 * out) + 0.05 * breath * env


sound = np.zeros(int(2.6 * RATE))
for at, piece in [(0.0, note(180, 233, 0.5)), (0.46, note(225, 349, 1.5))]:
    i = int(at * RATE)
    sound[i:i + len(piece)] += piece
for delay, gain in [(0.13, 0.28), (0.29, 0.16), (0.47, 0.09)]:  # the hills answer
    d = int(delay * RATE)
    sound[d:] += gain * sound[:-d]
sound *= 0.7 / np.abs(sound).max()
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                "-c:a", "libvorbis", "-q:a", "5", "audio/effects/horn.ogg"], input=sound.astype("<f4").tobytes(), check=True)
