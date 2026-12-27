#!/usr/bin/env python3
"""Deterministic 16-bit retro SFX WAV synthesizer (zero copyright risk)."""

import math
import pathlib
import random
import struct
import wave

ROOT = pathlib.Path(__file__).resolve().parent.parent.parent
SFX_DIR = ROOT / "assets" / "audio" / "sfx"
SAMPLE_RATE = 22050


def _write_wav(path: pathlib.Path, samples: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            clamped = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(clamped * 28000)))
        wf.writeframes(bytes(frames))


def _tone(
    duration: float,
    freq_start: float,
    freq_end: float,
    wave_type: str = "triangle",
    volume: float = 0.45,
    attack: float = 0.006,
    decay: float = 0.04,
) -> list[float]:
    n = int(SAMPLE_RATE * duration)
    out: list[float] = []
    phase = 0.0
    rng = random.Random(42)
    for i in range(n):
        t = i / SAMPLE_RATE
        u = i / max(n - 1, 1)
        freq = freq_start + (freq_end - freq_start) * u
        phase += 2.0 * math.pi * freq / SAMPLE_RATE
        if wave_type == "sine":
            val = math.sin(phase)
        elif wave_type == "square":
            val = 1.0 if math.sin(phase) >= 0.0 else -1.0
        elif wave_type == "triangle":
            val = (2.0 / math.pi) * math.asin(math.sin(phase))
        elif wave_type == "noise":
            val = rng.uniform(-1.0, 1.0)
        else:
            val = math.sin(phase)

        env = 1.0
        if t < attack:
            env = t / max(attack, 1e-4)
        elif duration - t < decay:
            env = max(0.0, (duration - t) / max(decay, 1e-4))
        out.append(val * volume * env)
    return out


def _mix(*tracks: list[float]) -> list[float]:
    length = max(len(t) for t in tracks)
    out = [0.0] * length
    for track in tracks:
        for i, v in enumerate(track):
            out[i] += v
    return out


def _concat(*tracks: list[float]) -> list[float]:
    out: list[float] = []
    for t in tracks:
        out.extend(t)
    return out


def _delay(seconds: float, samples: list[float]) -> list[float]:
    return [0.0] * int(seconds * SAMPLE_RATE) + samples


def _ring(duration: float, modes: list[tuple[float, float, float]]) -> list[float]:
    samples = []
    for i in range(int(duration * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        envelope = min(1.0, t / 0.0015, (duration - t) / 0.025)
        samples.append(envelope * sum(
            gain * math.exp(-t / decay) * math.sin(math.tau * freq * t)
            for freq, gain, decay in modes
        ))
    return samples


def _forge() -> list[float]:
    strike = _mix(
        _tone(0.024, 0, 0, "noise", 0.37, 0.001, 0.023),
        _tone(0.069, 235, 88, "sine", 0.30, 0.002, 0.067),
        _ring(0.48, [(712, 0.23, 0.095), (1619, 0.17, 0.065), (2917, 0.09, 0.035), (1124, 0.14, 0.132)]),
    )
    rebound = _ring(0.24, [(712, 0.09, 0.047), (1619, 0.06, 0.036), (1124, 0.07, 0.071)])
    return _mix([s * 0.80 for s in strike], _delay(0.092, rebound))


def _alchemy() -> list[float]:
    return _mix(
        _tone(0.089, 295, 756, "sine", 0.23, 0.006, 0.078),
        _delay(0.032, _tone(0.26, 0, 0, "noise", 0.018, 0.09, 0.17)),
        _delay(0.072, _tone(0.074, 491, 1090, "sine", 0.21, 0.005, 0.067)),
        _delay(0.188, _tone(0.061, 631, 1804, "sine", 0.18, 0.003, 0.056)),
        _delay(0.216, _ring(0.33, [(1330, 0.18, 0.078), (3241, 0.055, 0.038), (1372, 0.07, 0.059)])),
    )


def _quill() -> list[float]:
    rng = random.Random(731)
    samples = []
    low = high = 0.0
    for i in range(int(0.29 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        friction = rng.uniform(-1.0, 1.0)
        low += 0.15 * (friction - low)
        high += 0.62 * (friction - high)
        pressure = 0.0
        for start, length, weight in ((0.0, 0.074, 0.8), (0.084, 0.045, 0.6), (0.144, 0.146, 1.0)):
            u = (t - start) / length
            if 0.0 < u < 1.0:
                pressure = weight * math.sin(math.pi * u) ** 0.65
        grain = 1.0 + 0.28 * math.sin(math.tau * (98 * t + 110 * t * t))
        samples.append(0.32 * (high - low) * pressure * grain)
    return samples


def build_all_sfx() -> list[str]:
    SFX_DIR.mkdir(parents=True, exist_ok=True)
    generated: dict[str, list[float]] = {
        "sfx_alchemy.wav": _alchemy(),
        "sfx_forge.wav": _forge(),
        "sfx_quill.wav": _quill(),
        "sfx_cursor.wav": _tone(0.055, 620, 740, "triangle", 0.30, 0.004, 0.03),
        "sfx_confirm.wav": _concat(
            _tone(0.055, 523.25, 523.25, "triangle", 0.38, 0.004, 0.02),
            _tone(0.095, 783.99, 820.0, "triangle", 0.38, 0.004, 0.06),
        ),
        "sfx_cancel.wav": _tone(0.09, 440, 260, "triangle", 0.32, 0.004, 0.05),
        "sfx_page_turn.wav": _mix(
            _tone(0.11, 900, 350, "noise", 0.14, 0.01, 0.07),
            _tone(0.09, 320, 480, "sine", 0.12, 0.01, 0.06),
        ),
        "sfx_toast.wav": _concat(
            _tone(0.07, 659.25, 659.25, "triangle", 0.35, 0.004, 0.02),
            _tone(0.07, 880.0, 880.0, "triangle", 0.35, 0.004, 0.02),
            _tone(0.16, 1046.5, 1046.5, "sine", 0.35, 0.004, 0.11),
        ),
        "sfx_type_raine.wav": _tone(0.032, 540, 580, "triangle", 0.18, 0.003, 0.018),
        "sfx_type_hilda.wav": _tone(0.034, 430, 470, "triangle", 0.20, 0.003, 0.018),
        "sfx_type_narrator.wav": _tone(0.028, 360, 340, "sine", 0.16, 0.003, 0.016),
        "sfx_shield_hit.wav": _mix(
            _tone(0.12, 920, 420, "square", 0.22, 0.002, 0.09),
            _tone(0.09, 1380, 980, "triangle", 0.30, 0.002, 0.06),
        ),
        "sfx_shield_break.wav": _mix(
            _tone(0.28, 1200, 180, "noise", 0.36, 0.003, 0.22),
            _concat(
                _tone(0.07, 1318.5, 987.8, "square", 0.24, 0.002, 0.03),
                _tone(0.19, 1567.98, 523.25, "triangle", 0.36, 0.003, 0.14),
            ),
        ),
        "sfx_boost_up.wav": _concat(
            _tone(0.055, 440.0, 554.37, "triangle", 0.34, 0.003, 0.015),
            _tone(0.055, 554.37, 659.25, "triangle", 0.36, 0.003, 0.015),
            _tone(0.12, 659.25, 880.0, "sine", 0.40, 0.003, 0.08),
        ),
    }
    paths: list[str] = []
    for name, samples in generated.items():
        p = SFX_DIR / name
        _write_wav(p, samples)
        paths.append(f"assets/audio/sfx/{name}")
    return paths


if __name__ == "__main__":
    for rel in sorted(build_all_sfx()):
        print(f"Synthesized {rel}")
