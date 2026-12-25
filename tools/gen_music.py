"""Generates DEEP's music loops procedurally (self-made, no third-party audio).
Run: python3 tools/gen_music.py  -> writes assets/music/*.ogg

Every track is a stereo loop built on a circular buffer: notes, swells and
the reverb tail that run past the end wrap round to the start (the reverb
is a circular convolution), so each one loops without a seam. A track has
layers (pads, choir, plucked arpeggios, bells, sub bass, drums, noise
swells) that come and go in sections over the loop, so a minute and a half
of music does not sound like the same eight bars.

Needs numpy and soundfile (pip install soundfile) for Ogg Vorbis.
"""
import os
import subprocess
import numpy as np
import soundfile as sf

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "music")
TABLE = 4096


# ---------------------------------------------------------------- basics

def note(name):
    """'A4' -> Hz. Sharps with #, flats with b."""
    names = {"C": -9, "D": -7, "E": -5, "F": -4, "G": -2, "A": 0, "B": 2}
    n = names[name[0]]
    i = 1
    if name[i] == "#":
        n += 1
        i += 1
    elif name[i] == "b":
        n -= 1
        i += 1
    return 440.0 * 2 ** ((n + (int(name[i:]) - 4) * 12) / 12)


class Track:
    """A stereo circular buffer of `sec` seconds."""

    def __init__(self, sec, seed):
        self.n = int(sec * SR)
        self.L = np.zeros(self.n)
        self.R = np.zeros(self.n)
        self.rng = np.random.default_rng(seed)
        self.sec = sec

    def add(self, start_s, sig, pan=0.0, gain=1.0):
        """Adds a mono signal at a time (seconds), panned -1..1, wrapping."""
        idx = (np.arange(len(sig)) + int(start_s * SR)) % self.n
        l = np.cos((pan + 1) * np.pi / 4) * gain
        r = np.sin((pan + 1) * np.pi / 4) * gain
        np.add.at(self.L, idx, sig * l)
        np.add.at(self.R, idx, sig * r)

    def add_stereo(self, L, R, gain=1.0):
        self.L += L * gain
        self.R += R * gain

    def t(self):
        return np.arange(self.n) / SR

    def section(self, centres, width):
        """A circular envelope over the loop: 1 near each centre (fraction of
        the loop), fading out over `width` (fraction)."""
        x = np.arange(self.n) / self.n
        env = np.zeros(self.n)
        for c in centres:
            d = np.abs(((x - c + 0.5) % 1.0) - 0.5)
            env = np.maximum(env, np.clip(1.0 - d / width, 0.0, 1.0))
        return 0.5 - 0.5 * np.cos(np.pi * env)


def lowpass(x, hz, slope=2.0):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1.0 / (1.0 + (f / hz) ** (2 * slope))
    return np.fft.irfft(spec, len(x))


def highpass(x, hz, slope=2.0):
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    spec *= 1.0 - 1.0 / (1.0 + (f / max(hz, 1.0)) ** (2 * slope))
    return np.fft.irfft(spec, len(x))


# ---------------------------------------------------------------- wavetables

def _table(weights):
    ph = np.arange(TABLE) / TABLE * 2 * np.pi
    w = np.zeros(TABLE)
    for k, a in enumerate(weights, start=1):
        w += a * np.sin(k * ph)
    return w / np.max(np.abs(w))


def _formant(k_count, f0, formants):
    """Harmonic weights shaped by vowel formants (for a choir-like voice)."""
    ws = []
    for k in range(1, k_count + 1):
        fk = k * f0
        a = 0.0
        for fc, bw, g in formants:
            a += g / (1.0 + ((fk - fc) / bw) ** 2)
        ws.append(a / k ** 0.3)
    return ws


H = 40
TABLES = {
    "saw": _table([1.0 / k for k in range(1, H + 1)]),
    "soft": _table([1.0 / k ** 2 for k in range(1, H + 1)]),
    "hollow": _table([(1.0 / k if k % 2 else 0.12 / k) for k in range(1, H + 1)]),
    "organ": _table([1.0, 0.5, 0.0, 0.3, 0.0, 0.0, 0.0, 0.15]),
    # Vowels for a 150 Hz voice; good enough over a couple of octaves.
    "ah": _table(_formant(H, 150.0, [(750, 110, 1.0), (1200, 140, 0.6), (2500, 200, 0.25)])),
    "oo": _table(_formant(H, 150.0, [(320, 80, 1.0), (800, 100, 0.45), (2300, 220, 0.08)])),
}


def osc(table, freq, sec, rng, vib=0.0, vib_rate=4.8, drift=0.0):
    """A wavetable oscillator; freq may be a number or an array."""
    n = int(round(sec * SR))
    t = np.arange(n) / SR
    f = np.full(n, float(freq)) if np.isscalar(freq) else freq
    ph0 = rng.uniform(0, 1)
    if vib:
        f = f * (1 + vib * np.sin(2 * np.pi * vib_rate * t + rng.uniform(0, 6.28)))
    if drift:
        f = f * (1 + drift * np.sin(2 * np.pi * 0.13 * t + rng.uniform(0, 6.28)))
    ph = (ph0 + np.cumsum(f) / SR) % 1.0
    return TABLES[table][(ph * TABLE).astype(np.int64) % TABLE]


def env_ad(n, attack, release):
    t = np.arange(n) / SR
    length = n / SR
    e = np.ones(n)
    a = t < attack
    e[a] = 0.5 - 0.5 * np.cos(np.pi * t[a] / attack)
    b = t > length - release
    e[b] = 0.5 - 0.5 * np.cos(np.pi * (length - t[b]) / release)
    return e


# ---------------------------------------------------------------- instruments

def pad(tr, progression, sec_each, table="saw", octave_gain=0.0, gain=1.0, cutoff=1800.0,
        spread=0.7, detune=0.006, fade=None, sections=None, vib=0.0):
    """Chord pads: three detuned voices per note, spread across the stereo
    field, crossfading from chord to chord round the loop."""
    fade = fade or sec_each * 0.45
    L = np.zeros(tr.n)
    R = np.zeros(tr.n)
    sub = Track(tr.sec, int(tr.rng.integers(1 << 30)))
    count = max(len(progression), int(round(tr.sec / sec_each)))
    for i in range(count):
        ch = list(progression[i % len(progression)])
        if (i // len(progression)) % 2 == 1 and len(ch) > 2:
            # The second time round the top note goes up an octave: a new voicing.
            top = ch[-1]
            ch[-1] = top[:-1] + str(int(top[-1]) + 1)
        start = i * sec_each - fade / 2
        length = sec_each + fade
        n = int(round(length * SR))
        e = env_ad(n, fade, fade)
        for j, nm in enumerate(ch):
            f = note(nm)
            for d in (-detune, 0.0, detune):
                pan = spread * (((j + 0.5) / len(ch)) * 2 - 1) * 0.7 + d / detune * 0.3 * spread if detune else 0.0
                sig = osc(table, f * (1 + d), length, tr.rng, vib=vib, drift=0.0015)
                if octave_gain:
                    sig = sig + octave_gain * osc(table, f * 2 * (1 + d), length, tr.rng, drift=0.002)
                sub.add(start, sig * e / (len(ch) * 3), pan)
    L, R = lowpass(sub.L, cutoff), lowpass(sub.R, cutoff)
    if sections is not None:
        L, R = L * sections, R * sections
    tr.add_stereo(L, R, gain)


def breathe(tr, layer_gain, rate_cycles, lo_cut, hi_cut, L, R):
    """Mixes a dark and a bright copy with a slow circular LFO."""
    t = np.arange(tr.n) / tr.n
    lfo = 0.5 - 0.5 * np.cos(2 * np.pi * t * rate_cycles)
    dl, dr = lowpass(L, lo_cut), lowpass(R, lo_cut)
    bl, br = lowpass(L, hi_cut), lowpass(R, hi_cut)
    tr.add_stereo(dl * (1 - lfo) + bl * lfo, dr * (1 - lfo) + br * lfo, layer_gain)


def pluck(f, sec, bright=0.6, decay=1.2):
    """A plucked string: harmonics that die away faster the higher they are."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k in range(1, 14):
        if f * k > 9000:
            break
        a = bright ** (k - 1) / k ** 0.5
        out += a * np.sin(2 * np.pi * f * k * t * (1 + 0.0004 * k * k)) * np.exp(-t * k ** 0.8 / decay)
    out *= np.minimum(t / 0.003, 1.0)
    return out


def fm_bell(f, sec, ratio=3.5, index=2.5, decay=2.0):
    n = int(sec * SR)
    t = np.arange(n) / SR
    mod_env = np.exp(-t / (decay * 0.35))
    sig = np.sin(2 * np.pi * f * t + index * mod_env * np.sin(2 * np.pi * f * ratio * t))
    return sig * np.minimum(t / 0.002, 1.0) * np.exp(-t / decay)


def thump(f0=55.0, sec=1.2, drop=2.2, noise=0.25, rng=None, decay=0.35):
    """A soft low drum: a sine that falls in pitch, with a breath of noise."""
    n = int(sec * SR)
    t = np.arange(n) / SR
    f = f0 * (1 + drop * np.exp(-t / 0.04))
    sig = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay)
    if noise and rng is not None:
        nz = lowpass(rng.standard_normal(n), 900) * np.exp(-t / 0.05)
        sig += noise * nz / (np.max(np.abs(nz)) or 1)
    return sig * np.minimum(t / 0.002, 1.0)


def click(rng, sec=0.12, hz=2400.0, decay=0.02):
    n = int(sec * SR)
    t = np.arange(n) / SR
    s = np.sin(2 * np.pi * hz * t) * np.exp(-t / decay)
    s += 0.4 * highpass(rng.standard_normal(n), 2000) * np.exp(-t / (decay * 0.5))
    return s


def shaker(rng, sec=0.15):
    n = int(sec * SR)
    t = np.arange(n) / SR
    return highpass(rng.standard_normal(n), 5000) * np.exp(-t / 0.035) * np.minimum(t / 0.01, 1)


def arp(tr, progression, sec_each, bpm, pattern, octave=1, gain=0.3, bright=0.55, decay=1.0,
        sections=None, swing=0.0, prob=1.0, pan_walk=0.6):
    """Plucked arpeggios over the chords, on a 16th grid."""
    step = 60.0 / bpm / 4
    sub = Track(tr.sec, int(tr.rng.integers(1 << 30)))
    total = tr.sec
    s = 0
    while s * step < total:
        tm = s * step + (swing * step if s % 2 else 0.0)
        ci = int(tm // sec_each) % len(progression)
        p = pattern[s % len(pattern)]
        if p is not None and tr.rng.random() < prob:
            ch = progression[ci]
            nm = ch[p % len(ch)]
            f = note(nm) * 2 ** (octave + p // len(ch))
            pan = pan_walk * np.sin(s * 0.37)
            sub.add(tm, pluck(f, decay * 2.5, bright, decay) * tr.rng.uniform(0.7, 1.0), pan)
        s += 1
    L, R = sub.L, sub.R
    if sections is not None:
        L, R = L * sections, R * sections
    tr.add_stereo(L, R, gain)


def bells(tr, scale, every, jitter, gain, ratio=3.5, index=2.0, decay=2.0, sections=None):
    sub = Track(tr.sec, int(tr.rng.integers(1 << 30)))
    tm = tr.rng.uniform(0, every)
    while tm < tr.sec:
        f = note(scale[tr.rng.integers(len(scale))])
        sub.add(tm, fm_bell(f, decay * 4, ratio, index, decay) * tr.rng.uniform(0.5, 1.0), tr.rng.uniform(-0.8, 0.8))
        tm += every + tr.rng.uniform(-jitter, jitter)
    L, R = sub.L, sub.R
    if sections is not None:
        L, R = L * sections, R * sections
    tr.add_stereo(L, R, gain)


def melody(tr, scale, bpm, bars, gain, table="hollow", sections=None, octave=0, rest=0.35, cutoff=2600):
    """A slow wordless line: a motif from the scale, repeated with changes."""
    beat = 60.0 / bpm
    motif = []
    deg = tr.rng.integers(len(scale))
    for _ in range(8):
        deg = int(np.clip(deg + tr.rng.choice([-2, -1, -1, 0, 1, 1, 2]), 0, len(scale) - 1))
        motif.append(None if tr.rng.random() < rest else deg)
    lens = [tr.rng.choice([1, 2, 2, 3]) for _ in motif]
    sub = Track(tr.sec, int(tr.rng.integers(1 << 30)))
    tm = 0.0
    k = 0
    while tm < tr.sec:
        m = motif[k % len(motif)]
        ln = lens[k % len(lens)] * beat
        if m is not None:
            shift = 1 if (k // len(motif)) % 3 == 2 else 0
            nm = scale[min(m + shift, len(scale) - 1)]
            f = note(nm) * 2 ** octave
            n = int((ln + 0.8) * SR)
            sig = osc(table, f, n / SR, tr.rng, vib=0.004, vib_rate=5.0) * env_ad(n, 0.12, 0.7)
            sub.add(tm, sig, tr.rng.uniform(-0.3, 0.3))
        tm += ln
        k += 1
    L, R = lowpass(sub.L, cutoff), lowpass(sub.R, cutoff)
    if sections is not None:
        L, R = L * sections, R * sections
    tr.add_stereo(L, R, gain)


def sub_bass(tr, progression, sec_each, gain, octave=-1, sections=None):
    sub = Track(tr.sec, int(tr.rng.integers(1 << 30)))
    count = max(len(progression), int(round(tr.sec / sec_each)))
    for i in range(count):
        ch = progression[i % len(progression)]
        f = note(ch[0]) * 2 ** octave
        length = sec_each + 1.5
        n = int(round(length * SR))
        sub.add(i * sec_each - 0.75, osc("soft", f, length, tr.rng) * env_ad(n, 0.8, 0.8))
    L = lowpass(sub.L, 220)
    R = lowpass(sub.R, 220)
    if sections is not None:
        L, R = L * sections, R * sections
    tr.add_stereo(L, R, gain)


def drone(tr, f, gain, table="soft", wobble=0.003):
    loop = tr.sec
    f = round(f * loop) / loop  # whole cycles over the loop: no click at the wrap
    t = tr.t()
    for side, det in ((0, -0.5), (1, 0.5)):
        ff = f + det / loop * 2
        ph = (ff * t + side * 0.25) % 1.0
        sig = TABLES[table][(ph * TABLE).astype(np.int64) % TABLE]
        am = 0.8 + 0.2 * np.sin(2 * np.pi * t / loop * (3 + side))
        if side == 0:
            tr.L += sig * am * gain
        else:
            tr.R += sig * am * gain


def swells(tr, lo, hi, count, gain, sections=None):
    for side in (0, 1):
        spec = np.fft.rfft(tr.rng.standard_normal(tr.n))
        f = np.fft.rfftfreq(tr.n, 1 / SR)
        spec *= (f > lo) * (f < hi)
        noise = np.fft.irfft(spec, tr.n)
        x = np.arange(tr.n) / tr.n
        env = (0.5 - 0.5 * np.cos(2 * np.pi * (x * count + side * 0.1))) ** 2
        sig = noise / (np.max(np.abs(noise)) or 1.0) * env * gain
        if sections is not None:
            sig *= sections
        if side == 0:
            tr.L += sig
        else:
            tr.R += sig


def drums(tr, bpm, pattern, gain, f0=55.0, sections=None, kinds=None):
    """A drum line on a 16th grid. pattern chars: 'B' big low drum, 'b' soft
    low drum, 't' tom, 'k' click (wood block), 's' shaker, '.' rest."""
    step = 60.0 / bpm / 4
    sub = Track(tr.sec, int(tr.rng.integers(1 << 30)))
    s = 0
    while s * step < tr.sec:
        c = pattern[s % len(pattern)]
        tm = s * step
        v = tr.rng.uniform(0.8, 1.0)
        if c == "B":
            sub.add(tm, thump(f0, 1.6, 2.5, 0.3, tr.rng, 0.45) * v, 0.0)
        elif c == "b":
            sub.add(tm, thump(f0 * 1.1, 1.0, 1.8, 0.2, tr.rng, 0.3) * 0.6 * v, -0.1)
        elif c == "t":
            sub.add(tm, thump(f0 * 1.9, 0.8, 1.2, 0.15, tr.rng, 0.22) * 0.5 * v, 0.35)
        elif c == "k":
            sub.add(tm, click(tr.rng, 0.15, 1300 * tr.rng.uniform(0.95, 1.05), 0.03) * 0.25 * v, tr.rng.uniform(-0.5, 0.5))
        elif c == "s":
            sub.add(tm, shaker(tr.rng) * 0.12 * v, 0.4 * np.sin(s))
        s += 1
    L, R = sub.L, sub.R
    if sections is not None:
        L, R = L * sections, R * sections
    tr.add_stereo(L, R, gain)


# ---------------------------------------------------------------- reverb

def reverb(tr, decay=4.0, wet=0.35, damp=3500.0, pre=0.03):
    """Circular convolution with a synthetic stereo hall: the tail that runs
    past the end of the loop lands at its start, so the loop is seamless."""
    m = min(int(decay * 1.4 * SR), tr.n - 1)
    t = np.arange(m) / SR
    outs = []
    for side, x in ((0, tr.L), (1, tr.R)):
        noise = tr.rng.standard_normal(m)
        # Darker as it decays: blend a bright and a dark copy over time.
        dark = lowpass(noise, damp * 0.35)
        bright = lowpass(noise, damp)
        k = np.exp(-t / (decay * 0.3))
        ir = (bright * k + dark * (1 - k)) * np.exp(-6.9 * t / decay)
        ir[: int(pre * SR)] = 0.0
        ir /= np.sqrt(np.sum(ir ** 2))
        full = np.zeros(tr.n)
        full[:m] = ir
        y = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(full), tr.n)
        outs.append(y)
    # A little cross-feed keeps the tail wide but joined.
    yl = outs[0] * 0.85 + outs[1] * 0.15
    yr = outs[1] * 0.85 + outs[0] * 0.15
    tr.L = tr.L * (1 - wet * 0.5) + yl * wet * 3.0
    tr.R = tr.R * (1 - wet * 0.5) + yr * wet * 3.0


def save(tr, name, peak=0.6, quality=4):
    x = np.stack([tr.L, tr.R], axis=1)
    x -= x.mean(axis=0)
    # Gentle glue: a soft clip after normalising.
    x = x / (np.max(np.abs(x)) or 1.0) * 1.15
    x = np.tanh(x) / np.tanh(1.15) * peak
    # Encoded with ffmpeg's Vorbis encoder (libsndfile's can crash on long
    # files): a temporary WAV, then Ogg Vorbis at the given quality.
    tmp = os.path.join(OUT, name + ".tmp.wav")
    sf.write(tmp, x.astype(np.float32), SR, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(quality),
                    os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)
    print("wrote", name, round(tr.sec, 1), "s")


# ---------------------------------------------------------------- tracks

def track_lobby():
    tr = Track(76.8, 101)  # 96 bpm, 32 bars
    prog = [["C3", "E3", "G3", "B3"], ["A2", "E3", "G3", "C4"], ["F2", "A3", "C4", "E4"], ["G2", "D3", "B3", "E4"]]
    se = 9.6
    pad(tr, prog, se, "saw", gain=0.55, cutoff=1500)
    sub_bass(tr, prog, se, 0.35)
    arp(tr, prog, se, 96, [0, None, 2, None, 1, None, 3, None, 2, None, 0, None, 3, None, 1, None],
        octave=1, gain=0.22, bright=0.5, decay=0.9, sections=tr.section([0.25, 0.75], 0.3))
    bells(tr, ["C5", "D5", "E5", "G5", "A5", "C6"], 3.2, 1.0, 0.08, ratio=4.0, index=1.2, decay=1.6)
    melody(tr, ["C4", "D4", "E4", "G4", "A4", "C5"], 96, 32, 0.1, "hollow", tr.section([0.55], 0.3))
    reverb(tr, 3.2, 0.3)
    save(tr, "music_lobby", 0.5)


def track_z1():
    tr = Track(80.0, 102)  # 96 bpm
    prog = [["D3", "F#3", "A3", "E4"], ["B2", "F#3", "A3", "D4"], ["G2", "D3", "B3", "F#4"], ["A2", "E3", "B3", "C#4"]]
    se = 10.0
    L0, R0 = tr.L.copy(), tr.R.copy()
    pad(tr, prog, se, "hollow", octave_gain=0.25, gain=0.5, cutoff=3000, vib=0.002)
    breathe(tr, 0.0, 4, 900, 3000, L0, R0)
    sub_bass(tr, prog, se, 0.25)
    arp(tr, prog, se, 96, [0, 2, 1, 3, 2, 4, 3, 5], octave=1, gain=0.16, bright=0.45, decay=0.6,
        sections=tr.section([0.2, 0.7], 0.28), prob=0.85)
    bells(tr, ["D5", "E5", "F#5", "A5", "B5", "D6"], 2.4, 0.8, 0.07, ratio=2.0, index=1.0, decay=2.2)
    melody(tr, ["D4", "E4", "F#4", "A4", "B4", "D5"], 96, 32, 0.08, "hollow", tr.section([0.45, 0.95], 0.2), octave=1)
    swells(tr, 3000, 8000, 4, 0.03)
    reverb(tr, 4.0, 0.38)
    save(tr, "music_z1", 0.48)


def track_z2():
    tr = Track(84.0, 103)
    prog = [["E2", "B2", "G3"], ["C3", "G3", "B3", "E4"], ["A2", "E3", "C4"], ["B2", "E3", "A3", "D4"]]
    se = 10.5
    pad(tr, prog, se, "oo", gain=0.5, cutoff=1400, vib=0.003)
    drone(tr, note("E1"), 0.22)
    sub_bass(tr, prog, se, 0.3)
    arp(tr, prog, se, 64, [0, None, None, None, 2, None, None, None, 1, None, None, None, None, None, None, None],
        octave=0, gain=0.25, bright=0.35, decay=1.6, sections=tr.section([0.4, 0.9], 0.3))
    bells(tr, ["E3", "B3", "E4"], 9.0, 3.0, 0.07, ratio=1.41, index=4.0, decay=3.5)  # far metal clangs
    bells(tr, ["E5", "G5", "B5", "D6"], 5.5, 1.5, 0.05, ratio=3.0, index=1.5, decay=2.5)
    swells(tr, 60, 400, 3, 0.08)
    reverb(tr, 5.5, 0.45, damp=2500)
    save(tr, "music_z2", 0.48)


def track_z3():
    tr = Track(80.0, 104)
    prog = [["A2", "E3"], ["Bb2", "E3"], ["A2", "D3"], ["G#2", "E3"]]
    se = 10.0
    drone(tr, note("A1"), 0.3, "hollow")
    pad(tr, prog, se, "soft", octave_gain=0.3, gain=0.5, cutoff=1100)
    # Drips: high plucks, sparse, all over the stereo field.
    arp(tr, [["E6", "A6", "B6", "E7"]], 40.0, 60, [0, None, None, None, None, None, 2, None, None, None, None, 1, None, None, None, None],
        octave=-1, gain=0.12, bright=0.2, decay=0.25, prob=0.6, pan_walk=0.9)
    drums(tr, 60, "B" + "." * 31 + "b" + "." * 31, 0.25, f0=48.0, sections=tr.section([0.3, 0.8], 0.25))
    bells(tr, ["E5", "F5", "Bb5"], 7.0, 2.0, 0.05, ratio=3.47, index=2.0, decay=2.5)
    swells(tr, 80, 500, 2, 0.12)
    reverb(tr, 6.0, 0.5, damp=2000)
    save(tr, "music_z3", 0.48)


def track_z4():
    tr = Track(96.0, 105)
    drone(tr, note("D1"), 0.45, "hollow")
    pad(tr, [["D2", "A2"], ["D2", "G2"], ["D2", "A2", "E3"], ["C2", "G2"]], 24.0, "oo", gain=0.4, cutoff=700)
    swells(tr, 40, 260, 3, 0.25)
    # A slow pulse like a heartbeat far away.
    drums(tr, 52, "Bb" + "." * 14, 0.18, f0=40.0, sections=tr.section([0.5], 0.3))
    bells(tr, ["A5", "D6", "E6"], 11.0, 3.0, 0.05, ratio=2.0, index=0.8, decay=4.0)
    melody(tr, ["D3", "E3", "F3", "A3", "C4"], 40, 16, 0.07, "oo", tr.section([0.15, 0.65], 0.15), cutoff=1200)
    reverb(tr, 8.0, 0.55, damp=1500)
    save(tr, "music_z4", 0.46)


def track_z5():
    tr = Track(80.0, 106)
    prog = [["E3", "G3", "B3"], ["F3", "A3", "C4"], ["D3", "F3", "A3"], ["E3", "F3", "B3"]]
    se = 10.0
    drone(tr, note("E2"), 0.18)
    pad(tr, prog, se, "ah", gain=0.55, cutoff=2400, vib=0.005)
    drums(tr, 72, "b...k...t.k.k...b.k.....t...k...", 0.3, f0=60.0, sections=tr.section([0.35, 0.85], 0.28))
    bells(tr, ["E5", "F5", "G5", "B5", "C6", "E6"], 2.6, 0.8, 0.07, ratio=2.4, index=2.0, decay=1.6)
    melody(tr, ["E4", "F4", "G#4", "A4", "B4", "C5", "D5"], 72, 24, 0.1, "hollow", tr.section([0.6], 0.25))
    reverb(tr, 5.0, 0.42)
    save(tr, "music_z5", 0.5)


def track_kelp():
    tr = Track(80.0, 107)
    prog = [["F2", "C3", "A3", "E4"], ["G2", "D3", "B3", "E4"], ["E2", "B2", "G3", "D4"], ["F2", "C3", "G3", "B3"]]
    se = 10.0
    base_L, base_R = np.zeros(tr.n), np.zeros(tr.n)
    tmp = Track(tr.sec, 1071)
    pad(tmp, prog, se, "saw", gain=1.0, cutoff=4000, vib=0.003)
    breathe(tr, 0.5, 8, 700, 2600, tmp.L, tmp.R)  # sways with the swell
    sub_bass(tr, prog, se, 0.25)
    arp(tr, prog, se, 90, [0, None, 1, 2, None, 3, None, 1], octave=1, gain=0.16, bright=0.5, decay=0.8,
        sections=tr.section([0.3, 0.8], 0.3))
    bells(tr, ["C5", "E5", "F5", "G5", "B5", "C6"], 2.4, 0.8, 0.06, ratio=2.0, index=1.0, decay=1.6)
    swells(tr, 200, 1400, 8, 0.07)
    reverb(tr, 4.5, 0.4)
    save(tr, "music_kelp", 0.48)


def track_ice():
    tr = Track(88.0, 108)
    drone(tr, note("B1"), 0.2)
    pad(tr, [["B3", "F#4"], ["B3", "E4"], ["A3", "E4"], ["B3", "C#5"]], 11.0, "hollow", octave_gain=0.4, gain=0.4, cutoff=5000, vib=0.002)
    bells(tr, ["F#6", "B6", "C#7", "E6"], 2.0, 0.8, 0.06, ratio=4.1, index=1.2, decay=3.0)
    arp(tr, [["B5", "F#6", "C#7", "E6"]], 44.0, 80, [0, None, None, 2, None, None, 1, None, None, 3, None, None, None, None, None, None],
        octave=-1, gain=0.1, bright=0.3, decay=0.5, sections=tr.section([0.5], 0.35), prob=0.8)
    swells(tr, 1500, 6000, 3, 0.035)  # wind over the ice
    swells(tr, 60, 300, 2, 0.12)
    reverb(tr, 7.0, 0.5, damp=6000)
    save(tr, "music_ice", 0.46)


def track_rift():
    tr = Track(82.3, 109)  # 70 bpm, 24 bars
    prog = [["C2", "Gb2", "C3"], ["Db2", "G2", "Db3"], ["C2", "Gb2", "Bb2"], ["B1", "F2", "B2"]]
    se = 82.3 / 8
    drone(tr, note("C1"), 0.35, "saw")
    pad(tr, prog, se, "saw", gain=0.5, cutoff=900)
    drums(tr, 70, "B...b...B..tb...B...b...B.t.b.t.", 0.45, f0=46.0, sections=tr.section([0.25, 0.75], 0.32))
    swells(tr, 30, 180, 8, 0.25)
    bells(tr, ["C4", "Db4", "Gb4"], 6.5, 2.0, 0.05, ratio=1.41, index=3.0, decay=2.5)
    reverb(tr, 4.0, 0.38, damp=1800)
    save(tr, "music_rift", 0.52)


def track_caldera():
    tr = Track(80.0, 110)  # 84 bpm-ish
    prog = [["D3", "A3", "F4"], ["E3", "B3", "G4"], ["F3", "C4", "A4"], ["G3", "D4", "Bb4"]]
    se = 10.0
    drone(tr, note("D2"), 0.22, "saw")
    pad(tr, prog, se, "saw", octave_gain=0.2, gain=0.5, cutoff=2200, vib=0.003)
    sub_bass(tr, prog, se, 0.3)
    drums(tr, 84, "B.b.t...B.b.t.t.B.b.t...B.t.t.t.", 0.38, f0=52.0, sections=tr.section([0.4, 0.9], 0.3))
    arp(tr, prog, se, 84, [0, 1, 2, 1, 0, 2, 1, 2], octave=1, gain=0.12, bright=0.6, decay=0.5, sections=tr.section([0.65], 0.25))
    bells(tr, ["D5", "F5", "A5", "D6", "E6"], 1.8, 0.5, 0.06, ratio=2.4, index=1.5, decay=1.2)
    swells(tr, 40, 220, 4, 0.15)
    reverb(tr, 4.0, 0.36)
    save(tr, "music_caldera", 0.52)


def track_lake():
    tr = Track(96.0, 111)
    prog = [["A2", "E3", "C4"], ["G2", "D3", "Bb3"], ["F2", "C3", "A3"], ["E2", "B2", "G#3"]]
    se = 12.0
    drone(tr, note("A1"), 0.3, "hollow")
    pad(tr, prog * 2, se, "oo", gain=0.5, cutoff=1500, vib=0.006)
    bells(tr, ["A3", "E4"], 12.0, 2.0, 0.08, ratio=2.76, index=1.8, decay=5.0)  # a far tolling bell
    melody(tr, ["A3", "B3", "C4", "D4", "E4", "F4", "G#4"], 48, 16, 0.12, "ah", tr.section([0.3, 0.8], 0.2), cutoff=1800)
    swells(tr, 50, 240, 2, 0.2)
    reverb(tr, 7.5, 0.55, damp=2200)
    save(tr, "music_lake", 0.46)


def track_temple():
    tr = Track(80.0, 112)  # 72 bpm, 24 bars
    prog = [["E2", "B2", "G#3"], ["F2", "C3", "A3"], ["E2", "B2", "G#3"], ["D2", "A2", "F3"]]
    se = 10.0
    drone(tr, note("E1"), 0.3, "hollow")
    pad(tr, prog, se, "ah", gain=0.45, cutoff=1800, vib=0.004)
    drums(tr, 72, "B..k.kb.t..k.k..B..k.kb.t.k.k.kk", 0.4, f0=50.0, sections=tr.section([0.2, 0.6, 0.85], 0.18))
    drums(tr, 72, "..s...s...s...s.", 0.25)
    bells(tr, ["E5", "F5", "G#5", "B5", "C6"], 1.3, 0.3, 0.05, ratio=3.3, index=2.5, decay=0.6)
    melody(tr, ["E4", "F4", "G#4", "A4", "B4", "C5", "D5"], 72, 24, 0.09, "hollow", tr.section([0.4], 0.2), octave=-1)
    swells(tr, 35, 200, 6, 0.18)
    reverb(tr, 5.0, 0.45, damp=2500)
    save(tr, "music_temple", 0.52)


def track_safe():
    tr = Track(72.0, 113)
    prog = [["F2", "C3", "A3", "E4"], ["D2", "A2", "F3", "C4"], ["Bb1", "F2", "D3", "A3"], ["C2", "G2", "E3", "Bb3"]]
    se = 9.0
    pad(tr, prog * 2, se, "soft", octave_gain=0.3, gain=0.6, cutoff=2000)
    sub_bass(tr, prog * 2, se, 0.25)
    # A music box line on top.
    arp(tr, [["A4", "C5", "E5", "F5", "G5"]], 72.0, 80, [0, None, 2, None, 1, None, 3, None, 4, None, 2, None, 1, None, None, None],
        octave=0, gain=0.12, bright=0.25, decay=0.7, sections=tr.section([0.25, 0.75], 0.3))
    bells(tr, ["A5", "C6", "F6"], 4.0, 1.0, 0.05, ratio=4.0, index=0.8, decay=1.8)
    reverb(tr, 3.0, 0.3)
    save(tr, "music_safe", 0.44)


def track_lumen():
    tr = Track(88.0, 114)
    prog = [["G2", "D3", "B3", "F#4"], ["E2", "B2", "G3", "D4"], ["C3", "G3", "B3", "E4"], ["D3", "A3", "C4", "F#4"]]
    se = 11.0
    drone(tr, note("G1"), 0.18)
    tmp = Track(tr.sec, 1141)
    pad(tmp, prog, se, "hollow", octave_gain=0.35, gain=1.0, cutoff=5000, vib=0.004)
    breathe(tr, 0.5, 5, 900, 4000, tmp.L, tmp.R)
    pad(tr, prog, se, "ah", gain=0.25, cutoff=2500, vib=0.006, sections=tr.section([0.5], 0.3))
    arp(tr, prog, se, 100, [0, 2, 3, 1, 2, 3, 0, 3], octave=2, gain=0.09, bright=0.4, decay=0.4, prob=0.7, sections=tr.section([0.2, 0.75], 0.25))
    bells(tr, ["B5", "D6", "F#6", "G6", "A6"], 2.6, 1.0, 0.06, ratio=3.6, index=1.0, decay=2.2)
    swells(tr, 120, 900, 3, 0.1)
    reverb(tr, 5.5, 0.48, damp=5000)
    save(tr, "music_lumen", 0.46)


def main():
    os.makedirs(OUT, exist_ok=True)
    for fn in (track_lobby, track_z1, track_z2, track_z3, track_z4, track_z5, track_kelp, track_ice,
               track_rift, track_caldera, track_lake, track_temple, track_safe, track_lumen):
        fn()


if __name__ == "__main__":
    main()
