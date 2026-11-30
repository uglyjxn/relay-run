"""Tiny numpy synth toolkit for Relay Run audio. Everything here is original, generated from maths."""
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
import wave, struct

SR = 44100
RNG = np.random.default_rng(7)


def T(d):
    return np.arange(int(round(d * SR))) / SR


def n(d):
    return int(round(d * SR))


def midi(m):
    return 440.0 * 2 ** ((m - 69) / 12)


# ------------------------------------------------------------------ oscillators
def phase_of(freq, d):
    """freq: scalar or array (per-sample). Returns cumulative phase in cycles."""
    N = n(d)
    f = np.broadcast_to(np.asarray(freq, dtype=float), (N,)) if np.ndim(freq) == 0 else np.asarray(freq, float)[:N]
    return np.cumsum(f) / SR


def sine(freq, d, ph0=0.0):
    return np.sin(2 * np.pi * (phase_of(freq, d) + ph0))


def additive(freq, d, amps, inharm=0.0, decays=None):
    """Band-limited additive tone. amps[k-1] for harmonic k. decays[k-1] = exp decay rate per harmonic."""
    ph = phase_of(freq, d)
    t = T(d)[: len(ph)]
    f0 = float(np.max(np.atleast_1d(freq)))
    out = np.zeros(len(ph))
    for k, a in enumerate(amps, start=1):
        mult = k * np.sqrt(1 + inharm * k * k)
        if f0 * mult >= SR * 0.45 or a == 0:
            continue
        s = a * np.sin(2 * np.pi * ph * mult + k * 1.3)
        if decays is not None:
            s *= np.exp(-t * decays[k - 1])
        out += s
    return out


def saw(freq, d, nh=40):
    return additive(freq, d, [1.0 / k for k in range(1, nh + 1)]) * 0.6


def square(freq, d, nh=30):
    return additive(freq, d, [(1.0 / k if k % 2 else 0) for k in range(1, nh + 1)]) * 0.8


def noise(d):
    return RNG.uniform(-1, 1, n(d))


# ------------------------------------------------------------------ envelopes
def env_exp(d, decay, attack=0.002):
    t = T(d)
    a = np.clip(t / max(attack, 1e-5), 0, 1)
    return a * np.exp(-t * decay)


def env_adsr(d, a=0.01, dcy=0.1, s=0.7, r=0.1):
    N = n(d)
    t = T(d)
    e = np.ones(N) * s
    e[t < a] = t[t < a] / a
    m = (t >= a) & (t < a + dcy)
    e[m] = 1 - (1 - s) * (t[m] - a) / dcy
    rel_start = max(d - r, a)
    m2 = t >= rel_start
    e[m2] *= np.clip(1 - (t[m2] - rel_start) / r, 0, 1)
    return e


def fade(x, fin=0.002, fout=0.01):
    x = x.copy()
    a, b = n(fin), n(fout)
    if a:
        x[:a] *= np.linspace(0, 1, a)
    if b:
        x[-b:] *= np.linspace(1, 0, b)
    return x


# ------------------------------------------------------------------ filters
def lp(x, fc, order=2):
    fc = min(fc, SR * 0.45)
    return sosfilt(butter(order, fc, "low", fs=SR, output="sos"), x)


def hp(x, fc, order=2):
    return sosfilt(butter(order, fc, "high", fs=SR, output="sos"), x)


def bp(x, lo, hi, order=2):
    hi = min(hi, SR * 0.45)
    return sosfilt(butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def lp_sweep(x, f_start, f_end, q=0.7):
    """Time-varying state-variable lowpass (per-sample loop, fine for short sounds)."""
    N = len(x)
    fc = np.geomspace(f_start, f_end, N) if np.ndim(f_end) == 0 else f_end
    out = np.zeros(N)
    low = band = 0.0
    damp = 1.0 / q
    for i in range(N):
        f = 2 * np.sin(np.pi * min(fc[i], SR * 0.2) / SR)
        high = x[i] - low - damp * band
        band += f * high
        low += f * band
        out[i] = low
    return out


def bp_sweep(x, f_start, f_end, q=4.0):
    N = len(x)
    fc = np.geomspace(f_start, f_end, N)
    out = np.zeros(N)
    low = band = 0.0
    damp = 1.0 / q
    for i in range(N):
        f = 2 * np.sin(np.pi * min(fc[i], SR * 0.2) / SR)
        high = x[i] - low - damp * band
        band += f * high
        low += f * band
        out[i] = band
    return out


# ------------------------------------------------------------------ fx
def drive(x, amt=2.0):
    return np.tanh(x * amt) / np.tanh(amt)


def mix(*parts):
    L = max(len(p) for p in parts)
    out = np.zeros(L)
    for p in parts:
        out[: len(p)] += p
    return out


def place(buf, x, at):
    i = n(at)
    if i >= len(buf):
        return
    m = min(len(x), len(buf) - i)
    buf[i : i + m] += x[:m]


def reverb_ir(d=1.6, decay=3.5, seed=3, hf=5000, stereo=True):
    r = np.random.default_rng(seed)
    t = T(d)
    chans = []
    for c in range(2 if stereo else 1):
        x = r.normal(0, 1, len(t)) * np.exp(-t * decay)
        x = lp(x, hf)
        x[: n(0.012)] = 0  # predelay
        x /= np.sqrt(np.sum(x**2))
        chans.append(x)
    return chans


def reverb_mono(x, wet=0.2, d=0.8, decay=6.0, hf=6000):
    ir = reverb_ir(d, decay, stereo=False, hf=hf)[0]
    y = fftconvolve(x, ir)[: len(x) + n(d)]
    out = np.zeros(len(y))
    out[: len(x)] += x
    return out * (1 - wet * 0.3) + y * wet


def normalize(x, peak=0.89):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def trim_tail(x, thresh=1e-4):
    idx = np.where(np.abs(x) > thresh)[0]
    if len(idx) == 0:
        return x
    return fade(x[: idx[-1] + 1], 0, 0.005)


def write_wav(path, x, stereo=False):
    x = np.asarray(x)
    if stereo:
        data = np.stack(x, axis=1)
    else:
        data = x
    data = np.clip(data, -1, 1)
    pcm = (data * 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2 if stereo else 1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
