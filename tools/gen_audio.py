"""Generates every sound effect of DEEP procedurally (self-made, no third-party
audio). Run: python3 tools/gen_audio.py  -> writes assets/audio/*.wav
Loops are built with FFT filtering on a circular buffer, so they loop seamlessly.
"""
import os
import wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
rng = np.random.default_rng(7)


def save(name, x, peak=0.8):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def shaped_noise(n, shape):
    """Periodic noise with a spectral magnitude given by shape(freqs)."""
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    return np.fft.irfft(spec * shape(f), n)


def band(lo, hi, slope=2.0):
    def s(f):
        f = np.maximum(f, 1.0)
        return 1.0 / (1 + (lo / f) ** (2 * slope)) / (1 + (f / hi) ** (2 * slope))
    return s


def oneshot_noise(sec, lo, hi):
    n = int(sec * SR)
    return shaped_noise(n, band(lo, hi))


def env(t, attack, decay):
    return np.minimum(t / max(attack, 1e-4), 1.0) * np.exp(-np.maximum(t - attack, 0) / decay)


def bubbles(sec, count, lo=300, hi=1100, start=0.0, spread=None):
    t = t_axis(sec)
    out = np.zeros_like(t)
    spread = spread or sec
    for _ in range(count):
        t0 = start + rng.uniform(0, spread)
        f0 = rng.uniform(lo, hi)
        dur = rng.uniform(0.03, 0.09)
        tt = t - t0
        m = (tt >= 0) & (tt < dur * 4)
        tt = tt[m]
        f = f0 * (1 + tt / dur * 0.6)  # bubbles chirp upward
        out[m] += np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-tt / dur) * rng.uniform(0.3, 1.0)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    loop = 8.0
    n = int(loop * SR)
    t = t_axis(loop)

    # Underwater ambience: deep pressure rumble with slow swells.
    rumble = shaped_noise(n, lambda f: 1 / np.maximum(f, 20) ** 1.2 * (f < 450))
    swell = 0.7 + 0.3 * np.sin(2 * np.pi * t / loop * 2) * np.sin(2 * np.pi * t / loop * 3 + 1)
    hiss = shaped_noise(n, band(1500, 5000)) * 0.03
    save("amb_under", rumble * swell + hiss * swell, 0.6)

    # Surface: waves breaking and lapping.
    waves = shaped_noise(n, band(250, 2500, 1.0))
    wenv = (0.35 + 0.65 * np.maximum(0, np.sin(2 * np.pi * t / loop * 3)) ** 2)
    lap = shaped_noise(n, band(80, 400)) * (0.5 + 0.5 * np.sin(2 * np.pi * t / loop * 5))
    save("amb_surface", waves * wenv + lap * 0.8, 0.6)

    # Deep drone (dread layer, volume follows depth). Integer cycles per loop.
    drone = (np.sin(2 * np.pi * 55 * t) + np.sin(2 * np.pi * 55.5 * t)
             + 0.6 * np.sin(2 * np.pi * 82.375 * t + np.sin(2 * np.pi * t / loop) * 2)
             + 0.25 * np.sin(2 * np.pi * 110.125 * t))
    drone *= 0.6 + 0.4 * np.sin(2 * np.pi * t / loop * 1)
    drone += shaped_noise(n, lambda f: (f > 30) * (f < 160) * 1.0) * 0.6
    save("drone", drone, 0.6)

    # Regulator breathing cycle (inhale hiss, pause, exhale with bubbles).
    cyc = 4.5
    tb = t_axis(cyc)
    inhale = oneshot_noise(cyc, 2000, 7000)
    ie = np.clip(np.sin(np.pi * np.clip(tb / 1.1, 0, 1)), 0, 1) ** 1.5
    ex_t = tb - 1.6
    ee = np.where((ex_t > 0) & (ex_t < 1.9), np.sin(np.pi * np.clip(ex_t / 1.9, 0, 1)), 0)
    exhale = oneshot_noise(cyc, 120, 700) * ee * 0.8
    bub = bubbles(cyc, 70, 250, 900, start=1.65, spread=1.8) * 0.5
    save("breath", inhale * ie * 0.55 + exhale + bub, 0.7)

    # Heartbeat (low oxygen).
    th = t_axis(1.0)
    beat = np.zeros_like(th)
    for t0, a in ((0.0, 1.0), (0.28, 0.7)):
        tt = np.maximum(th - t0, 0)
        beat += a * np.sin(2 * np.pi * 48 * tt) * env(tt, 0.01, 0.09) * (th >= t0)
    save("heartbeat", beat, 0.9)

    def chime(notes, dur, step):
        tt = t_axis(dur)
        out = np.zeros_like(tt)
        for i, f in enumerate(notes):
            x = tt - i * step
            m = x >= 0
            e = env(x[m], 0.005, 0.25)
            out[m] += (np.sin(2 * np.pi * f * x[m]) + 0.3 * np.sin(2 * np.pi * f * 2.01 * x[m])
                       + 0.1 * np.sin(2 * np.pi * f * 3.02 * x[m])) * e
        return out

    save("pickup", chime([659.25, 987.77], 0.7, 0.07), 0.55)
    save("coin", chime([783.99, 1046.5, 1318.5], 0.9, 0.06), 0.55)

    th = t_axis(0.5)
    thud = np.sin(2 * np.pi * 70 * th * (1 - th * 0.6)) * env(th, 0.003, 0.08)
    save("hurt", thud + oneshot_noise(0.5, 200, 2000) * env(th, 0.002, 0.05) * 0.6, 0.85)

    ts = t_axis(1.0)
    splash = oneshot_noise(1.0, 400, 6000) * env(ts, 0.01, 0.18) + bubbles(1.0, 25, 400, 1400, 0.05, 0.5) * 0.4
    save("splash", splash, 0.6)

    tg = t_axis(0.7)
    gasp = oneshot_noise(0.7, 500, 2200) * np.sin(np.pi * np.clip(tg / 0.55, 0, 1)) ** 2
    save("gasp", gasp, 0.5)

    tc = t_axis(0.08)
    click = oneshot_noise(0.08, 1500, 8000) * env(tc, 0.0005, 0.008) + np.sin(2 * np.pi * 2200 * tc) * env(tc, 0.0005, 0.01)
    save("click", click, 0.5)

    tz = t_axis(0.8)
    save("hiss", oneshot_noise(0.8, 3000, 9000) * env(tz, 0.02, 0.3), 0.45)

    tk = t_axis(1.6)
    clank = sum(a * np.sin(2 * np.pi * f * tk) * env(tk, 0.002, d)
                for f, a, d in ((180, 1, 0.5), (433, 0.6, 0.35), (721, 0.4, 0.25), (1187, 0.25, 0.15)))
    save("hatch", clank + oneshot_noise(1.6, 100, 600) * env(tk, 0.001, 0.05), 0.7)

    # Sonar beacon: a deep boom and a ringing ping with long echoes.
    ts = t_axis(4.0)
    ping = np.zeros_like(ts)
    for k, (delay, gain) in enumerate(((0.0, 1.0), (0.45, 0.45), (0.95, 0.22), (1.5, 0.1))):
        tt = np.maximum(ts - delay, 0.0)
        f = 1150 - 180 * np.minimum(tt / 0.6, 1.0)
        tone = np.sin(2 * np.pi * np.cumsum(f) / SR)
        ping += gain * tone * env(tt, 0.004, 0.55) * (ts >= delay)
    boom = np.sin(2 * np.pi * 48 * ts) * env(ts, 0.01, 0.9) + oneshot_noise(4.0, 30, 220) * env(ts, 0.02, 0.6) * 0.6
    save("sonar", ping * 0.7 + boom, 0.75)

    # Ship's bell (the lobby pier): a bronze strike with inharmonic partials.
    tb = t_axis(3.5)
    bell = sum(a * np.sin(2 * np.pi * f * tb) * env(tb, 0.002, d)
               for f, a, d in ((523, 1.0, 1.6), (1046 * 1.003, 0.5, 1.1), (1250, 0.45, 0.8),
                               (1567, 0.3, 0.6), (2093 * 0.997, 0.2, 0.4), (262, 0.35, 2.0)))
    bell = bell + oneshot_noise(3.5, 2000, 8000) * env(tb, 0.0005, 0.01) * 0.5
    save("bell", bell, 0.6)


if __name__ == "__main__":
    main()
