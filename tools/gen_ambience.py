"""Generates the background sound bed of every world (self-made): a stereo
loop that plays under the music while the diver is in the water, so each
place has its own sound. Run: python3 tools/gen_ambience.py
-> writes assets/audio/bed_<world>.ogg. Shares the loop tools of
gen_music.py (circular buffers, so every bed loops without a seam).
"""
import numpy as np
import gen_music as gm
from gen_music import Track, SR, lowpass, highpass

gm.OUT = gm.os.path.join(gm.os.path.dirname(__file__), "..", "assets", "audio")


def noise_bed(tr, lo, hi, gain, mod_cycles=0, mod_depth=0.0, phase=0.0):
    """Band noise over the whole loop, each side its own, optionally swelling."""
    for side in (0, 1):
        spec = np.fft.rfft(tr.rng.standard_normal(tr.n))
        f = np.fft.rfftfreq(tr.n, 1 / SR)
        f = np.maximum(f, 1.0)
        spec *= 1.0 / (1 + (lo / f) ** 4) / (1 + (f / hi) ** 4)
        x = np.fft.irfft(spec, tr.n)
        x /= np.max(np.abs(x)) or 1.0
        if mod_cycles:
            u = np.arange(tr.n) / tr.n
            x *= 1.0 - mod_depth + mod_depth * (0.5 - 0.5 * np.cos(2 * np.pi * (u * mod_cycles + phase + side * 0.13)))
        if side == 0:
            tr.L += x * gain
        else:
            tr.R += x * gain


def crackle(tr, rate, gain, lo=2500, hi=9000):
    """Snapping-shrimp crackle: thousands of tiny clicks scattered in space."""
    count = int(rate * tr.sec)
    for _ in range(count):
        n = int(0.004 * SR)
        c = highpass(tr.rng.standard_normal(n), lo) * np.exp(-np.arange(n) / (0.0007 * SR))
        tr.add(tr.rng.uniform(0, tr.sec), lowpass(c, hi), tr.rng.uniform(-1, 1), gain * tr.rng.uniform(0.2, 1.0) ** 2)


def bubble_burst(tr, count, gain, lo=250, hi=900, spread=0.6):
    """Clusters of bubbles rising, like a vent or a diver far off."""
    for _ in range(count):
        t0 = tr.rng.uniform(0, tr.sec)
        pan = tr.rng.uniform(-spread, spread)
        for _ in range(tr.rng.integers(4, 14)):
            f0 = tr.rng.uniform(lo, hi)
            d = tr.rng.uniform(0.03, 0.09)
            n = int(d * SR)
            t = np.arange(n) / SR
            sig = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 2.5 * t / d)) / SR) * np.exp(-t / (d * 0.4))
            tr.add(t0 + tr.rng.uniform(0, 0.6), sig, pan + tr.rng.uniform(-0.1, 0.1), gain * tr.rng.uniform(0.4, 1.0))


def groans(tr, count, gain, f_lo=40, f_hi=90, sec=3.0):
    """Long low metal or ice groans: a gliding, rough tone."""
    for _ in range(count):
        n = int(sec * SR)
        t = np.arange(n) / SR
        f0 = tr.rng.uniform(f_lo, f_hi)
        glide = f0 * (1 + 0.25 * np.sin(np.pi * t / sec) * tr.rng.choice([-1, 1]))
        rough = 1 + 0.4 * np.sin(2 * np.pi * 17 * t) * tr.rng.uniform(0.3, 1)
        p = 2 * np.pi * np.cumsum(glide) / SR
        sig = (np.sin(p) + 0.5 * np.sin(2.01 * p) + 0.3 * np.sin(3.03 * p)) * rough * np.sin(np.pi * t / sec) ** 2
        tr.add(tr.rng.uniform(0, tr.sec), lowpass(sig, 700), tr.rng.uniform(-0.8, 0.8), gain)


def drips(tr, count, gain, f_lo=900, f_hi=2200):
    for _ in range(count):
        n = int(0.25 * SR)
        t = np.arange(n) / SR
        f0 = tr.rng.uniform(f_lo, f_hi)
        sig = np.sin(2 * np.pi * np.cumsum(f0 * (1 + 0.8 * np.exp(-t / 0.02))) / SR) * np.exp(-t / 0.05)
        tr.add(tr.rng.uniform(0, tr.sec), sig, tr.rng.uniform(-0.9, 0.9), gain * tr.rng.uniform(0.3, 1.0))


def ticks(tr, count, gain, f_lo=3000, f_hi=7000):
    """Glassy ticks: ice settling, crystals."""
    for _ in range(count):
        n = int(0.4 * SR)
        f0 = tr.rng.uniform(f_lo, f_hi)
        tr.add(tr.rng.uniform(0, tr.sec), gm.fm_bell(f0, 0.4, 2.7, 1.5, 0.06), tr.rng.uniform(-1, 1), gain * tr.rng.uniform(0.3, 1))


def tones(tr, freqs, gain, cycles=3):
    """Soft sustained tones that swell and fade over the loop."""
    u = np.arange(tr.n) / tr.n
    for i, f in enumerate(freqs):
        f = round(f * tr.sec) / tr.sec
        e = (0.5 - 0.5 * np.cos(2 * np.pi * (u * cycles + i / len(freqs)))) ** 2
        sig = np.sin(2 * np.pi * f * np.arange(tr.n) / SR) * e
        pan = (i / max(len(freqs) - 1, 1)) * 1.4 - 0.7
        tr.L += sig * gain * np.cos((pan + 1) * np.pi / 4)
        tr.R += sig * gain * np.sin((pan + 1) * np.pi / 4)


def bed(name, sec, seed, build, rev=(3.0, 0.3, 3000)):
    tr = Track(sec, seed)
    build(tr)
    gm.reverb(tr, *rev)
    gm.save(tr, "bed_" + name, 0.55, quality=3)


def stinger_arrive():
    """Plays as a world's title card comes up: a deep swell into an open
    chord with a low boom and a glassy bell on top (stereo WAV one-shot)."""
    tr = Track(7.0, 220)
    t = tr.t()
    sw = np.minimum(t / 2.2, 1.0) ** 2 * np.exp(-np.maximum(t - 2.2, 0) / 1.6)
    for nm, pan in (("D2", 0.0), ("A2", -0.5), ("E3", 0.5), ("A3", -0.3), ("D4", 0.3)):
        sig = gm.osc("hollow", gm.note(nm), 7.0, tr.rng, vib=0.002) * sw
        tr.add(0, lowpass(sig, 1800), pan, 0.25)
    boom = gm.thump(42.0, 4.0, 1.5, 0.2, tr.rng, 1.2)
    tr.add(1.9, boom, 0.0, 0.8)
    tr.add(2.0, gm.fm_bell(gm.note("A5"), 4.0, 3.5, 1.2, 1.6), 0.4, 0.15)
    gm.reverb(tr, 4.0, 0.45)
    x = np.stack([tr.L, tr.R], axis=1)
    x[-int(0.5 * SR):] *= np.linspace(1, 0, int(0.5 * SR))[:, None]
    x = x / np.max(np.abs(x)) * 0.8
    gm.sf.write(gm.os.path.join(gm.OUT, "arrive.wav"), x.astype(np.float32), SR, subtype="PCM_16")


def main():
    stinger_arrive()
    # Sunlit reef: the surge, a hiss of sand, and the crackle of shrimp.
    bed("reef", 32, 201, lambda tr: (noise_bed(tr, 40, 300, 0.5, 4, 0.6), noise_bed(tr, 1500, 6000, 0.05, 4, 0.7, 0.25),
                                     crackle(tr, 140, 0.25), bubble_burst(tr, 3, 0.15)))
    # Wrecks: a cold swell, steel groaning, a loose plate ticking.
    bed("wrecks", 36, 202, lambda tr: (noise_bed(tr, 30, 220, 0.5, 3, 0.5), groans(tr, 4, 0.35),
                                       drips(tr, 10, 0.05, 400, 700), crackle(tr, 20, 0.1)), (5.0, 0.4, 2000))
    # Flooded mine: a hollow cave tone, water running somewhere, drips.
    bed("mine", 32, 203, lambda tr: (noise_bed(tr, 60, 180, 0.35), tones(tr, [62, 93], 0.08, 2),
                                     noise_bed(tr, 600, 2500, 0.05, 6, 0.5), drips(tr, 28, 0.2)), (6.0, 0.5, 2500))
    # Midnight abyss: pressure. An enormous low rumble and nothing else.
    bed("abyss", 40, 204, lambda tr: (noise_bed(tr, 15, 90, 0.7, 2, 0.4), tones(tr, [36.7, 55], 0.12, 1),
                                      bubble_burst(tr, 1, 0.06, 150, 400)), (8.0, 0.5, 1200))
    # Lost city: stone that hums, slow currents through doorways.
    bed("city", 36, 205, lambda tr: (noise_bed(tr, 40, 260, 0.4, 3, 0.5), tones(tr, [82.4, 123.5, 164.8], 0.05, 2),
                                     noise_bed(tr, 300, 1200, 0.06, 5, 0.6), drips(tr, 6, 0.06, 500, 900)), (6.0, 0.5, 2000))
    # Kelp forest: big surges, the forest rustling as it sways, shrimp.
    bed("kelp", 32, 206, lambda tr: (noise_bed(tr, 30, 250, 0.55, 8, 0.7), noise_bed(tr, 900, 4000, 0.09, 8, 0.8, 0.1),
                                     crackle(tr, 90, 0.18), bubble_burst(tr, 2, 0.1)))
    # Frozen trench: ice groaning and ticking, a thin cold hiss.
    bed("ice", 36, 207, lambda tr: (noise_bed(tr, 25, 160, 0.35, 2, 0.4), noise_bed(tr, 3000, 9000, 0.03, 3, 0.6),
                                    groans(tr, 3, 0.22, 90, 180, 4.0), ticks(tr, 24, 0.08)), (6.0, 0.45, 6000))
    # Lantern gardens: a soft shimmering hum under the glow.
    bed("lumen", 36, 208, lambda tr: (noise_bed(tr, 30, 200, 0.35, 3, 0.4), tones(tr, [196, 246.9, 293.7, 370], 0.035, 3),
                                      ticks(tr, 14, 0.04, 2000, 4000)), (6.0, 0.5, 5000))
    # Ember rift: the ground rumbling, vents roaring and bubbling.
    bed("rift", 32, 209, lambda tr: (noise_bed(tr, 20, 120, 0.7, 6, 0.5), noise_bed(tr, 400, 2000, 0.08, 6, 0.6, 0.3),
                                     bubble_burst(tr, 14, 0.18, 120, 500), groans(tr, 2, 0.2, 25, 45)), (4.0, 0.35, 1800))
    # Caldera heart: the same fire, closer and louder.
    bed("caldera", 32, 210, lambda tr: (noise_bed(tr, 18, 110, 0.8, 8, 0.5), noise_bed(tr, 500, 2500, 0.1, 8, 0.6),
                                        bubble_burst(tr, 22, 0.2, 120, 600), groans(tr, 3, 0.25, 22, 40)), (4.0, 0.35, 1800))
    # Lake of the dead: stillness. A hollow drone and a far, faint sigh.
    bed("lake", 40, 211, lambda tr: (noise_bed(tr, 20, 120, 0.3, 2, 0.3), tones(tr, [55, 82.4], 0.07, 1),
                                     noise_bed(tr, 400, 1100, 0.04, 2, 0.95, 0.4)), (8.0, 0.55, 1800))
    # Drowned temple: a stone room, drips, a low resonance in the walls.
    bed("temple", 32, 212, lambda tr: (noise_bed(tr, 40, 200, 0.35, 3, 0.4), tones(tr, [41.2, 61.7], 0.08, 2),
                                       drips(tr, 18, 0.15, 700, 1600)), (6.5, 0.5, 2200))


if __name__ == "__main__":
    main()
