"""Small DSP kit for the Last Stand sound bank (0.44).

Everything works on mono float32 numpy arrays at SR. Sources are CC0 recordings (see SOURCES.md),
decoded with ffmpeg so .ogg / .wav / .mp3 / .flac all work.
"""
from __future__ import annotations

import subprocess
from pathlib import Path

import numpy as np
from scipy import signal

SR = 44100


def load(path: str | Path) -> np.ndarray:
    """Decode any audio file to mono float32 at SR."""
    out = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"],
        check=True, capture_output=True).stdout
    return np.frombuffer(out, dtype=np.float32).copy()


def save(path: str | Path, x: np.ndarray) -> None:
    import soundfile as sf
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    sf.write(str(path), np.clip(x, -1.0, 1.0), SR, subtype="PCM_16")


def db(x: float) -> float:
    return 10 ** (x / 20.0)


def trim(x: np.ndarray, thresh_db: float = -50.0, pre_ms: float = 2.0) -> np.ndarray:
    """Cut silence at both ends (keeps a few ms before the onset)."""
    if x.size == 0:
        return x
    env = np.abs(x)
    th = env.max() * db(thresh_db)
    idx = np.nonzero(env > th)[0]
    if idx.size == 0:
        return x[:0]
    a = max(0, idx[0] - int(pre_ms * SR / 1000))
    return x[a: idx[-1] + 1]


def cut(x: np.ndarray, start: float = 0.0, length: float | None = None) -> np.ndarray:
    a = int(start * SR)
    b = len(x) if length is None else a + int(length * SR)
    return x[a:b]


def fade(x: np.ndarray, fin_ms: float = 1.0, fout_ms: float = 30.0, curve: float = 2.0) -> np.ndarray:
    x = x.copy()
    n_in = min(len(x), int(fin_ms * SR / 1000))
    n_out = min(len(x), int(fout_ms * SR / 1000))
    if n_in > 0:
        x[:n_in] *= np.linspace(0.0, 1.0, n_in) ** 1.0
    if n_out > 0:
        x[-n_out:] *= np.linspace(1.0, 0.0, n_out) ** curve
    return x


def decay(x: np.ndarray, tau: float) -> np.ndarray:
    """Exponential tail shortener (tau in seconds): tames long room tails."""
    t = np.arange(len(x)) / SR
    return x * np.exp(-t / tau)


def hp(x: np.ndarray, hz: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, hz, "highpass", fs=SR, output="sos")
    return signal.sosfilt(sos, x).astype(np.float32)


def lp(x: np.ndarray, hz: float, order: int = 2) -> np.ndarray:
    sos = signal.butter(order, hz, "lowpass", fs=SR, output="sos")
    return signal.sosfilt(sos, x).astype(np.float32)


def shelf_cut_harsh(x: np.ndarray, hz: float = 3500.0, gain_db: float = -4.0) -> np.ndarray:
    """Gentle presence dip so recordings never get piercing (jan: no earrape)."""
    lo = lp(x, hz, 1)
    return (lo + (x - lo) * db(gain_db)).astype(np.float32)


def pitch(x: np.ndarray, ratio: float) -> np.ndarray:
    """Varispeed pitch (tape style: higher = shorter)."""
    if abs(ratio - 1.0) < 1e-4:
        return x
    n = int(len(x) / ratio)
    return signal.resample(x, n).astype(np.float32)


def mix(*layers: tuple[np.ndarray, float, float]) -> np.ndarray:
    """layers: (signal, gain_db, offset_s)."""
    n = max(int(o * SR) + len(s) for s, _, o in layers)
    out = np.zeros(n, np.float32)
    for s, g, o in layers:
        a = int(o * SR)
        out[a:a + len(s)] += s * db(g)
    return out


def soft_clip(x: np.ndarray, drive_db: float = 0.0) -> np.ndarray:
    return np.tanh(x * db(drive_db)).astype(np.float32)


def loudness(x: np.ndarray, win_ms: float = 60.0) -> float:
    """Peak short-term RMS in dB (what a short game sound 'feels' like)."""
    n = max(1, int(win_ms * SR / 1000))
    if len(x) < n:
        return 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-9)
    c = np.convolve(x ** 2, np.ones(n) / n, mode="valid")
    return float(10 * np.log10(c.max() + 1e-12))


def level(x: np.ndarray, target_db: float, peak_ceiling_db: float = -1.0) -> np.ndarray:
    """Set peak short-term loudness to target, then keep the sample peak under the ceiling."""
    y = x * db(target_db - loudness(x))
    pk = np.abs(y).max() + 1e-9
    ceil = db(peak_ceiling_db)
    if pk > ceil:
        y = y * (ceil / pk)
    return y.astype(np.float32)
