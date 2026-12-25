import math
import random
import struct
import wave
from pathlib import Path


SAMPLE_RATE = 22050
OUTPUT = Path(__file__).resolve().parents[1] / "assets" / "audio"


def write_wav(name, samples, loop=False):
    peak = max(max(abs(sample) for sample in samples), 1e-9)
    scale = min(1.0, 0.82 / peak)
    pcm = b"".join(
        struct.pack("<h", int(max(-1.0, min(1.0, sample * scale)) * 32767))
        for sample in samples
    )
    with wave.open(str(OUTPUT / name), "wb") as stream:
        stream.setnchannels(1)
        stream.setsampwidth(2)
        stream.setframerate(SAMPLE_RATE)
        stream.writeframes(pcm)


def make_ambience():
    duration = 45
    rng = random.Random(34)
    low_pass = 0.0
    samples = []
    for frame in range(SAMPLE_RATE * duration):
        time = frame / SAMPLE_RATE
        noise = rng.uniform(-1.0, 1.0)
        low_pass += (noise - low_pass) * 0.012
        fan = (
            0.15 * math.sin(2 * math.pi * 58 * time)
            + 0.055 * math.sin(2 * math.pi * 116 * time + 0.3)
            + 0.035 * math.sin(2 * math.pi * 173 * time)
        )
        ventilation = 0.07 * math.sin(
            2 * math.pi * (137 + 3 * math.sin(2 * math.pi * 0.07 * time)) * time
        )
        air = 0.22 * (noise - low_pass) + 0.08 * low_pass
        distant_rumble = 0.08 * math.sin(2 * math.pi * 31 * time + 0.25 * math.sin(time))
        samples.append(fan + ventilation + air + distant_rumble)

    crossfade = SAMPLE_RATE // 3
    original = samples[:]
    for frame in range(crossfade):
        blend = frame / crossfade
        samples[frame] = original[-crossfade + frame] * (1 - blend) + original[frame] * blend
        samples[-crossfade + frame] = original[-crossfade + frame] * blend + original[frame] * (1 - blend)
    write_wav("facility_ambience.wav", samples, loop=True)


def make_impact(name, duration, seed, components, hiss=0.0, events=()):
    rng = random.Random(seed)
    frames = int(SAMPLE_RATE * duration)
    noise = [rng.uniform(-1.0, 1.0) for _ in range(frames)]
    low = 0.0
    samples = []
    for frame in range(frames):
        time = frame / SAMPLE_RATE
        envelope = math.exp(-time * 20.0)
        low += (noise[frame] - low) * 0.025
        sound = sum(
            amplitude * math.sin(2 * math.pi * frequency * time + phase) * math.exp(-time * decay)
            for frequency, amplitude, decay, phase in components
        )
        sound += hiss * (noise[frame] - low) * envelope
        for event_time, event_amp in events:
            event_age = time - event_time
            if 0 <= event_age < 0.04:
                sound += event_amp * math.exp(-event_age * 90) * noise[frame]
        samples.append(sound)
    write_wav(name, samples)


def main():
    OUTPUT.mkdir(parents=True, exist_ok=True)
    make_ambience()
    make_impact(
        "carbine.wav", 0.24, 44,
        [(62, 0.5, 18, 0), (118, 0.3, 25, 0.2), (740, 0.12, 34, 0)],
        hiss=0.7, events=((0.0, 0.8), (0.035, 0.48)),
    )
    make_impact(
        "pistol.wav", 0.2, 91,
        [(83, 0.42, 19, 0.2), (190, 0.24, 27, 0), (990, 0.1, 40, 0.3)],
        hiss=0.8, events=((0.0, 0.9),),
    )
    make_impact(
        "reload.wav", 0.72, 27,
        [(110, 0.11, 7, 0), (220, 0.06, 9, 0.3)],
        hiss=0.24, events=((0.1, 0.45), (0.32, 0.38), (0.57, 0.48)),
    )
    make_impact(
        "flashbang.wav", 0.7, 62,
        [(48, 0.55, 8, 0), (132, 0.28, 12, 0.1)],
        hiss=1.0, events=((0.0, 1.0),),
    )
    make_impact(
        "footstep.wav", 0.2, 6,
        [(54, 0.4, 27, 0), (90, 0.16, 32, 0.2)],
        hiss=0.2, events=((0.0, 0.42),),
    )


if __name__ == "__main__":
    main()
