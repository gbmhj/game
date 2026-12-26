#!/usr/bin/env python3
"""Original 8-bit sound effects for jump (no external samples)."""

from __future__ import annotations

import math
import random
import wave
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "audio" / "sfx"
RATE = 44100


def square(phase: float, duty: float = 0.5) -> float:
    return 1.0 if (phase % 1.0) < duty else -1.0


def tri(phase: float) -> float:
    return 2.0 * abs(2.0 * (phase % 1.0) - 1.0) - 1.0


def render(duration: float, voice) -> list[float]:
    n = round(duration * RATE)
    return [max(-0.95, min(0.95, voice(i / RATE, duration))) for i in range(n)]


def write_wav(name: str, samples: list[float]) -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    path = OUT / name
    with wave.open(str(path), "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(RATE)
        frames = b"".join(
            int(s * 0.78 * 32767).to_bytes(2, "little", signed=True) for s in samples
        )
        wav.writeframes(frames)
    print(f"{name}: {len(samples) / RATE:.2f}s, {path.stat().st_size} bytes")


def sweep(t: float, duration: float, start: float, end: float) -> float:
    u = min(1.0, t / duration)
    # Integrate a smooth exponential-ish pitch sweep so phase is continuous.
    return 2 * math.pi * (start * t + (end - start) * t * t / (2 * duration))


def jump(t: float, duration: float) -> float:
    u = min(1.0, t / duration)
    f = 360 + 500 * (1 - (1 - u) ** 2)
    phase = 2 * math.pi * (360 * t + 500 * (t - t * t / (2 * duration)))
    env = (1 - u) ** 0.7 * min(1.0, t / 0.008)
    body = 0.58 * square(phase, 0.42) + 0.26 * tri(phase * 2.0) + 0.12 * math.sin(phase * 0.5)
    return env * body


def double_jump(t: float, duration: float) -> float:
    u = t / duration
    # Two blended notes and a tiny noise sparkle: recognisably a second jump.
    a = 610 + 560 * u
    b = 915 + 760 * u
    pa, pb = 2 * math.pi * a * t, 2 * math.pi * b * t
    env = min(1.0, t / 0.012) * (1 - u) ** 0.6
    sparkle = 0.12 * math.sin(2 * math.pi * 1850 * t) * max(0.0, math.sin(math.pi * u * 3))
    return env * (0.48 * square(pa, 0.38) + 0.30 * tri(pb) + sparkle)


def land(t: float, duration: float) -> float:
    u = t / duration
    f = 120 - 64 * u
    phase = 2 * math.pi * (120 * t - 32 * t * t / duration)
    env = (1 - u) ** 2.2
    thud = 0.82 * tri(phase) + 0.18 * math.sin(phase * 0.5)
    click = (1 if (int(t * RATE) * 1103515245 // 7) % 5 - 2 else -0.4) * max(0.0, 1 - t / 0.018) * 0.12
    return env * thud + click * (1 - u)


def hurt(t: float, duration: float) -> float:
    u = t / duration
    f = 420 - 275 * u
    wobble = 1.0 + 0.10 * math.sin(2 * math.pi * 24 * t)
    phase = 2 * math.pi * f * wobble * t
    env = min(1.0, t / 0.006) * (1 - u) ** 0.45
    grit = 0.15 * square(phase * 0.5, 0.22)
    return env * (0.64 * square(phase, 0.33) + grit)


def win(t: float, duration: float) -> float:
    notes = [(523.25, 0.00, 0.15), (659.25, 0.13, 0.15), (783.99, 0.26, 0.15),
             (1046.5, 0.39, 0.33), (1318.5, 0.39, 0.33)]
    result = 0.0
    for f, start, length in notes:
        local = t - start
        if 0 <= local < length:
            u = local / length
            env = min(1.0, local / 0.005) * (1 - u) ** 0.75
            phase = 2 * math.pi * f * local
            result += env * (0.54 * square(phase, 0.5) + 0.26 * tri(phase * 0.5))
    # Final high sparkle chord tail.
    if t >= 0.40:
        u = (t - 0.40) / (duration - 0.40)
        if 0 <= u <= 1:
            env = (1 - u) ** 2.2
            result += 0.16 * env * math.sin(2 * math.pi * 2093 * t)
    return result


def _noise(t: float, rate: int = 900) -> float:
    """Deterministic pseudo-noise without importing a random source."""
    n = int(t * RATE)
    return ((n * rate + n * n * 17 + 13) % 131 - 65) / 65.0


def stomp(t: float, duration: float) -> float:
    u = t / duration
    f = 190 + 260 * u
    phase = 2 * math.pi * f * t
    env = min(1.0, t / 0.004) * (1 - u) ** 1.7
    return env * (0.58 * tri(phase) + 0.28 * square(phase * 2.0, 0.35) + 0.16 * _noise(t, 2300))


def wall_clamp(t: float, duration: float) -> float:
    u = t / duration
    f = 92 - 38 * u
    phase = 2 * math.pi * f * t
    env = (1 - u) ** 1.3
    crunch = 0.26 * _noise(t, 3700) * max(0.0, 1 - t / 0.035)
    return env * (0.62 * tri(phase) + 0.28 * square(phase * 0.5, 0.30)) + crunch


def spike_ball(t: float, duration: float) -> float:
    u = t / duration
    env = (1 - u) ** 1.1 * min(1.0, t / 0.004)
    a = 2 * math.pi * (920 + 170 * u) * t
    b = 2 * math.pi * (1390 + 240 * u) * t
    return env * (0.42 * square(a, 0.25) + 0.28 * tri(b) + 0.16 * _noise(t, 5200) * (1 - u))


def spike_pop(t: float, duration: float) -> float:
    u = t / duration
    env = min(1.0, t / 0.003) * (1 - u) ** 1.0
    phase = 2 * math.pi * (175 + 440 * u * u) * t
    return env * (0.56 * square(phase, 0.31) + 0.28 * tri(phase * 2.0) + 0.12 * _noise(t, 4400))


def drop_smash(t: float, duration: float) -> float:
    u = t / duration
    env = (1 - u) ** 2.4
    thud = 2 * math.pi * (116 - 68 * u) * t
    return env * (0.64 * tri(thud) + 0.22 * square(thud * 0.5, 0.42)) + 0.20 * _noise(t, 2700) * max(0.0, 1 - t / 0.045)


def beam_zap(t: float, duration: float) -> float:
    u = t / duration
    env = min(1.0, t / 0.003) * (1 - u) ** 0.8
    wobble = 1.0 + 0.15 * math.sin(2 * math.pi * 31 * t)
    phase = 2 * math.pi * (670 * wobble + 240 * math.sin(2 * math.pi * 41 * t)) * t
    return env * (0.58 * square(phase, 0.24) + 0.25 * math.sin(phase * 2.6))


def spike_hit(t: float, duration: float) -> float:
    u = t / duration
    env = (1 - u) ** 1.2
    phase = 2 * math.pi * (490 + 360 * u) * t
    return env * (0.48 * square(phase, 0.42) + 0.34 * tri(phase * 1.5) + 0.12 * _noise(t, 6100))


def enemy_bump(t: float, duration: float) -> float:
    u = t / duration
    env = min(1.0, t / 0.003) * (1 - u) ** 1.4
    a = 2 * math.pi * (250 + 90 * math.sin(t * 150.0)) * t
    return env * (0.52 * square(a, 0.30) + 0.22 * tri(a * 1.47) + 0.10 * _noise(t, 1650))


def fall_out(t: float, duration: float) -> float:
    u = t / duration
    env = (1 - u) ** 0.8 * min(1.0, t / 0.01)
    phase = 2 * math.pi * (740 - 610 * u) * t
    return env * (0.46 * tri(phase) + 0.28 * square(phase * 0.5, 0.30)) * (0.8 + 0.2 * math.sin(t * 100.0))


def main() -> None:
    write_wav("jump.wav", render(0.17, jump))
    write_wav("double_jump.wav", render(0.25, double_jump))
    write_wav("land.wav", render(0.13, land))
    write_wav("hurt.wav", render(0.30, hurt))
    write_wav("win.wav", render(0.88, win))
    write_wav("stomp.wav", render(0.19, stomp))
    write_wav("wall_clamp.wav", render(0.27, wall_clamp))
    write_wav("spike_ball.wav", render(0.24, spike_ball))
    write_wav("spike_pop.wav", render(0.21, spike_pop))
    write_wav("drop_smash.wav", render(0.32, drop_smash))
    write_wav("beam_zap.wav", render(0.24, beam_zap))
    write_wav("spike_hit.wav", render(0.22, spike_hit))
    write_wav("enemy_bump.wav", render(0.23, enemy_bump))
    write_wav("fall.wav", render(0.36, fall_out))


if __name__ == "__main__":
    main()
