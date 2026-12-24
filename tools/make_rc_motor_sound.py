"""Generate a seamless 1-second RC electric-motor whine for Race mode."""

from pathlib import Path
import wave

import numpy as np

SAMPLE_RATE = 44100
DURATION = 1.0
BASE_HZ = 180.0  # all components are whole Hz per second, so the loop is seamless

out = Path(__file__).resolve().parents[1] / "native" / "quest-viewer" / "audio" / "rc_motor.wav"
out.parent.mkdir(parents=True, exist_ok=True)

n = int(SAMPLE_RATE * DURATION)
t = np.arange(n, dtype=np.float64) / SAMPLE_RATE

# Brushless motor + gearbox: strong fundamental, a few harmonics and a high
# gear-mesh whine. The pitch is later shifted up/down by AudioStreamPlayer.
signal = np.zeros(n, dtype=np.float64)
for harmonic, amplitude, phase in (
    (1, 0.60, 0.0),
    (2, 0.24, 0.7),
    (3, 0.11, 1.4),
    (4, 0.050, 2.1),
    (5, 0.022, 0.3),
    (6, 0.012, 2.8),
):
    signal += amplitude * np.sin(2.0 * np.pi * BASE_HZ * harmonic * t + phase)

# Soft motor "grit" that also loops exactly once per second.
for freq, amplitude in ((11, 0.045), (23, 0.025)):
    signal *= 1.0 + amplitude * np.sin(2.0 * np.pi * freq * t + 0.5)

signal /= np.max(np.abs(signal))
# Keep headroom; this sample should sit well below the old V8 rumble.
signal *= 0.55
pcm = np.clip(signal * 32767.0, -32768, 32767).astype(np.int16)

with wave.open(str(out), "wb") as f:
    f.setnchannels(1)
    f.setsampwidth(2)
    f.setframerate(SAMPLE_RATE)
    f.writeframes(pcm.tobytes())

print(out)
