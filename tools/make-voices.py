#!/usr/bin/env python3
"""Records the spoken lines: every line of data/dialogue/ that is not on-screen text (speaker `ui`) becomes
audio/narration/<line id>.ogg, read by AI voices. The words come from the data, so run this again for a line
whose text changes.

    python3 tools/make-voices.py --models DIR              # all lines
    python3 tools/make-voices.py --models DIR c2-6-laugh   # only these

Two free models (both Apache 2.0) do the speaking; they are tools only and not part of the game:
- David: Qwen3-TTS-12Hz-1.7B-Base (pip install qwen-tts), copying the made-up voices in tools/voices/, so he
  sounds the same in every line: a boy in chapters 1 and 2, a young man from chapter 3.
- Everyone else: Kokoro-82M v1.0 (pip install kokoro-onnx), one of its voices for each speaker.
DIR holds `qwen3-tts-base/` (the Hugging Face repository Qwen/Qwen3-TTS-12Hz-1.7B-Base), `kokoro.onnx` and
`kokoro-voices.npz` (onnx-community/Kokoro-82M-v1.0-ONNX, voice name -> float32 [510, 1, 256]).
Needs ffmpeg with rubberband and libvorbis. Without a graphics card David takes about 20 minutes and 13 GB of memory.
"""
import argparse
import json
import subprocess
import tempfile
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "audio" / "narration"
RATE = 24000

# Speaker -> (voices, speed, semitones up or down, big). Several voices speak together as a crowd.
CAST = {
    "narrator": (["bm_fable"], 0.88, 0, False),
    "lord": (["bm_fable"], 0.82, -1, False),  # God's words and the verses are read by the narrator.
    "caption": (["bm_fable"], 0.82, -1, False),
    "saul": (["bm_daniel"], 0.88, -1.5, False),
    "goliath": (["am_onyx"], 0.85, -5, True),
    "jesse": (["bm_lewis"], 0.92, 0, False),
    "samuel": (["bm_george"], 0.85, -2, False),
    "eliab": (["am_fenrir"], 0.9, 0, False),
    "abinadab": (["am_michael"], 1.0, 0, False),
    "shammah": (["am_puck"], 0.88, 0, False),
    "servant": (["am_eric"], 1.0, 0, False),
    "soldier": (["am_echo"], 0.9, -1, False),
    "soldiers": (["am_fenrir", "am_michael", "am_onyx"], 0.85, 0, False),
    "women": (["bf_emma", "bf_isabella"], 0.88, 0, False),
    "jonathan": (["am_michael"], 0.95, 1, False),
    "ahimelech": (["bm_george"], 0.9, 0, False),
    "new-follower": (["am_eric"], 0.92, -1, False),
    "david-men": (["am_fenrir"], 1.0, -1, False),
    "abigail": (["bf_emma"], 0.92, 0, False),
    "michal": (["bf_isabella"], 1.0, 0, False),
    "abishai": (["am_puck"], 1.0, -1, False),
    "elders": (["bm_lewis", "bm_george"], 0.88, 0, False),
    "guards": (["am_onyx"], 1.0, -1, False),
    "nathan": (["bm_lewis"], 0.85, 1, False),
    "mephibosheth": (["am_liam"], 0.9, 0, False),
    "mighty-man": (["am_fenrir"], 1.05, 0, False),
    "villager": (["bf_emma"], 0.95, 1, False),
    "guard-leader": (["am_onyx"], 1.0, -1, False),
    "joab": (["am_adam"], 0.95, -1, False),
    "shobach": (["am_santa"], 0.98, -2, False),
    "ishbi-benob": (["am_onyx"], 0.88, -3, True),  # A giant like Goliath, a little less deep.
}
# The townspeople of 4.7 are different people.
LINE_VOICE = {
    "c4-7-clue-well": (["bm_george"], 0.95, 1, False),
    "c4-7-clue-feet": (["af_heart"], 0.92, 0, False),
    "c4-7-clue-two": (["am_eric"], 1.0, 0, False),
    "c4-7-wrong-2": (["bm_lewis"], 0.95, 1, False),
}
# Spelled the way it should sound where the written words are not read well.
SAY = {
    "c1-5-lord-heart": "The Lord looketh, on the heart.",
    "c2-6-laugh": "Ha ha ha ha! A shepherd... boy!",
    "c3-1-women": "Saul has slain his thousands, and David, his ten thousands!",
    "c3-2w-narr-window": "Mykal let David down through a window, and he escaped.",
    "c4-5p-narr-valley": "The Philistines filled the valley of Reffa-im.",
    "c4-5p-narr-name": "David named it Bahl Perra-zeem, the place of breaking through.",
    "c4-6c-narr": "David chased them all the way from Ghebba to Gheezer.",
    "c5-1-narr": "King Hadda-deezer of Zobah had a thousand chariots.",
    "c5-4-soldier": "Jo-abb! They are in front of us, and behind us!",
    "c5-5-narr-shobach": "The Syrians came back with a bigger army, and Captain Shobakh.",
    "c5-5-narr-fell": "Shobakh fell, and the whole Syrian army ran.",
    "c5-6-giant": "You beat Goliath! You will not beat me!",
    "c3-9-lord": "Purr-sue... for you will recover all.",
}

DAVID_TEXT = ("I will, Father. The Lord is my shepherd too! Hey! That lamb belongs to my father! You come with a "
              "sword and a spear. I come in the name of the Lord of hosts! How are the mighty fallen!")


def spoken(line: dict) -> str:
    # In capitals the models may spell the word out.
    text = SAY.get(line["id"], line["text"])
    return text.replace("LORD", "Lord").replace("GOD", "God").replace("ALL", "all")


def lines() -> list[dict]:
    out = []
    for path in sorted((ROOT / "data" / "dialogue").glob("ch*.json")):
        out += [x for x in json.loads(path.read_text(encoding="utf-8"))["lines"] if x["speaker"] != "ui"]
    return out


def finish(audio: np.ndarray, rate: int, line_id: str, semitones: float = 0, big: bool = False) -> None:
    """Pitch, trim the silence at both ends, bring to one loudness and save."""
    trim = "silenceremove=start_periods=1:start_threshold=-45dB"
    f = []
    if semitones:
        f.append(f"rubberband=pitch={2 ** (semitones / 12)}:formant=shifted")
    f += [trim, "areverse", trim, "areverse", "apad=pad_dur=0.08"]
    if big:
        f.append("bass=g=5:f=140,aecho=0.8:0.6:60|110:0.25|0.15")
    f.append("loudnorm=I=-17:TP=-1.5")
    with tempfile.NamedTemporaryFile(suffix=".wav") as tmp:
        sf.write(tmp.name, audio, rate)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp.name, "-af", ",".join(f), "-ar", str(RATE),
                        "-ac", "1", "-c:a", "libvorbis", "-q:a", "4", str(OUT / f"{line_id}.ogg")], check=True)


def record_cast(todo: list[dict], models: Path) -> None:
    from kokoro_onnx import Kokoro
    kokoro = Kokoro(str(models / "kokoro.onnx"), str(models / "kokoro-voices.npz"))
    for line in todo:
        voices, speed, semitones, big = LINE_VOICE.get(line["id"], CAST[line["speaker"]])
        takes = []
        for i, v in enumerate(voices):
            a, rate = kokoro.create(spoken(line), voice=v, speed=speed, lang="en-gb" if v[0] == "b" else "en-us")
            takes.append(np.concatenate([np.zeros(int(rate * 0.025 * i), np.float32), a]))
        mix = np.zeros(max(len(t) for t in takes), np.float32)
        for t in takes:
            mix[:len(t)] += t / len(takes)
        finish(mix, rate, line["id"], semitones, big)
        print(line["id"], flush=True)


def record_david(todo: list[dict], models: Path) -> None:
    import torch
    from qwen_tts import Qwen3TTSModel
    torch.manual_seed(3)
    model = Qwen3TTSModel.from_pretrained(str(models / "qwen3-tts-base"), dtype=torch.float32)
    for voice, chapters in (("david-boy", ("c1-", "c2-")), ("david-man", ("c3-", "c4-", "c5-"))):
        part = sorted((x for x in todo if x["id"].startswith(chapters)), key=lambda x: len(x["text"]))
        if not part:
            continue
        prompt = model.create_voice_clone_prompt(ref_audio=str(ROOT / "tools" / "voices" / f"{voice}.flac"),
                                                 ref_text=DAVID_TEXT)
        for i in range(0, len(part), 3):
            batch = part[i:i + 3]
            audio, rate = model.generate_voice_clone(text=[spoken(x) for x in batch], language=["English"] * len(batch),
                                                     voice_clone_prompt=prompt, max_new_tokens=110)
            for line, a in zip(batch, audio):
                finish(np.asarray(a, np.float32), rate, line["id"])
                print(line["id"], flush=True)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--models", type=Path, required=True)
    ap.add_argument("ids", nargs="*")
    args = ap.parse_args()
    todo = [x for x in lines() if not args.ids or x["id"] in args.ids]
    OUT.mkdir(parents=True, exist_ok=True)
    david = [x for x in todo if x["speaker"] == "david"]
    cast = [x for x in todo if x["speaker"] != "david"]
    if cast:
        record_cast(cast, args.models)
    if david:
        record_david(david, args.models)


if __name__ == "__main__":
    main()
