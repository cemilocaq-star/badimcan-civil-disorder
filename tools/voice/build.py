"""Renders every BADIMCAN line to speech and writes npc/dialogue.json.

Speech is synthesised with Kokoro-82M (Apache-2.0) from phonemes, so no existing language
is spoken. Run with the model files downloaded from the kokoro-onnx releases:
    python tools/voice/build.py /path/to/kokoro.onnx /path/to/voices.bin [--only-json]
Existing clips are kept; delete audio/voice to render everything again.
"""
import json
import os
import sys

import numpy as np

import dialogue

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ENVELOPE_HZ = 15

# three castings of two voices each; every casting has its own temper
VOICES = {
    "a0": ("af_bella", 1.16), "a1": ("am_puck", 1.12),     # quick talkers
    "b0": ("bf_emma", 0.86), "b1": ("am_onyx", 0.90),      # slow and heavy
    "c0": ("af_nova", 1.00), "c1": ("bm_fable", 1.02),     # in between
}
# mood -> (speed, loudness)
MOODS = {"calm": (1.0, 0.8), "happy": (1.06, 0.9), "angry": (1.14, 1.0), "ask": (0.98, 0.85),
         "surprised": (1.1, 0.95), "quiet": (0.9, 0.55), "whisper": (0.92, 0.4), "laugh": (1.05, 0.95),
         "sad": (0.86, 0.6), "tired": (0.84, 0.65)}
REACTION_MOOD = {"bump": "surprised", "hit": "angry", "greet": "happy", "watched": "ask",
                 "rain": "surprised", "cut": "quiet"}


def lines():
    """(clip key, voice, text, mood) for every clip the game can play."""
    for conv in dialogue.C:
        for i, (speaker, gloss, mood, _gesture) in enumerate(conv["turns"]):
            text = dialogue.compile_line(gloss)
            for casting in "abc":
                voice = casting + str(speaker)
                yield f"{voice}/{conv['id']}_{i}", voice, text, mood
    for kind, glosses in dialogue.REACTIONS.items():
        for i, gloss in enumerate(glosses):
            for voice in VOICES:
                yield f"{voice}/r_{kind}{i}", voice, dialogue.compile_line(gloss), REACTION_MOOD[kind]


def shape(audio, rate, mood):
    loud = np.flatnonzero(np.abs(audio) > 0.012)
    if len(loud):
        audio = audio[max(loud[0] - rate // 50, 0):loud[-1] + rate // 12]
    audio = audio / max(float(np.abs(audio).max()), 1e-4) * 0.85 * MOODS[mood][1]
    if mood == "whisper":
        breath = audio - np.concatenate([[0.0], audio[:-1]]) * 0.85
        noise = np.random.default_rng(len(audio)).standard_normal(len(audio))
        level = np.convolve(np.abs(audio), np.ones(480) / 480, mode="same")
        audio = breath * 1.3 + noise * level * 0.35
    fade = min(rate // 100, len(audio) // 4)
    audio[:fade] *= np.linspace(0, 1, fade)
    audio[-fade:] *= np.linspace(1, 0, fade)
    return audio.astype(np.float32)


def envelope(audio, rate):
    """Loudness over time as digits 0-9; drives the speaker's mouth."""
    step = rate // ENVELOPE_HZ
    levels = [float(np.sqrt(np.mean(audio[i:i + step] ** 2))) for i in range(0, len(audio), step)]
    top = max(max(levels), 1e-4)
    return "".join(str(min(9, int(v / top * 9.99))) for v in levels)


def main():
    import soundfile as sf
    model, voices = sys.argv[1], sys.argv[2]
    only_json = "--only-json" in sys.argv
    engine = None
    clips = {}
    todo = list(lines())
    for n, (key, voice, text, mood) in enumerate(todo):
        path = os.path.join(ROOT, "audio", "voice", key + ".ogg")
        if not os.path.exists(path):
            if only_json:
                continue
            if engine is None:
                from kokoro_onnx import Kokoro
                engine = Kokoro(model, voices)
            name, pace = VOICES[voice]
            speed = max(0.6, min(1.5, pace * MOODS[mood][0]))
            audio, rate = engine.create(dialogue.phonemes(text), voice=name, speed=speed, is_phonemes=True)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            sf.write(path, shape(np.asarray(audio), rate, mood), rate, format="OGG", subtype="VORBIS")
        audio, rate = sf.read(path, dtype="float32")
        clips[key] = [round(len(audio) / rate, 2), envelope(audio, rate)]
        if n % 50 == 0:
            print(n, "/", len(todo), flush=True)
    data = {
        "conversations": [{
            "id": c["id"], "places": c["places"], "when": c["when"], "nightjam": c["nightjam"],
            "turns": [{"s": s, "text": dialogue.compile_line(g), "mood": m, "gesture": act}
                      for s, g, m, act in c["turns"]],
        } for c in dialogue.C],
        "reactions": {k: [dialogue.compile_line(g) for g in v] for k, v in dialogue.REACTIONS.items()},
        "clips": clips,
    }
    with open(os.path.join(ROOT, "npc", "dialogue.json"), "w") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    print("done:", len(clips), "of", len(todo), "clips")


if __name__ == "__main__":
    main()
