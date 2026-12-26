#!/usr/bin/env python3
"""Original loopable 8-bit soundtrack for jump (no external samples).

Each track is a complete, seamless loop.  The patterns are written from
scratch for this project and synthesised with the Python standard library.
"""

from __future__ import annotations

import math
import struct
import wave
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "audio" / "music"
RATE = 32000
TAU = 2.0 * math.pi


def midi(note: int) -> float:
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def osc_square(phase: float, duty: float = 0.5) -> float:
    return 1.0 if (phase % 1.0) < duty else -1.0


def osc_tri(phase: float) -> float:
    return 2.0 * abs(2.0 * (phase % 1.0) - 1.0) - 1.0


def bell(phase: float) -> float:
    return math.sin(phase) * 0.74 + math.sin(phase * 2.01) * 0.24


class Track:
    def __init__(self, bpm: float, beats: int) -> None:
        self.beat = 60.0 / bpm
        self.total = self.beat * beats
        self.length = round(self.total * RATE)
        self.buffer = [0.0] * self.length

    def add(self, start: float, duration: float, voice, gain: float) -> None:
        start_index = round(start * RATE)
        count = round(duration * RATE)
        if count <= 0:
            return
        for i in range(count):
            local = i / RATE
            u = i / max(1, count - 1)
            env = min(1.0, local / 0.006) * (1.0 - u) ** 1.5
            index = (start_index + i) % self.length
            self.buffer[index] += voice(local, u) * env * gain

    def note(self, start: float, duration: float, note_number: int, gain: float = 0.22, duty: float = 0.42) -> None:
        f = midi(note_number)
        self.add(start, duration, lambda t, u: osc_square(t * f, duty) * 0.65 + osc_tri(t * f * 0.5) * 0.25, gain)

    def bass(self, start: float, duration: float, note_number: int, gain: float = 0.26) -> None:
        f = midi(note_number)
        self.add(start, duration, lambda t, u: osc_tri(t * f) * 0.78 + math.sin(TAU * t * f * 0.5) * 0.2, gain)

    def drum(self, start: float, kind: str, gain: float = 0.13) -> None:
        dur = 0.10 if kind == "kick" else 0.045
        def voice(t: float, u: float) -> float:
            n = int(t * RATE)
            noise = ((n * 8732 + n * n * 31 + 7) % 251 - 125) / 125.0
            if kind == "kick":
                return osc_tri(t * (115 - 70 * u)) * 0.9 + noise * 0.16
            return noise * (0.35 if kind == "hat" else 0.62)
        self.add(start, dur, voice, gain)

    def save(self, name: str) -> None:
        OUT.mkdir(parents=True, exist_ok=True)
        path = OUT / name
        peak = max(1.0, max(abs(v) for v in self.buffer))
        frames = bytearray()
        for value in self.buffer:
            sample = max(-0.92, min(0.92, value * 0.82 / peak))
            frames += struct.pack("<h", int(sample * 32767))
        with wave.open(str(path), "wb") as wav:
            wav.setnchannels(1)
            wav.setsampwidth(2)
            wav.setframerate(RATE)
            wav.writeframes(frames)
        print(f"{name}: {self.total:.2f}s, {len(frames):,} bytes -> seamless loop")


def title_track() -> Track:
    tr = Track(92, 32)
    lead = [76, 79, 83, 81, 79, 76, 74, 71, 72, 76, 79, 78, 76, 74, 71, 74,
            76, 79, 83, 86, 84, 81, 79, 76, 74, 76, 79, 81, 79, 76, 74, 71]
    bass = [48, 48, 55, 55, 45, 45, 52, 52] * 4
    for i, n in enumerate(lead):
        tr.note(i * tr.beat, tr.beat * 0.92, n, 0.25, 0.38)
        if i % 4 == 0:
            tr.note(i * tr.beat + tr.beat * 0.5, tr.beat * 0.40, n + 12, 0.08, 0.25)
    for i, n in enumerate(bass):
        tr.bass(i * tr.beat * 2, tr.beat * 1.85, n, 0.26)
    for i in range(32):
        if i % 2 == 0:
            tr.drum(i * tr.beat, "kick", 0.11)
        if i % 4 == 2:
            tr.drum(i * tr.beat, "snare", 0.075)
        tr.drum(i * tr.beat + tr.beat * 0.5, "hat", 0.045)
    return tr


def theme_rooftop() -> Track:
    tr = Track(132, 32)
    lead = [72, 76, 79, 76, 77, 79, 76, 74, 72, 76, 79, 81, 79, 76, 74, 71,
            72, 76, 79, 83, 81, 79, 76, 77, 79, 76, 74, 72, 74, 76, 79, 77]
    roots = [48, 48, 53, 53, 55, 55, 53, 48]
    for i, n in enumerate(lead):
        tr.note(i * tr.beat * 0.5, tr.beat * 0.46, n, 0.23, 0.36)
        if i % 4 == 0:
            tr.note(i * tr.beat * 0.5 + tr.beat * 0.25, tr.beat * 0.25, n + 12, 0.07, 0.2)
    for bar in range(8):
        root = roots[bar]
        for step in range(4):
            tr.bass(bar * 4 * tr.beat + step * tr.beat, tr.beat * 0.82, root + (7 if step == 2 else 0), 0.24)
    for step in range(32):
        if step % 2 == 0:
            tr.drum(step * tr.beat, "kick", 0.13)
        tr.drum(step * tr.beat + tr.beat * 0.5, "hat" if step % 4 == 1 else "snare", 0.065)
    return tr


def theme_switchyard() -> Track:
    tr = Track(124, 32)
    lead = [69, 72, 76, 79, 76, 72, 74, 76, 69, 72, 76, 81, 79, 76, 74, 72,
            69, 72, 76, 79, 81, 79, 76, 74, 72, 74, 76, 79, 76, 72, 69, 67]
    roots = [45, 45, 52, 52, 41, 41, 48, 48]
    for i, n in enumerate(lead):
        if i % 8 == 7:
            continue
        tr.note(i * tr.beat * 0.5, tr.beat * 0.40, n, 0.22, 0.48)
        if i % 4 == 1:
            tr.note(i * tr.beat * 0.5, tr.beat * 0.35, n - 5, 0.10, 0.30)
    for bar in range(8):
        root = roots[bar]
        for step in range(8):
            tr.bass(bar * 4 * tr.beat + step * 0.5 * tr.beat, tr.beat * 0.42, root + (3 if step in (2, 6) else 0), 0.23)
    for step in range(32):
        tr.drum(step * tr.beat, "kick" if step % 2 == 0 else "snare", 0.10)
        tr.drum(step * tr.beat + tr.beat * 0.5, "hat", 0.052)
    return tr


def results_track() -> Track:
    tr = Track(110, 32)
    lead = [76, 79, 84, 83, 79, 76, 74, 79, 76, 79, 84, 88, 86, 84, 83, 79,
            76, 79, 84, 83, 79, 76, 74, 76, 79, 84, 83, 79, 76, 74, 71, 74]
    roots = [48, 48, 53, 53, 55, 55, 53, 48]
    for i, n in enumerate(lead):
        tr.note(i * tr.beat * 0.5, tr.beat * 0.68, n, 0.22, 0.31)
        if i % 2 == 0:
            tr.note(i * tr.beat * 0.5 + tr.beat * 0.25, tr.beat * 0.28, n + 12, 0.075, 0.2)
    for bar in range(8):
        root = roots[bar]
        tr.bass(bar * 4 * tr.beat, tr.beat * 3.7, root, 0.26)
        tr.bass(bar * 4 * tr.beat + tr.beat * 2, tr.beat * 1.75, root + 7, 0.18)
    for step in range(32):
        if step % 4 == 0:
            tr.drum(step * tr.beat, "kick", 0.10)
        tr.drum(step * tr.beat + tr.beat * 0.5, "hat", 0.045)
    return tr


def main() -> None:
    title_track().save("title.wav")
    theme_rooftop().save("theme_rooftop.wav")
    theme_switchyard().save("theme_switchyard.wav")
    results_track().save("results.wav")


if __name__ == "__main__":
    main()
