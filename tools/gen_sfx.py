import os
import math
import wave
import struct
import random

OUT_DIR = r"d:\Projects\superzol\SuperZolGodot\sounds\sfx"
os.makedirs(OUT_DIR, exist_ok=True)
SR = 22050


def save_wav(name: str, samples: list[float]):
    path = os.path.join(OUT_DIR, f"{name}.wav")
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        frames = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(v * 32767)))
        wf.writeframes(bytes(frames))
    print(f"Generated SFX: {path} ({len(samples)/SR:.2f}s)")


def sweep(dur: float, f0: float, f1: float, amp: float = 0.55, shape: str = "sine", noise: float = 0.0) -> list[float]:
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        freq = f0 + (f1 - f0) * (t ** 0.75)
        phase += 2.0 * math.pi * freq / SR
        env = math.sin(min(1.0, t * 12.0) * math.pi * 0.5) * ((1.0 - t) ** 1.4)
        if shape == "sine":
            val = math.sin(phase)
        elif shape == "tri":
            val = 2.0 * abs(2.0 * ((phase / (2.0 * math.pi)) % 1.0) - 1.0) - 1.0
        else:
            val = 1.0 if math.sin(phase) >= 0 else -1.0
        if noise > 0:
            val = val * (1.0 - noise) + random.uniform(-1.0, 1.0) * noise
        out.append(val * env * amp)
    return out


def arpeggio(freqs: list[float], note_dur: float = 0.07, amp: float = 0.45) -> list[float]:
    out = []
    for f in freqs:
        n = int(SR * note_dur)
        for i in range(n):
            t = i / n
            env = (1.0 - t) ** 1.2
            val = math.sin(2.0 * math.pi * f * i / SR) + 0.35 * math.sin(4.0 * math.pi * f * i / SR)
            out.append(val * env * amp * 0.75)
    return out


if __name__ == "__main__":
    random.seed(42)
    save_wav("jump", sweep(0.16, 260, 620, 0.45, "tri"))
    save_wav("double_jump", sweep(0.18, 420, 960, 0.45, "sine"))
    save_wav("swing", sweep(0.13, 520, 140, 0.50, "tri", noise=0.45))
    save_wav("heavy", sweep(0.22, 340, 85, 0.65, "square", noise=0.40))
    save_wav("dash", sweep(0.18, 740, 220, 0.48, "sine", noise=0.55))
    save_wav("clang", sweep(0.24, 1480, 920, 0.55, "square", noise=0.18))
    save_wav("spring", sweep(0.28, 220, 1180, 0.52, "sine"))
    save_wav("hurt", sweep(0.22, 240, 95, 0.60, "square", noise=0.25))
    save_wav("powerup", arpeggio([523.25, 659.25, 783.99, 1046.5], 0.075, 0.50))
    save_wav("checkpoint", arpeggio([440.0, 554.37, 659.25, 880.0], 0.08, 0.48))
    save_wav("buy", arpeggio([587.33, 880.0, 1174.66], 0.065, 0.48))
