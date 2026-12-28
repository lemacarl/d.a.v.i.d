#!/usr/bin/env python3
"""Writes the game's music: every track below is composed here as notes, played by FluidSynth
with the FluidR3 GM soundfont (MIT) and saved as a seamless loop in audio/music/<name>.ogg.

    sudo apt-get install fluidsynth fluid-soundfont-gm ffmpeg
    python3 tools/make-music.py            # all tracks
    python3 tools/make-music.py road night # only these

A track is played twice and only the second pass is kept, so the ringing end of the music is
already under its first bar and the loop has no gap or click. Which stage plays which track is in
data/audio.json. David's theme (5-1-2-3: D G A B in G major) returns in the title, crowned,
rescue, wilderness and lament tracks.

Note text: "D5 1.5, R .5, E5 1" = note, length in beats; R is a rest; "D4+A4 2" is two notes.
"""
import random
import re
import struct
import subprocess
import sys
import tempfile
from array import array
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "audio" / "music"
SOUNDFONT = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
RATE = 44100
PPQ = 480
QUALITY = "2"

HARP, FLUTE, RECORDER, PANFLUTE, GUITAR, DULCIMER = 46, 73, 74, 75, 24, 15
OBOE, COR, CLARINET, BASSOON, SHAWM = 68, 69, 71, 70, 111
STRINGS, SLOWSTR, TREMOLO, PIZZ, CELLO, BASS = 48, 49, 44, 45, 42, 43
CHOIR, OOH, HORN, BRASS, TRUMPET, TROMBONE = 52, 53, 60, 61, 56, 57
TIMPANI, TAIKO, MARIMBA, VIBES, CELESTA = 47, 116, 12, 11, 8
# General MIDI percussion keys
KICK, STICK, CLAP, LOWTOM, TAMB, BONGO_H, BONGO_L = 36, 37, 39, 41, 54, 60, 61
CONGA_M, CONGA_H, CONGA_L, SHAKER, TRIANGLE = 62, 63, 64, 70, 81

STEP = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
KINDS = {"": (0, 4, 7), "m": (0, 3, 7), "5": (0, 7), "sus": (0, 5, 7), "7": (0, 4, 7, 10),
         "m7": (0, 3, 7, 10), "maj7": (0, 4, 7, 11), "dim": (0, 3, 6), "add9": (0, 4, 7, 14)}


def pitch(name):
    m = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name)
    if not m:
        raise ValueError("bad note: " + name)
    return STEP[m[1]] + {"#": 1, "b": -1, "": 0}[m[2]] + 12 * (int(m[3]) + 1)


def chord_classes(name):
    """'Am7/G' -> (bass pitch class, [pitch classes])."""
    body, _, bass = name.partition("/")
    m = re.fullmatch(r"([A-G][#b]?)(.*)", body)
    root = pitch(m[1] + "4") % 12
    return (pitch(bass + "4") % 12 if bass else root), [(root + i) % 12 for i in KINDS[m[2]]]


class Track:
    def __init__(self, name, bpm, meter, chords, lufs=-17.5, room=0.75, wet=0.55):
        self.name, self.bpm, self.meter, self.lufs = name, bpm, meter, lufs
        self.room, self.wet = room, wet
        self.chords = chords.replace("|", " ").split()
        self.bars = len(self.chords)
        self.beats = self.bars * meter
        self.notes = []   # beat, length, key, velocity, channel
        self.setup = {}   # channel -> (program, volume, pan)
        self.melody = []  # melody notes, for the clash check
        self.channels = {}
        self.rng = random.Random(name)

    def ch(self, program, vol=100, pan=64):
        key = (program, vol, pan)
        if key not in self.channels:
            n = len(self.channels)
            n += 1 if n >= 9 else 0
            assert n < 16, self.name + ": too many instruments"
            self.channels[key] = n
            self.setup[n] = key
        return self.channels[key]

    def add(self, beat, length, key, vel, ch, loose=0.012):
        if ch != 9 and not 20 <= key <= 100:
            raise ValueError("%s: key %d out of range" % (self.name, key))
        beat += self.rng.uniform(0.0, loose) * self.bpm / 60.0
        vel = max(1, min(127, int(vel + self.rng.uniform(-5, 5))))
        self.notes.append((beat, length, key, vel, ch))

    def tones(self, bar, low, count):
        """`count` chord tones going up from `low` (a note name)."""
        _, classes = chord_classes(self.chords[bar])
        out, k = [], pitch(low)
        while len(out) < count:
            if k % 12 in classes:
                out.append(k)
            k += 1
        return out

    def bass_key(self, bar, low):
        want, _ = chord_classes(self.chords[bar])
        k = pitch(low)
        while k % 12 != want:
            k += 1
        return k

    # --- parts; `bars` is a range of bar numbers ---

    def tune(self, bar, text, program, vel=85, vol=100, pan=64, shift=0, legato=0.96, check=True):
        ch, beat, start = self.ch(program, vol, pan), 0.0, bar * self.meter
        for item in text.replace("|", ",").split(","):
            item = item.split()
            if not item:
                continue
            length = float(item[1])
            if item[0] != "R":
                for n in item[0].split("+"):
                    k = pitch(n) + shift
                    accent = 6 if beat % self.meter == 0 else 0
                    self.add(start + beat, length * legato, k, vel + accent, ch)
                    if check:
                        self.melody.append((start + beat, length, k))
            beat += length
        if abs(beat % self.meter) > 1e-6:
            raise ValueError("%s bar %d: tune is %.2f beats" % (self.name, bar, beat))
        if start + beat > self.beats:
            raise ValueError("%s bar %d: tune runs past the end" % (self.name, bar))

    def arp(self, bars, pattern, program, low, vel=62, vol=90, pan=64, ring=2.0, step=0.5):
        """One chord tone number per step; None rests."""
        ch = self.ch(program, vol, pan)
        for bar in bars:
            t = self.tones(bar, low, max(p for p in pattern if p is not None) + 1)
            for i in range(int(self.meter / step)):
                p = pattern[i % len(pattern)]
                if p is not None:
                    self.add(bar * self.meter + i * step, ring, t[p], vel + (7 if i == 0 else 0), ch)

    def pad(self, bars, program, low, count=3, vel=52, vol=80, pan=64):
        """Held chords; a repeated chord is held on, not struck again."""
        ch = self.ch(program, vol, pan)
        bars = list(bars)
        i = 0
        while i < len(bars):
            j = i
            while j + 1 < len(bars) and self.chords[bars[j + 1]] == self.chords[bars[i]] and j - i < 3:
                j += 1
            for k in self.tones(bars[i], low, count):
                self.add(bars[i] * self.meter, (j - i + 1) * self.meter * 0.99, k, vel, ch, 0.03)
            i = j + 1

    def bass(self, bars, hits, program, low, vel=70, vol=95, pan=64):
        """hits: (beat, length, semitones above the bass note)."""
        ch = self.ch(program, vol, pan)
        for bar in bars:
            k = self.bass_key(bar, low)
            for at, length, up in hits:
                self.add(bar * self.meter + at, length * 0.95, k + up, vel + (6 if at == 0 else 0), ch)

    def roll(self, bars, program, low, count, vel=58, vol=90, pan=64, at=0.0, gap=0.09, ring=4.0):
        ch = self.ch(program, vol, pan)
        for bar in bars:
            for i, k in enumerate(self.tones(bar, low, count)):
                self.add(bar * self.meter + at + i * gap, ring, k, vel, ch)

    def drum(self, bars, key, pattern, vel=70):
        """pattern: one character per equal step of the bar: x loud, o soft, . rest."""
        step = self.meter / len(pattern)
        for bar in bars:
            for i, c in enumerate(pattern):
                if c != ".":
                    self.add(bar * self.meter + i * step, 0.4, key, vel if c == "x" else vel * 0.6, 9, 0.006)

    def hit(self, bars, program, key, pattern, vel=80, vol=100, pan=64, ring=1.0):
        """Tuned drums (timpani, taiko): the same patterns as `drum`, one key."""
        ch, step = self.ch(program, vol, pan), self.meter / len(pattern)
        for bar in bars:
            for i, c in enumerate(pattern):
                if c != ".":
                    self.add(bar * self.meter + i * step, ring, pitch(key), vel if c == "x" else vel * 0.6, ch, 0.006)

    # --- output ---

    def clashes(self):
        """Long melody notes that sit a semitone from a chord tone (and are not one)."""
        out = []
        for beat, length, k in self.melody:
            if length < 1:
                continue
            bar = int(beat // self.meter)
            _, classes = chord_classes(self.chords[bar])
            if k % 12 not in classes and any((k - c) % 12 in (1, 11) for c in classes):
                out.append("bar %d beat %.1f: %d over %s" % (bar, beat % self.meter, k % 12, self.chords[bar]))
        return out

    def tempo_us(self):
        return round(60e6 / self.bpm)

    def samples(self):
        return round(self.beats * self.tempo_us() * RATE / 1e6)

    def midi(self):
        ev = [(0, 0, b"\xff\x51\x03" + struct.pack(">I", self.tempo_us())[1:])]
        for ch, (program, vol, pan) in self.setup.items():
            ev.append((0, 1, bytes([0xC0 | ch, program])))
            ev.append((0, 1, bytes([0xB0 | ch, 7, vol])))
            ev.append((0, 1, bytes([0xB0 | ch, 10, pan])))
        ev.append((0, 1, bytes([0xB9, 7, 120])))
        for ch in list(self.setup) + [9]:
            ev.append((0, 1, bytes([0xB0 | ch, 91, 70 if ch != 9 else 50])))
            ev.append((0, 1, bytes([0xB0 | ch, 93, 0])))
        for turn in range(2):
            for beat, length, key, vel, ch in self.notes:
                a = round((beat + turn * self.beats) * PPQ)
                b = max(a + 1, round((beat + turn * self.beats + length) * PPQ))
                ev.append((a, 3, bytes([0x90 | ch, key, vel])))
                ev.append((b, 2, bytes([0x80 | ch, key, 0])))
        # Bars of silence so the file never ends inside the second pass.
        ev.append((round(2 * self.beats * PPQ) + PPQ * 4, 4, b"\xff\x2f\x00"))
        ev.sort(key=lambda e: (e[0], e[1]))
        data, now = b"", 0
        for tick, _, msg in ev:
            data += varlen(tick - now) + msg
            now = tick
        return b"MThd" + struct.pack(">IHHH", 6, 0, 1, PPQ) + b"MTrk" + struct.pack(">I", len(data)) + data


def varlen(n):
    out = [n & 0x7F]
    while n > 0x7F:
        n >>= 7
        out.append((n & 0x7F) | 0x80)
    return bytes(reversed(out))


def run(args):
    r = subprocess.run(args, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(" ".join(map(str, args)) + "\n" + r.stderr[-800:])
    return r.stderr


def render(track):
    with tempfile.TemporaryDirectory() as tmp:
        mid, wav = Path(tmp, "a.mid"), Path(tmp, "a.wav")
        mid.write_bytes(track.midi())
        run(["fluidsynth", "-ni", "-q", "-g", "0.35", "-r", str(RATE), "-C", "0", "-R", "1",
             "-o", "synth.reverb.room-size=%s" % track.room, "-o", "synth.reverb.level=%s" % track.wet,
             "-o", "synth.reverb.damp=0.35", "-o", "synth.reverb.width=0.9", "-o", "synth.polyphony=512",
             "-O", "float", "-F", str(wav), SOUNDFONT, str(mid)])
        n, x = track.samples(), RATE // 20
        raw, loop = Path(tmp, "a.raw"), Path(tmp, "loop.raw")
        fmt = ["-f", "f32le", "-ar", str(RATE), "-ac", "2"]
        run(["ffmpeg", "-nostdin", "-i", str(wav)] + fmt + [str(raw)])
        both = array("f", raw.read_bytes()[:2 * n * 8])
        out = both[2 * n:]
        # The last 50 ms fade into the end of the first pass, which runs on into our first sample.
        for i in range(2 * x):
            k = (i // 2 + 1) / x
            out[2 * (n - x) + i] = out[2 * (n - x) + i] * (1 - k) + both[2 * (n - x) + i] * k
        loop.write_bytes(out.tobytes())
        source = ["ffmpeg", "-nostdin", "-hide_banner", "-y"] + fmt + ["-i", str(loop)]
        log = run(source + ["-af", "ebur128=peak=sample", "-f", "null", "-"])
        tail = log[log.rindex("Summary:"):]
        loud = float(re.search(r"I:\s+(-?[\d.]+) LUFS", tail)[1])
        peak = float(re.search(r"Peak:\s+(-?[\d.]+) dBFS", tail)[1])
        gain = min(track.lufs - loud, -1.0 - peak)
        OUT.mkdir(parents=True, exist_ok=True)
        run(source + ["-af", "volume=%.2fdB" % gain, "-map_metadata", "-1", "-fflags", "+bitexact",
                      "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", QUALITY, str(OUT / (track.name + ".ogg"))])
    return "%-12s %5.1f s  %6.1f LUFS  peak %5.1f dB" % (track.name, n / RATE, loud + gain, peak + gain)


# ---------------------------------------------------------------- the music

THEME_A = """D5 1, G5 1.5, A5 .5 | B5 2, A5 1 | G5 1, E5 1, G5 1 | E5 3 |
             D5 1, G5 1.5, A5 .5 | B5 2, D6 1 | A5 2, F#5 1 | A5 3"""
THEME_B = """B5 1, D6 1.5, B5 .5 | A5 2, F#5 1 | E5 1, G5 1.5, A5 .5 | G5 2, E5 1 |
             D5 1, G5 1, B5 1 | A5 1.5, G5 .5, E5 1 | G5 3 | G5 2, R 1"""
THEME_CHORDS_A = "G G C C G Em D D "
THEME_CHORDS_B = "G D C C Em Am G G "


def title():
    """David's theme: harp, then flute, then everyone."""
    t = Track("title", 100, 3, "G C G D " + (THEME_CHORDS_A + THEME_CHORDS_B) * 2 + "C G C D")
    t.arp(range(40), [0, 2, 3, 4, 3, 2], HARP, "G3", 60, 95, 50)
    t.tune(4, THEME_A, FLUTE, 78, 95, 72)
    t.tune(12, THEME_B, FLUTE, 80, 95, 72)
    t.pad(range(8, 40), SLOWSTR, "D4", 3, 46, 72, 70)
    t.bass(range(4, 20), [(0, 3, 0)], CELLO, "C2", 56, 78, 58)
    t.tune(20, THEME_A, HORN, 74, 88, 50, shift=-12)
    t.tune(20, THEME_A, FLUTE, 74, 80, 72)
    t.tune(28, THEME_B, HORN, 78, 88, 50, shift=-12)
    t.tune(28, THEME_B, FLUTE, 78, 80, 72)
    t.pad(range(20, 38), CHOIR, "G3", 3, 48, 66, 60)
    t.bass(range(20, 40), [(0, 2, 0), (2, 1, 0)], BASS, "C2", 62, 88)
    t.drum(range(20, 36), TAMB, "o.o.oo", 38)
    t.roll([0, 36, 38], HARP, "G3", 7, 60, 95, 50)
    return t


def pasture():
    """Morning in the hills: pan flute and guitar, light and open."""
    t = Track("pasture", 112, 3, "D G D A Bm G A D " * 2 + "G G D A D G A D " + "D G D A")
    t.arp(range(28), [0, 2, 3, 2, 4, 2], GUITAR, "D3", 58, 92, 46, 1.5)
    a = """A5 2, F#5 1 | G5 1, D5 1, G5 1 | F#5 2, D5 1 | E5 3 |
           D5 1, E5 1, F#5 1 | G5 2, B5 1 | A5 1, G5 1, E5 1 | D5 3"""
    b = """B5 2, A5 1 | G5 1, A5 1, B5 1 | A5 2, F#5 1 | E5 3 |
           F#5 1, E5 1, D5 1 | G5 2, B5 1 | A5 1, E5 1, C#5 1 | D5 3"""
    t.tune(0, a, PANFLUTE, 80, 92, 70)
    t.tune(8, a, PANFLUTE, 82, 92, 70)
    t.tune(8, """F#5 2, D5 1 | D5 3 | D5 2, A4 1 | C#5 3 | B4 3 | D5 2, G5 1 | C#5 3 | A4 3""", CLARINET, 58, 74, 40)
    t.tune(16, b, FLUTE, 80, 90, 74)
    t.tune(24, "R 3 | R 1, D6 .5, B5 .5, G5 1 | R 3 | R 1, C#6 .5, A5 .5, E5 1", FLUTE, 62, 76, 86)
    t.pad(range(8, 24), SLOWSTR, "F#3", 3, 42, 66)
    t.bass(range(8, 28), [(0, 2, 0), (2, 1, 7)], PIZZ, "D2", 60, 84)
    t.drum(range(8, 24), TRIANGLE, "o..", 34)
    t.drum(range(8, 24), SHAKER, "o.o.oo", 30)
    return t


def night():
    """The flock at night: a slow harp, one low pipe, and a heartbeat that comes closer."""
    t = Track("night", 72, 4, "Em Em C D Em G Am Bm " + "C G Am Em C D Em Em", -18.5)
    t.arp(range(16), [0, 1, 2, 3, 4, 3, 2, 1], HARP, "E3", 64, 104, 52, 3.0)
    t.tune(0, """R 4 | B4 1, E5 2, F#5 1 | G5 3, E5 1 | F#5 4 |
                 E5 1, G5 2, F#5 1 | D5 3, B4 1 | C5 2, E5 2 | D5 4""", CLARINET, 66, 90, 74)
    t.tune(8, """G5 2, E5 1, C5 1 | D5 3, B4 1 | C5 2, A4 2 | B4 4 |
                 E5 2, G5 2 | F#5 2, A5 2 | G5 1, F#5 1, E5 2 | E5 3, R 1""", OBOE, 58, 76, 78)
    t.pad(range(0, 16), SLOWSTR, "B3", 3, 42, 70, 60)
    t.bass(range(16), [(0, 4, 0)], CELLO, "C2", 50, 78, 56)
    t.hit(range(4, 16), TAIKO, "C3", "x.o.....", 44, 74, 64)
    t.drum(range(8, 16), SHAKER, "..o...o.", 26)
    return t


def predator():
    """The lion and the bear: low strings that prowl, then big drums and horns."""
    t = Track("predator", 132, 4, "D5 D5 D5 D5 " + "D5 D5 Eb D5 Gm Gm Cm D " * 2 + "Gm Eb Cm D Gm Eb D D", -15.5)
    prowl = [(0, .5, 0), (.5, .5, 0), (1, .5, 12), (1.5, .5, 0), (2, .5, 0), (2.5, .5, 12), (3, .5, 0), (3.5, .5, 0)]
    t.bass(range(28), prowl, STRINGS, "C2", 90, 108, 50)
    t.bass(range(28), prowl, BASS, "C2", 78, 96, 64)
    t.hit(range(28), TAIKO, "C3", "x..x..x.", 84, 96)
    t.hit(range(12, 28), TAIKO, "G3", "....o.oo", 78, 84, 80)
    t.drum(range(4, 28), BONGO_L, "x.o.x.oo", 56)
    a = """D4 3, Eb4 1 | F#4 2, G4 2 | G4 3, Bb4 1 | A4 4 |
           Bb4 3, A4 1 | G4 2, D4 2 | Eb4 2, G4 2 | F#4 4"""
    t.tune(4, a, HORN, 84, 96, 56)
    t.tune(12, a, HORN, 90, 96, 56)
    t.tune(12, a, TROMBONE, 72, 78, 74, shift=-12)
    t.pad(range(12, 28), TREMOLO, "D4", 3, 58, 72, 74)
    t.tune(20, """D5 2, Bb4 2 | G4 2, Bb4 2 | C5 2, Eb5 2 | D5 4 |
                  G5 2, D5 2 | Eb5 2, Bb4 2 | A4 2, F#4 2 | D4 4""", BRASS, 80, 80, 60)
    return t


def holy():
    """The anointing and God's promise: choir and harp, very still."""
    t = Track("holy", 66, 4, "D D Bm Bm G D Em A " + "D F#m G D Bm G A D", -18.5, 0.88, 0.7)
    t.pad(range(16), CHOIR, "A3", 4, 54, 84)
    t.pad(range(16), SLOWSTR, "D3", 3, 46, 76, 58)
    t.bass(range(16), [(0, 4, 0)], CELLO, "D2", 52, 80)
    t.arp(range(16), [0, 1, 2, 3, 4, 5, 4, 3], HARP, "D4", 48, 88, 46, 3.0)
    t.tune(2, "R 2, B4 1, D5 1 | F#5 3, D5 1 | B4 2, D5 2 | A4 4 | B4 2, E5 2 | C#5 4", FLUTE, 62, 82, 74)
    t.tune(8, """F#5 2, A5 2 | A5 2, F#5 2 | B5 2, G5 2 | F#5 4 |
                 D5 2, F#5 2 | G5 2, B5 2 | A5 2, C#5 2 | D5 4""", FLUTE, 66, 82, 74)
    return t


def palace():
    """1.6, David plays for Saul: the dark first half opens into a bright second half."""
    t = Track("palace", 88, 4, "Am F Dm E Am F Dm E " + "C G Am F C G F C", -18.5, 0.8)
    t.arp(range(16), [0, 2, 3, 4, 5, 4, 3, 2], HARP, "A3", 60, 100, 56, 2.5)
    t.tune(0, """E5 3, C5 1 | A4 4 | D5 2, F5 2 | E5 4 |
                 A5 3, E5 1 | C5 2, A4 2 | F5 2, D5 2 | B4 4""", HARP, 82, 100, 56)
    t.tune(8, """E5 2, G5 2 | D5 3, B4 1 | C5 2, E5 2 | F5 2, A5 2 |
                 G5 3, E5 1 | D5 2, G5 2 | A5 2, F5 2 | E5 4""", HARP, 88, 100, 56)
    t.pad(range(0, 8), SLOWSTR, "A3", 3, 40, 70)
    t.pad(range(8, 16), STRINGS, "C4", 3, 44, 72)
    t.bass(range(16), [(0, 4, 0)], CELLO, "C2", 52, 80)
    return t


def spear():
    """3.2, Saul with a spear: the harp tune again, over shaking strings and a pulse."""
    t = Track("spear", 80, 4, "Am Am Bb Am Dm Am Bb E " + "Am F Bb E Dm Bb E E", -16.5)
    t.arp(range(16), [0, 2, 3, 4, 5, 4, 3, 2], HARP, "A3", 56, 92, 50, 2.0)
    t.pad(range(16), TREMOLO, "A3", 3, 58, 82, 70)
    t.bass(range(16), [(0, 1.5, 0), (1.5, .5, 0), (2, 2, 0)], BASS, "C2", 72, 96)
    t.hit(range(16), TIMPANI, "A2", "x..o....", 58, 88)
    t.hit(range(8, 16), TAIKO, "C3", "x..x..oo", 60, 86)
    t.tune(0, """R 4 | E5 3, C5 1 | D5 2, F5 2 | E5 4 |
                 F5 3, D5 1 | C5 2, A4 2 | Bb4 2, D5 2 | B4 4""", OBOE, 72, 84, 76)
    t.tune(8, """A5 3, E5 1 | F5 2, C5 2 | D5 2, F5 2 | E5 4 |
                 F5 2, D5 2 | Bb4 2, D5 2 | E5 2, G#5 2 | B4 4""", STRINGS, 72, 78, 74)
    return t


FRAME = ["x...x...", "..oo..o.", "o.oooo.o"]


def road():
    """Walking to the valley of Elah: an oud-like tune over a hand drum."""
    t = Track("road", 104, 4, "Dm Dm " + "Dm C Dm C Dm F C Dm " * 2 + "F C Gm Dm Bb C Dm Dm", -16.5)
    n = t.bars
    t.bass(range(n), [(0, 1, 0), (1.5, .5, 7), (2, 1, 0), (3, 1, 7)], PIZZ, "C2", 74, 96)
    t.arp(range(n), [None, 2, None, 3, None, 2, 3, None], GUITAR, "D3", 50, 80, 36, .6)
    a = """D5 .5, E5 .5, F5 1, E5 .5, D5 .5, A4 1 | C5 1, G4 1, C5 2 | D5 .5, E5 .5, F5 1, A5 1, F5 1 | G5 1, E5 1, C5 2 |
           A5 .5, G5 .5, F5 1, D5 1, F5 1 | A5 1, F5 1, C5 2 | E5 .5, F5 .5, G5 1, E5 .5, D5 .5, C5 1 | D5 3, R 1"""
    t.tune(2, a, GUITAR, 92, 104, 58)
    t.tune(10, a, GUITAR, 90, 104, 58)
    t.tune(10, a, RECORDER, 64, 78, 80)
    t.tune(18, """C5 2, F5 1, A5 1 | G5 2, E5 1, C5 1 | D5 2, G5 1, Bb5 1 | A5 2, F5 1, D5 1 |
                  F5 2, D5 1, Bb4 1 | E5 2, G5 1, E5 1 | F5 .5, E5 .5, D5 1, A4 1, F5 1 | D5 3, R 1""", RECORDER, 78, 88, 76)
    t.pad(range(18, n), STRINGS, "A3", 3, 44, 66)
    t.drum(range(n), CONGA_L, FRAME[0], 74)
    t.drum(range(n), BONGO_H, FRAME[1], 58)
    t.drum(range(2, n), TAMB, "..o...o.", 40)
    return t


def army():
    """Two armies and a giant's challenge: war drums and low horns."""
    t = Track("army", 76, 4, "Cm Cm Ab G Cm Fm Ab G " + "Cm Db Cm G Fm Cm Ab G", -16.5)
    t.hit(range(16), TAIKO, "C3", "x.....oo", 82, 100)
    t.hit(range(16), TIMPANI, "C3", "x...x...", 60, 84, 50)
    t.pad(range(16), TROMBONE, "C3", 2, 52, 78, 78)
    t.pad(range(16), STRINGS, "G3", 3, 46, 74, 50)
    t.bass(range(16), [(0, 3, 0), (3, 1, 0)], BASS, "C2", 72, 98)
    t.tune(1, "G3 1, C4 2, D4 1 | Eb4 3, C4 1 | D4 4 | Eb4 1, G4 2, Eb4 1 | F4 3, C4 1 | Eb4 2, C4 2 | B3 4", HORN, 82, 98, 58)
    t.tune(8, """G4 3, Eb4 1 | F4 2, Ab4 2 | G4 3, Eb4 1 | D4 4 |
                 Ab4 2, F4 2 | G4 2, Eb4 2 | C4 2, Eb4 2 | D4 4""", HORN, 88, 98, 58)
    return t


def giant():
    """Goliath: heavy steps, brass, and a small brave harp in the middle."""
    t = Track("giant", 116, 4, "C5 C5 Db C5 " + "Cm Cm Ab G Cm Db Ab G " + "Eb Bb Cm G Ab Eb Fm G " + "Cm Ab Fm G", -14.5)
    n = t.bars
    step = [(0, 1, 0), (1, .5, 0), (1.5, .5, 0), (2, 1, 0), (3, .5, 0), (3.5, .5, 0)]
    t.bass(range(n), step, BASS, "C2", 84, 102)
    t.bass(range(n), step, STRINGS, "C3", 74, 86, 48)
    t.hit(range(n), TAIKO, "C3", "x...x.o.", 92, 104)
    t.hit(range(n), TIMPANI, "C3", "x.......", 74, 90, 50)
    t.drum(range(4, n), LOWTOM, "....x.oo", 66)
    t.tune(4, """C4 3, D4 1 | Eb4 2, G4 2 | Ab4 3, C5 1 | G4 4 |
                 G4 2, Eb4 2 | F4 2, Db4 2 | Eb4 2, C4 2 | B3 4""", BRASS, 92, 96, 58)
    t.tune(12, """Bb4 1, Eb5 1.5, F5 .5, G5 1 | F5 3, D5 1 | Eb5 2, C5 2 | D5 4 |
                  C5 1, Eb5 1.5, F5 .5, Ab5 1 | G5 3, Eb5 1 | F5 2, C5 2 | D5 4""", TRUMPET, 78, 82, 66)
    t.arp(range(12, 20), [0, 2, 3, 4, 3, 2, 4, 2], HARP, "Eb4", 72, 94, 44, 1.0)
    t.pad(range(4, n), TREMOLO, "G3", 3, 56, 74, 78)
    t.tune(20, "G4 4 | Ab4 2, C5 2 | Ab4 2, F4 2 | G4 4", BRASS, 94, 96, 58)
    return t


def sneak():
    """Stay quiet: plucked strings on tiptoe, with holes in the music to listen through."""
    t = Track("sneak", 92, 4, "Am Am Am E Am Am Bb E " + "Dm Am Bb E Dm Am E Am", -18.5)
    t.bass(range(16), [(0, .5, 0), (1.5, .5, 7), (2.5, .5, 0)], PIZZ, "A2", 72, 98, 54)
    t.bass(range(16), [(0, 1, 0)], BASS, "C2", 58, 88)
    t.tune(0, """R 4 | R 1, E5 .5, R .5, F5 .5, E5 .5, C5 1 | R 4 | R 1, E5 .5, D5 .5, B4 .5, G#4 .5, R 1 |
                 R 4 | A4 .5, B4 .5, C5 .5, R .5, E5 1, R 1 | R 1, F5 .5, D5 .5, Bb4 1, R 1 | B4 .5, R .5, G#4 1, R 2""", MARIMBA, 76, 92, 72)
    t.tune(8, """F5 1.5, E5 .5, D5 1, R 1 | E5 1.5, C5 .5, A4 1, R 1 | D5 1.5, F5 .5, D5 1, R 1 | E5 2, R 2 |
                 F5 1.5, E5 .5, D5 1, R 1 | C5 1.5, E5 .5, C5 1, R 1 | B4 1.5, D5 .5, G#4 1, R 1 | A4 2, R 2""", BASSOON, 68, 86, 50)
    t.pad(range(8, 16), TREMOLO, "A3", 2, 36, 58, 78)
    t.drum(range(16), STICK, "..o...o.", 36)
    t.drum(range(4, 16), SHAKER, "o.oo..o.", 26)
    t.hit(range(16), TAIKO, "C3", "o.......", 62, 78)
    return t


def chase():
    """Seen! Running strings and hand drums."""
    t = Track("chase", 152, 4, "Am Am F E " + "Am Am F E Dm Am Bb E " * 2 + "Am C Dm E", -15)
    n = t.bars
    t.arp(range(n), [0, 1, 2, 1, 3, 2, 1, 2], STRINGS, "A3", 74, 90, 46, .45)
    t.bass(range(n), [(i * .5, .45, 0) for i in range(8)], BASS, "C2", 80, 100)
    t.hit(range(n), TAIKO, "C3", "x..x..x.", 84, 98)
    t.drum(range(n), BONGO_H, "o.xoo.xo", 66)
    t.drum(range(n), TAMB, "o.o.o.o.", 44)
    a = """A4 1, E5 1.5, D5 .5, C5 1 | E5 3, C5 1 | F5 1, A5 1.5, G5 .5, F5 1 | E5 4 |
           F5 1, D5 1.5, E5 .5, F5 1 | E5 2, C5 2 | D5 1, F5 1, D5 1, Bb4 1 | B4 2, E5 2"""
    t.tune(4, a, TRUMPET, 72, 80, 70)
    t.tune(12, a, HORN, 86, 92, 54)
    t.tune(12, a, STRINGS, 78, 84, 76)
    t.pad(range(12, n), TREMOLO, "A3", 3, 56, 72, 82)
    return t


def rescue():
    """Ziklag: David's theme as a gallop, brave rather than frightening."""
    t = Track("rescue", 138, 4, "Em Em C D " + "Em Em C D Em G Am B " + "G D Em C G D C D " + "Em C D B", -15)
    n = t.bars
    t.bass(range(n), [(0, .5, 0), (.75, .25, 0), (1, .5, 0), (1.75, .25, 0), (2, .5, 0), (2.75, .25, 0), (3, .5, 0), (3.75, .25, 7)], STRINGS, "C3", 76, 90, 48)
    t.bass(range(n), [(0, 1, 0), (1, 1, 0), (2, 1, 0), (3, 1, 0)], BASS, "C2", 82, 100)
    t.hit(range(n), TAIKO, "C3", "x..xx..xx..xx..x", 80, 98)
    t.drum(range(4, n), TAMB, "..o...o.", 50)
    t.tune(4, """B4 1, E5 1.5, F#5 .5, G5 1 | E5 4 | E5 1, G5 1.5, F#5 .5, E5 1 | F#5 4 |
                 B4 1, E5 1.5, F#5 .5, G5 1 | B5 3, G5 1 | A5 2, E5 2 | F#5 4""", HORN, 90, 100, 56, shift=-12)
    t.tune(4, """B4 1, E5 1.5, F#5 .5, G5 1 | E5 4 | E5 1, G5 1.5, F#5 .5, E5 1 | F#5 4 |
                 B4 1, E5 1.5, F#5 .5, G5 1 | B5 3, G5 1 | A5 2, E5 2 | F#5 4""", STRINGS, 74, 82, 76)
    t.tune(12, """D5 1, G5 1.5, A5 .5, B5 1 | A5 3, F#5 1 | G5 2, B5 2 | E5 4 |
                  D5 1, G5 1.5, A5 .5, B5 1 | D6 3, A5 1 | G5 2, E5 2 | A5 4""", TRUMPET, 84, 90, 66)
    t.pad(range(12, n), BRASS, "G3", 3, 58, 70, 60)
    return t


def dance():
    """Israel dances: pipes, clapping and tambourines. One arrow of 4.5 comes every bar."""
    a_ch, b_ch = "D D G D D G A D ", "Bm F#m G D G D A D "
    t = Track("dance", 160, 4, "D D " + a_ch * 2 + b_ch * 2 + "D G A D A A", -15.5)
    n = t.bars
    t.bass(range(n), [(0, 1, 0), (1, .5, 7), (2, 1, 0), (3, .5, 7)], PIZZ, "D2", 80, 100)
    t.arp(range(n), [None, 2, 3, 2, None, 2, 3, 2], DULCIMER, "D4", 78, 104, 38, .5)
    a = """D5 .5, E5 .5, F#5 1, A5 1, F#5 1 | A5 1.5, B5 .5, A5 2 | B5 1, G5 1, D5 1, G5 1 | F#5 1.5, E5 .5, D5 2 |
           D5 .5, E5 .5, F#5 1, A5 1, F#5 1 | B5 1.5, A5 .5, G5 2 | E5 .5, F#5 .5, G5 1, E5 1, C#5 1 | D5 1, D5 1, D5 2"""
    b = """F#5 1, B5 1, B5 .5, A5 .5, F#5 1 | A5 1.5, B5 .5, A5 2 | G5 1, B5 1, D6 .5, B5 .5, G5 1 | A5 1.5, G5 .5, F#5 2 |
           G5 1, B5 1, B5 .5, A5 .5, G5 1 | F#5 1, A5 1, F#5 1, D5 1 | E5 .5, F#5 .5, G5 1, E5 1, C#5 1 | D5 1, D5 1, D5 2"""
    t.tune(2, a, CLARINET, 90, 98, 58, legato=.85)
    t.tune(10, a, CLARINET, 88, 98, 58, legato=.85)
    t.tune(10, a, FLUTE, 78, 86, 78, legato=.85)
    t.tune(18, b, FLUTE, 88, 92, 74, legato=.85)
    t.tune(26, b, FLUTE, 86, 92, 74, legato=.85)
    t.tune(26, b, STRINGS, 74, 82, 46, legato=.85)
    t.pad(range(18, n), STRINGS, "A3", 3, 46, 66, 54)
    t.drum(range(n), KICK, "x...x...", 62)
    t.drum(range(n), CLAP, "..x...x.", 70)
    t.drum(range(n), TAMB, "o.xoo.xo", 72)
    t.drum(range(10, n), CONGA_H, "..oo..oo", 52)
    return t


def crown():
    """Crowned at Hebron: David's theme for brass, choir and drums."""
    t = Track("crown", 100, 3, THEME_CHORDS_A + THEME_CHORDS_B + "C D Em C G D G G", -15.5, 0.85, 0.65)
    t.tune(0, THEME_A, TRUMPET, 78, 88, 58, shift=-12)
    t.tune(8, THEME_B, TRUMPET, 84, 92, 58, shift=-12)
    t.tune(8, THEME_B, STRINGS, 74, 84, 76)
    t.tune(16, "C5 2, E5 1 | F#5 2, A5 1 | G5 2, B5 1 | G5 2, E5 1 | D5 2, G5 1 | A5 2, F#5 1 | G5 3 | G5 3", TRUMPET, 86, 92, 58)
    t.pad(range(24), HORN, "G3", 3, 54, 76, 48)
    t.pad(range(8, 24), CHOIR, "D4", 3, 56, 82, 70)
    t.bass(range(24), [(0, 2, 0), (2, 1, 0)], BASS, "C2", 74, 96)
    t.arp(range(24), [0, 2, 3, 4, 3, 2], HARP, "G3", 56, 84, 40)
    t.hit(range(24), TIMPANI, "G2", "x...oo", 62, 86)
    t.drum(range(8, 24), TAMB, "o.o.oo", 44)
    return t


def wilderness():
    """David on the run at Nob and Adullam: his theme in minor, alone with a guitar."""
    t = Track("wilderness", 80, 4, "Em Em " + "Em D C Em G D Am B " + "C D G Em C Am B Em", -17.5)
    n = t.bars
    t.arp(range(n), [0, 2, 3, 4, 3, 2, 3, 2], GUITAR, "E3", 70, 104, 46, 1.6)
    t.tune(2, """B4 1, E5 2, F#5 1 | A5 2, F#5 2 | G5 2, E5 2 | B4 4 |
                 D5 1, G5 2, B5 1 | A5 3, F#5 1 | E5 2, C5 2 | D#5 3, R 1""", COR, 78, 96, 70)
    t.tune(10, """E5 2, G5 2 | F#5 3, D5 1 | B4 2, D5 2 | E5 4 |
                  G5 2, E5 2 | C5 2, E5 2 | F#5 2, D#5 2 | E5 3, R 1""", COR, 80, 96, 70)
    t.pad(range(n), SLOWSTR, "E3", 3, 42, 70, 60)
    t.bass(range(n), [(0, 4, 0)], CELLO, "C2", 54, 82)
    t.drum(range(2, n), CONGA_L, "x.....o.", 48)
    t.drum(range(10, n), BONGO_H, "..o..o..", 38)
    return t


LAMENT = """B4 1, E5 1.5, F#5 .5 | G5 2, F#5 1 | E5 1, C5 1, E5 1 | B4 3 |
            B4 1, E5 1.5, F#5 .5 | G5 2, B5 1 | A5 2, F#5 1 | F#5 3 |
            G5 1, B5 1.5, G5 .5 | F#5 2, D5 1 | E5 1, C5 1.5, D5 .5 | E5 2, C5 1 |
            B4 1, E5 1, G5 1 | F#5 1.5, E5 .5, D#5 1 | E5 3 | E5 3"""
LAMENT_CHORDS = "Em Em Am Em Em G D Bm G D Am Am Em B Em Em"


def lament():
    """Goodbyes and sad news: David's theme, slow, for cello and strings."""
    t = Track("lament", 66, 3, LAMENT_CHORDS, -18.5, 0.85, 0.65)
    t.tune(0, LAMENT, CELLO, 80, 100, 58, shift=-12)
    t.pad(range(16), SLOWSTR, "B3", 3, 48, 78, 68)
    t.pad(range(8, 16), OOH, "E4", 2, 40, 60, 78)
    t.bass(range(16), [(0, 3, 0)], BASS, "C2", 52, 84)
    t.roll(range(0, 16, 2), HARP, "E3", 5, 46, 80, 44)
    return t


def slow_harp():
    """4.1, twenty quiet seconds: the same song, David's harp alone."""
    t = Track("slow-harp", 66, 3, LAMENT_CHORDS, -18.5, 0.85, 0.65)
    t.tune(0, LAMENT, HARP, 84, 104, 60, legato=2.0)
    t.bass(range(16), [(0, 4, 0)], HARP, "E2", 62, 98, 52)
    t.arp(range(16), [None, 0, 2, 3, 2, 0], HARP, "E3", 44, 92, 54, 3.0)
    return t


def treetops():
    """4.4, waiting for the sound in the balsam trees: air, bells, and far-off marching."""
    t = Track("treetops", 72, 4, "Dm Dm Bb Bb Gm Gm A A " + "Dm C Bb Dm Gm Bb A A", -19.5, 0.9, 0.75)
    t.pad(range(16), TREMOLO, "D5", 3, 34, 66, 78)
    t.pad(range(16), OOH, "A3", 3, 42, 74, 52)
    t.bass(range(16), [(0, 4, 0)], CELLO, "C2", 50, 80)
    t.tune(0, """R 4 | A5 1, D6 1, R 2 | R 4 | F5 1, D6 1, R 2 | R 4 | Bb5 1, G5 1, R 2 | R 4 | E5 1, C#5 1, R 2""", CELESTA, 62, 88, 80)
    t.tune(8, """D5 2, F5 2 | E5 4 | D5 2, F5 2 | A5 4 | G5 2, Bb5 2 | F5 2, D5 2 | E5 4 | A4 4""", FLUTE, 58, 80, 60)
    t.hit(range(4, 16), TAIKO, "C3", "o.o.o.o.", 46, 66, 64)
    t.hit(range(12, 16), TAIKO, "G3", "o.o.o.o.", 60, 70, 50)
    return t


def tunnel():
    """4.3, the water shaft under Jerusalem: drops and echoes in the dark."""
    t = Track("tunnel", 88, 4, "Cm Cm Fm Cm Ab Fm G G " + "Cm Bb Ab G Fm Cm G Cm", -17.5, 0.92, 0.8)
    t.arp(range(16), [0, None, 3, 2, None, 4, None, 2], MARIMBA, "C4", 74, 104, 46, .8)
    t.arp(range(16), [None, None, None, 4, None, None, 3, None], VIBES, "C5", 88, 120, 88, 2.0)
    t.bass(range(16), [(0, 1.5, 0), (2.5, 1, 0)], PIZZ, "C2", 72, 98)
    t.pad(range(16), SLOWSTR, "C3", 3, 40, 70)
    t.tune(4, "C5 2, Eb5 2 | F5 2, C5 2 | D5 4 | B4 4", CLARINET, 62, 84, 72)
    t.tune(8, """G5 2, Eb5 2 | F5 3, D5 1 | Eb5 2, C5 2 | D5 4 |
                 C5 2, F5 2 | Eb5 2, G5 2 | D5 2, B4 2 | C5 3, R 1""", CLARINET, 68, 84, 72)
    t.hit(range(16), TAIKO, "C3", "x.....o.", 54, 80)
    t.drum(range(8, 16), STICK, "..o..o..", 34)
    return t


def kindness():
    """Abigail's gift and Mephibosheth's table: warm and simple."""
    t = Track("kindness", 96, 3, "F Bb F C Dm Bb C F " + "Bb F Gm C F Bb C F " + "Bb F C F", -17.5)
    n = t.bars
    t.arp(range(n), [0, 2, 3, 4, 3, 2], GUITAR, "F3", 66, 100, 44, 1.5)
    t.tune(0, """C5 1, F5 1, G5 1 | F5 2, D5 1 | C5 2, A4 1 | G4 3 |
                 A4 1, D5 1, F5 1 | D5 2, F5 1 | G5 2, E5 1 | F5 3""", CLARINET, 72, 88, 60)
    t.tune(8, """D5 1, F5 1, Bb5 1 | A5 2, F5 1 | G5 1, D5 1, G5 1 | E5 3 |
                 C5 1, F5 1, A5 1 | Bb5 2, F5 1 | G5 1, E5 1, C5 1 | F5 3""", FLUTE, 78, 90, 74)
    t.tune(16, "R 3 | R 1, A5 1, F5 1 | R 3 | R 1, F5 1, C5 1", HARP, 66, 88, 80)
    t.pad(range(4, n), SLOWSTR, "A3", 3, 44, 70)
    t.bass(range(n), [(0, 2, 0), (2, 1, 0)], CELLO, "C2", 54, 82)
    return t


TRACKS = [title, pasture, night, predator, holy, palace, spear, road, army, giant, sneak, chase, rescue,
          dance, crown, wilderness, lament, slow_harp, treetops, tunnel, kindness]


def main():
    tracks = [make() for make in TRACKS]
    names = [t.name for t in tracks]
    wanted = sys.argv[1:] or names
    for w in wanted:
        if w not in names:
            sys.exit("unknown track %s (have: %s)" % (w, ", ".join(names)))
    tracks = [t for t in tracks if t.name in wanted]
    for t in tracks:
        for c in t.clashes():
            print("clash?", t.name, c)
    with ThreadPoolExecutor(4) as pool:
        for line in pool.map(render, tracks):
            print(line)


if __name__ == "__main__":
    main()
