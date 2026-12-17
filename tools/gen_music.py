"""Generates DEEP's ambient music loops procedurally (self-made, no third-party
audio). Run: python3 tools/gen_music.py  -> writes assets/music/*.wav
Every track is built on a circular buffer (chords, bells and swells that run
past the end wrap round to the start), so each one loops seamlessly.
"""
import os
import wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "music")
rng = np.random.default_rng(11)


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
    octave = int(name[i:])
    return 440.0 * 2 ** ((n + (octave - 4) * 12) / 12)


def save(name, x, peak=0.5):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) or 1.0) * peak
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data)


def add_wrapped(buf, start, sig):
    n = len(buf)
    idx = (np.arange(len(sig)) + start) % n
    np.add.at(buf, idx, sig)


def lowpass(buf, hz, slope=2.0):
    spec = np.fft.rfft(buf)
    f = np.fft.rfftfreq(len(buf), 1 / SR)
    spec *= 1.0 / (1.0 + (f / hz) ** (2 * slope))
    return np.fft.irfft(spec, len(buf))


def pad_voice(freqs, sec, bright=0.25, vib=0.0):
    t = np.arange(int(sec * SR)) / SR
    out = np.zeros_like(t)
    for f in freqs:
        for det in (-0.0018, 0.0, 0.0021):
            ph = rng.uniform(0, 2 * np.pi)
            ff = f * (1 + det) * (1 + vib * np.sin(2 * np.pi * 4.6 * t + ph))
            p = 2 * np.pi * np.cumsum(ff) / SR + ph
            out += np.sin(p) + bright * np.sin(2 * p) + bright * 0.35 * np.sin(3 * p)
    return out / max(len(freqs), 1)


def chords(n, progression, sec_each, fade, bright=0.25, vib=0.0, gain=1.0):
    """Chord pads crossfading round the loop."""
    buf = np.zeros(n)
    for i, ch in enumerate(progression):
        start = int(i * sec_each * SR - fade * SR / 2)
        length = sec_each + fade
        sig = pad_voice([note(x) for x in ch], length, bright, vib)
        t = np.arange(len(sig)) / SR
        env = np.ones_like(t)
        a = t < fade
        env[a] = 0.5 - 0.5 * np.cos(np.pi * t[a] / fade)
        b = t > length - fade
        env[b] = 0.5 - 0.5 * np.cos(np.pi * (length - t[b]) / fade)
        add_wrapped(buf, start, sig * env * gain)
    return buf


def bell(f, sec=3.0, decay=1.2, partial=2.76):
    t = np.arange(int(sec * SR)) / SR
    e = np.minimum(t / 0.004, 1.0) * np.exp(-t / decay)
    return (np.sin(2 * np.pi * f * t) + 0.3 * np.sin(2 * np.pi * f * partial * t) * np.exp(-t / (decay * 0.3))) * e


def bells(n, scale, every, jitter, gain, decay=1.2, partial=2.76):
    buf = np.zeros(n)
    t = 0.0
    while t < n / SR:
        f = note(scale[rng.integers(len(scale))])
        add_wrapped(buf, int(t * SR), bell(f, decay * 3.0, decay, partial) * gain * rng.uniform(0.5, 1.0))
        t += every + rng.uniform(-jitter, jitter)
    return buf


def drone(n, f, gain, wobble=0.1):
    t = np.arange(n) / SR
    loop = n / SR
    # Whole cycles over the loop so the drone wraps without a click.
    f = round(f * loop) / loop
    am = 0.75 + 0.25 * np.sin(2 * np.pi * t / loop * 3)
    p = 2 * np.pi * f * t
    return (np.sin(p) + 0.5 * np.sin(2 * p) + wobble * np.sin(3 * p)) * am * gain


def swells(n, lo, hi, count, gain):
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec *= (f > lo) * (f < hi)
    noise = np.fft.irfft(spec, n)
    t = np.arange(n) / SR
    loop = n / SR
    env = (0.5 - 0.5 * np.cos(2 * np.pi * t / loop * count)) ** 2
    return noise / (np.max(np.abs(noise)) or 1.0) * env * gain


def main():
    os.makedirs(OUT, exist_ok=True)

    # Lobby / menu: warm, unhurried major sevenths with soft bells.
    n = int(36 * SR)
    x = chords(n, [["C3", "E3", "G3", "B3"], ["A2", "E3", "G3", "C4"], ["F2", "A3", "C4", "E4"], ["G2", "D3", "B3", "E4"]], 9.0, 3.0, 0.2)
    x += bells(n, ["C5", "D5", "E5", "G5", "A5", "C6"], 1.6, 0.5, 0.18, 1.0)
    save("music_lobby", lowpass(x, 3200), 0.45)

    # Zone 1, sunlit reef: airy, open chords and a slow sparkle.
    n = int(40 * SR)
    x = chords(n, [["D3", "F#3", "A3", "E4"], ["B2", "F#3", "A3", "D4"], ["G2", "D3", "B3", "F#4"], ["A2", "E3", "B3", "C#4"]], 10.0, 4.0, 0.15)
    x += bells(n, ["D5", "E5", "F#5", "A5", "B5", "D6"], 3.0, 1.0, 0.12, 1.6)
    x += swells(n, 3000, 7000, 4, 0.04)
    save("music_z1", lowpass(x, 3600), 0.4)

    # Zone 2, twilight wrecks: minor, slower, a low drone under it.
    n = int(40 * SR)
    x = chords(n, [["E2", "B2", "G3"], ["C3", "G3", "B3", "E4"], ["A2", "E3", "C4"], ["B2", "E3", "A3", "D4"]], 10.0, 5.0, 0.12)
    x += drone(n, note("E1"), 0.35)
    x += bells(n, ["E4", "G4", "B4", "D5"], 5.0, 1.5, 0.12, 2.2)
    save("music_z2", lowpass(x, 2200), 0.4)

    # Zone 3, the flooded mine: cold fifths, a close low cluster, metal pings.
    n = int(40 * SR)
    x = drone(n, note("A1"), 0.5, 0.25)
    x += chords(n, [["A2", "E3"], ["Bb2", "E3"], ["A2", "D3"], ["G#2", "E3"]], 10.0, 6.0, 0.08, gain=0.6)
    x += bells(n, ["E5", "F5", "Bb5", "E6"], 6.0, 2.0, 0.07, 2.5, partial=3.47)
    x += swells(n, 80, 600, 2, 0.12)
    save("music_z3", lowpass(x, 1800), 0.4)

    # Zone 4, the midnight abyss: almost nothing, a vast low drone and
    # breathing swells, a glassy tone now and then.
    n = int(48 * SR)
    x = drone(n, note("D1"), 0.6, 0.15)
    x += swells(n, 40, 260, 3, 0.3)
    x += bells(n, ["A5", "D6", "E6"], 12.0, 3.0, 0.05, 4.0, partial=2.0)
    x += chords(n, [["D2", "A2"], ["D2", "G2"]], 24.0, 10.0, 0.05, gain=0.35)
    save("music_z4", lowpass(x, 1400), 0.4)

    # Zone 5, the lost city: a Phrygian mode, a wordless choir-like pad and
    # temple bells.
    n = int(40 * SR)
    x = drone(n, note("E2"), 0.3)
    x += chords(n, [["E3", "G3", "B3"], ["F3", "A3", "C4"], ["D3", "F3", "A3"], ["E3", "F3", "B3"]], 10.0, 4.0, 0.1, vib=0.004)
    x += bells(n, ["E5", "F5", "G5", "B5", "C6", "E6"], 2.5, 0.8, 0.1, 1.4, partial=2.4)
    save("music_z5", lowpass(x, 2600), 0.42)

    # The other worlds (Biome). Kelp Forest: lydian, swaying, a soft pulse
    # like the swell.
    n = int(40 * SR)
    x = chords(n, [["F2", "C3", "A3", "E4"], ["G2", "D3", "B3", "E4"], ["E2", "B2", "G3", "D4"], ["F2", "C3", "G3", "B3"]], 10.0, 4.5, 0.14, vib=0.003)
    x += bells(n, ["C5", "E5", "F5", "G5", "B5", "C6"], 2.2, 0.8, 0.1, 1.2, partial=2.0)
    x += swells(n, 200, 1400, 5, 0.12)
    save("music_kelp", lowpass(x, 2800), 0.4)

    # Frozen Trench: thin, high, glassy; a cold open fifth and creaking lows.
    n = int(44 * SR)
    x = drone(n, note("B1"), 0.3, 0.05)
    x += chords(n, [["B3", "F#4"], ["B3", "E4"], ["A3", "E4"], ["B3", "C#5"]], 11.0, 6.0, 0.06, gain=0.55)
    x += bells(n, ["F#6", "B6", "C#7", "E6"], 4.0, 1.5, 0.08, 3.0, partial=4.1)
    x += swells(n, 60, 300, 2, 0.15)
    save("music_ice", lowpass(x, 4200), 0.4)

    # Ember Rift: a heavy pulse, tritone pads and a roaring low band.
    n = int(40 * SR)
    x = drone(n, note("C1"), 0.65, 0.4)
    x += chords(n, [["C2", "Gb2", "C3"], ["Db2", "G2", "Db3"], ["C2", "Gb2", "Bb2"], ["B1", "F2", "B2"]], 10.0, 3.0, 0.2, gain=0.7)
    x += swells(n, 30, 180, 8, 0.35)
    x += bells(n, ["C4", "Db4", "Gb4"], 7.0, 2.0, 0.08, 2.0, partial=3.1)
    save("music_rift", lowpass(x, 1600), 0.42)

    # Caldera Heart: rising, a climb; the chords go up, bright bells at the top.
    n = int(40 * SR)
    x = drone(n, note("D2"), 0.35, 0.2)
    x += chords(n, [["D3", "A3", "F4"], ["E3", "B3", "G4"], ["F3", "C4", "A4"], ["G3", "D4", "Bb4"]], 10.0, 3.5, 0.18, vib=0.003)
    x += bells(n, ["D5", "F5", "A5", "D6", "E6"], 1.8, 0.5, 0.09, 1.2, partial=2.4)
    x += swells(n, 40, 220, 4, 0.2)
    save("music_caldera", lowpass(x, 2600), 0.42)

    # Lake of the Dead: a hollow minor drone, slow descending pads, a far
    # tolling bell, almost a lament.
    n = int(48 * SR)
    x = drone(n, note("A1"), 0.45, 0.1)
    x += chords(n, [["A2", "E3", "C4"], ["G2", "D3", "Bb3"], ["F2", "C3", "A3"], ["E2", "B2", "G#3"]], 12.0, 6.0, 0.1, vib=0.006, gain=0.6)
    x += bells(n, ["A4", "E5"], 9.0, 3.0, 0.06, 4.0, partial=2.76)
    x += swells(n, 50, 240, 2, 0.25)
    save("music_lake", lowpass(x, 1900), 0.4)

    # The Drowned Temple: a steady ritual pulse, a Phrygian dominant pad
    # and clacking bells, tense and patient.
    n = int(40 * SR)
    x = drone(n, note("E1"), 0.5, 0.3)
    x += chords(n, [["E2", "B2", "G#3"], ["F2", "C3", "A3"], ["E2", "B2", "G#3"], ["D2", "A2", "F3"]], 10.0, 3.0, 0.14, gain=0.65)
    x += bells(n, ["E5", "F5", "G#5", "B5", "C6"], 1.25, 0.25, 0.07, 0.5, partial=3.3)
    x += swells(n, 35, 200, 6, 0.25)
    save("music_temple", lowpass(x, 2200), 0.42)

    # Safe room: warm and close after the dark, a slow major pad with a
    # music-box line on top; the same in every zone.
    n = int(36 * SR)
    x = chords(n, [["F2", "C3", "A3", "E4"], ["D2", "A2", "F3", "C4"], ["Bb1", "F2", "D3", "A3"], ["C2", "G2", "E3", "Bb3"]], 9.0, 3.5, 0.16, gain=0.8)
    x += bells(n, ["A4", "C5", "E5", "F5", "G5"], 1.2, 0.3, 0.1, 0.8, partial=4.0)
    save("music_safe", lowpass(x, 2600), 0.38)

    # Lantern Gardens (added last so the rng stream of the others stays the
    # same): a slow, shimmering major-seventh pad that brightens and fades
    # like the waves of light, with soft glassy bells.
    n = int(44 * SR)
    x = drone(n, note("G1"), 0.3, 0.15)
    x += chords(n, [["G2", "D3", "B3", "F#4"], ["E2", "B2", "G3", "D4"], ["C3", "G3", "B3", "E4"], ["D3", "A3", "C4", "F#4"]], 11.0, 5.0, 0.12, vib=0.004, gain=0.7)
    x += bells(n, ["B5", "D6", "F#6", "G6", "A6"], 2.8, 1.0, 0.07, 2.2, partial=3.6)
    x += swells(n, 120, 900, 3, 0.14)
    save("music_lumen", lowpass(x, 3200), 0.4)


if __name__ == "__main__":
    main()
