"""Generate a seamless 1-second RC electric-motor whine for Race mode."""

from pathlib import Path
import wave

import numpy as np

SAMPLE_RATE = 44100
DURATION = 1.0
BASE_HZ = 260.0  # all components are whole Hz per second, so the loop is seamless

out = Path(__file__).resolve().parents[1] / "native" / "quest-viewer" / "audio" / "rc_motor.wav"
out.parent.mkdir(parents=True, exist_ok=True)

n = int(SAMPLE_RATE * DURATION)
t = np.arange(n, dtype=np.float64) / SAMPLE_RATE

# Brushless motor + gearbox: strong fundamental, a few harmonics and a high
# gear-mesh whine. The pitch is later shifted up/down by AudioStreamPlayer.
signal = np.zeros(n, dtype=np.float64)
for harmonic, amplitude, phase in (
    (1, 0.46, 0.0),
    (2, 0.30, 0.7),
    (3, 0.20, 1.4),
    (4, 0.13, 2.1),
    (5, 0.085, 0.3),
    (6, 0.065, 2.8),
    (8, 0.045, 1.1),
    (10, 0.032, 0.9),
):
    signal += amplitude * np.sin(2.0 * np.pi * BASE_HZ * harmonic * t + phase)

# Slight motor "grit" that also loops exactly once per second.
for freq, amplitude in ((13, 0.10), (28, 0.07), (43, 0.04)):
    signal *= 1.0 + amplitude * np.sin(2.0 * np.pi * freq * t + 0.5)

signal /= np.max(np.abs(signal))
# Keep headroom and avoid a harsh loud whine in the headset.
signal *= 0.72
pcm = np.clip(signal * 32767.0, -32768, 32767).astype(np.int16)

with wave.open(str(out), "wb") as f:
    f.setnchannels(1)
    f.setsampwidth(2)
    f.setframerate(SAMPLE_RATE)
    f.writeframes(pcm.tobytes())

print(out)
