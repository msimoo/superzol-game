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


def generate_sudanese_pentatonic_loop():
    """Upbeat Sudanese pentatonic adventure loop (D-E-G-A-B pentatonic + darbuka/daluka rhythm)."""
    # Pentatonic scale frequencies (D4, E4, G4, A4, B4, D5, E5, G5)
    scale = [293.66, 329.63, 392.00, 440.00, 493.88, 587.33, 659.25, 783.99]
    melody = [
        0, 2, 3, 5, 4, 3, 2, 1,
        2, 3, 5, 6, 5, 4, 3, 2,
        3, 5, 6, 7, 6, 5, 4, 3,
        5, 4, 3, 2, 3, 2, 1, 0
    ]
    step_dur = 0.22
    total_dur = len(melody) * step_dur
    n_total = int(SR * total_dur)
    out = [0.0] * n_total
    random.seed(7)

    for idx, note_idx in enumerate(melody):
        f = scale[note_idx]
        start = int(idx * step_dur * SR)
        length = int(step_dur * SR)
        # Plucked oud-like tone + warm bass pulse
        bass_f = scale[0] * 0.5 if (idx % 4 < 2) else scale[3] * 0.5
        for i in range(length):
            pos = start + i
            if pos >= n_total:
                break
            t = i / SR
            frac = i / length
            env = math.exp(-frac * 4.2) * min(1.0, frac * 25.0)
            oud = (math.sin(2 * math.pi * f * t) + 0.45 * math.sin(4 * math.pi * f * t) + 0.2 * math.sin(6 * math.pi * f * t)) * env * 0.30
            bass_env = math.exp(-frac * 3.0) if (idx % 2 == 0) else 0.0
            bass = math.sin(2 * math.pi * bass_f * t) * bass_env * 0.22
            # Daluka / percussion hit on beats
            perc = 0.0
            if idx % 2 == 0 and t < 0.07:
                # Dum low drum
                p_freq = 125.0 * math.exp(-t * 18.0) + 55.0
                perc = math.sin(2 * math.pi * p_freq * t) * math.exp(-t * 24.0) * 0.32
            elif idx % 2 == 1 and t < 0.045:
                # Tak crisp slap
                perc = random.uniform(-1.0, 1.0) * math.exp(-t * 55.0) * 0.16
            out[pos] += oud + bass + perc

    save_wav(os.path.join(OUT_DIR, "portsudan_music.wav"), out)


def generate_kill_sfx(filename: str, f0: float, f1: float):
    dur = 0.26
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        freq = f0 + (f1 - f0) * (t ** 0.65)
        phase += 2.0 * math.pi * freq / SR
        env = math.sin(min(1.0, t * 14.0) * math.pi * 0.5) * ((1.0 - t) ** 1.5)
        val = (math.sin(phase) * 0.6 + (1.0 if math.sin(phase * 1.5) > 0 else -1.0) * 0.25 + random.uniform(-1, 1) * 0.15) * env * 0.65
        out.append(val)
    save_wav(os.path.join(OUT_DIR, filename), out)


if __name__ == "__main__":
    generate_sudanese_pentatonic_loop()
    generate_kill_sfx("kill_portsudan_1.wav", 680.0, 160.0)
    generate_kill_sfx("kill_portsudan_2.wav", 520.0, 980.0)
