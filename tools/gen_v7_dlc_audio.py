import os
import math
import wave
import struct
import random

OUT_DIR = r"d:\Projects\superzol\website_dlc_template"
os.makedirs(OUT_DIR, exist_ok=True)
SR = 22050


def save_wav(path: str, samples: list[float]):
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(v * 32767)))
        wf.writeframes(bytes(frames))
    print(f"Created DLC audio: {path} ({len(samples)/SR:.2f}s, {os.path.getsize(path)//1024} KB)")


def generate_win_fanfare():
    """Joyful Sudanese pentatonic victory celebration fanfare with daluka drums!"""
    notes = [
        (392.00, 0.14), (493.88, 0.14), (587.33, 0.14), (659.25, 0.14),
        (783.99, 0.24), (659.25, 0.12), (783.99, 0.42), (987.77, 0.55)
    ]
    out = []
    random.seed(11)
    for idx, (freq, dur) in enumerate(notes):
        n = int(SR * dur)
        for i in range(n):
            t = i / SR
            frac = i / n
            env = min(1.0, frac * 22.0) * math.exp(-frac * 2.8)
            # Warm brass/oud harmonic chord
            tone = (
                math.sin(2 * math.pi * freq * t) * 0.55 +
                math.sin(2 * math.pi * freq * 1.5 * t) * 0.22 +
                math.sin(2 * math.pi * freq * 2.0 * t) * 0.18
            ) * env * 0.52
            drum = 0.0
            if t < 0.075:
                pf = 140.0 * math.exp(-t * 20.0) + 60.0
                drum = math.sin(2 * math.pi * pf * t) * math.exp(-t * 22.0) * 0.30
            out.append(tone + drum)
    save_wav(os.path.join(OUT_DIR, "win_sudan_fanfare.wav"), out)


def generate_finish_celebration():
    """Energetic stage-clear chime + celebratory Sudanese trilling rhythm!"""
    dur = 1.65
    n = int(SR * dur)
    out = []
    for i in range(n):
        t = i / SR
        frac = i / n
        # Rising celebratory shimmer + festive vibrato trill
        vib = 1.0 + 0.035 * math.sin(2 * math.pi * 16.0 * t)
        base = 587.33 if t < 0.45 else (783.99 if t < 0.95 else 1046.5)
        env = min(1.0, frac * 15.0) * ((1.0 - frac) ** 1.2)
        val = (
            math.sin(2 * math.pi * base * vib * t) * 0.48 +
            math.sin(2 * math.pi * base * 1.25 * t) * 0.24 +
            math.sin(2 * math.pi * base * 2.0 * t) * 0.15
        ) * env * 0.55
        out.append(val)
    save_wav(os.path.join(OUT_DIR, "finish_celebration.wav"), out)


def generate_kill_drum(filename: str, f_start: float, f_end: float):
    dur = 0.28
    n = int(SR * dur)
    out = []
    phase = 0.0
    random.seed(hash(filename) & 0xFFFF)
    for i in range(n):
        t = i / n
        freq = f_start + (f_end - f_start) * (t ** 0.6)
        phase += 2.0 * math.pi * freq / SR
        env = min(1.0, t * 20.0) * ((1.0 - t) ** 1.5)
        val = (math.sin(phase) * 0.55 + math.sin(phase * 2.5) * 0.25 + random.uniform(-1, 1) * 0.20) * env * 0.65
        out.append(val)
    save_wav(os.path.join(OUT_DIR, filename), out)


if __name__ == "__main__":
    generate_win_fanfare()
    generate_finish_celebration()
    generate_kill_drum("kill_drum_1.wav", 440.0, 120.0)
    generate_kill_drum("kill_drum_2.wav", 720.0, 260.0)
