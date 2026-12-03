"""
Synthesize the game's sound effects (no samples needed), written as 16-bit mono WAVs.

  python3 tools/audio/make_sfx.py      -> game/assets/audio/sfx/*.wav

Everything is filtered noise and decaying sines; tweak the recipes below and re-run.
The game adds a little random pitch to each play, so one variant per sound mostly suffices.
"""
import math, os, random, struct, wave

RATE = 44100
OUT = os.path.join(os.path.dirname(__file__), "../../game/assets/audio/sfx")


# ------------------------------------------------------------------ building blocks
def silence(sec):
    return [0.0] * int(sec * RATE)


def noise(sec, seed=0):
    rng = random.Random(seed)
    return [rng.uniform(-1, 1) for _ in range(int(sec * RATE))]


def env(sig, attack, decay_tau, hold=0.0):
    """Fast attack, then exponential decay (tau seconds)."""
    out = []
    for i, x in enumerate(sig):
        t = i / RATE
        if t < attack:
            g = t / attack
        elif t < attack + hold:
            g = 1.0
        else:
            g = math.exp(-(t - attack - hold) / decay_tau)
        out.append(x * g)
    return out


def bell(sig, peak_at, width):
    """Swell up and down around peak_at (a swoosh)."""
    return [x * math.exp(-((i / RATE - peak_at) / width) ** 2) for i, x in enumerate(sig)]


def lowpass(sig, cutoff):
    """One-pole lowpass; cutoff may be a number or a function of time."""
    out, y = [], 0.0
    for i, x in enumerate(sig):
        c = cutoff(i / RATE) if callable(cutoff) else cutoff
        a = 1 - math.exp(-2 * math.pi * c / RATE)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(sig, cutoff):
    low = lowpass(sig, cutoff)
    return [x - l for x, l in zip(sig, low)]


def bandpass(sig, center, q=2.0):
    """State-variable band-pass; center may be a function of time (a sweep)."""
    out, low, band = [], 0.0, 0.0
    for i, x in enumerate(sig):
        c = center(i / RATE) if callable(center) else center
        f = 2 * math.sin(math.pi * min(c, RATE / 6) / RATE)
        high = x - low - band / q
        band += f * high
        low += f * band
        out.append(band)
    return out


def sine(sec, freq, phase=0.0):
    """freq may be a function of time (a pitch drop)."""
    out, ph = [], phase
    for i in range(int(sec * RATE)):
        f = freq(i / RATE) if callable(freq) else freq
        ph += 2 * math.pi * f / RATE
        out.append(math.sin(ph))
    return out


def mix(*parts):
    """mix((signal, gain), ...) - signals may differ in length."""
    n = max(len(s) for s, _ in parts)
    out = [0.0] * n
    for s, g in parts:
        for i, x in enumerate(s):
            out[i] += x * g
    return out


def echo(sig, delay, gain, count=3):
    out = sig + [0.0] * int(delay * RATE * count)
    d = int(delay * RATE)
    for k in range(1, count + 1):
        for i, x in enumerate(sig):
            out[i + d * k] += x * gain ** k
    return out


def write(name, sig, peak=0.85, fade_out=True):
    m = max(abs(x) for x in sig) or 1.0
    fade = int(0.004 * RATE)   # no clicks at the end (loops skip this: they must join seamlessly)
    sig = [x * peak / m * (min(1.0, (len(sig) - i) / fade) if fade_out else 1.0) for i, x in enumerate(sig)]
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(x * 32767)) for x in sig))
    print("wrote", name, "%.2fs" % (len(sig) / RATE))


# ------------------------------------------------------------------ recipes
def footsteps():
    # Soft frog feet on grit: a low thump plus a short scuff of filtered noise.
    for k in range(4):
        thump = env(sine(0.12, lambda t: 95 - 200 * t + k * 6), 0.002, 0.025)
        scuff = env(lowpass(highpass(noise(0.12, 10 + k), 300), 2200 + k * 500), 0.003, 0.02 + k * 0.004)
        write("step_%d" % (k + 1), mix((thump, 0.9), (scuff, 0.7)))


def handgun():
    crack = env(highpass(noise(0.4, 1), 1200), 0.0005, 0.018)
    body = env(lowpass(noise(0.4, 2), 1800), 0.001, 0.06)
    boom = env(sine(0.4, lambda t: 140 * math.exp(-t * 12) + 55), 0.001, 0.08)
    tail = env(lowpass(noise(0.4, 3), 700), 0.01, 0.15)
    write("gun_handgun", mix((crack, 0.8), (body, 0.9), (boom, 0.8), (tail, 0.25)))


def rifle():
    crack = env(highpass(noise(0.9, 4), 900), 0.0005, 0.03)
    body = env(lowpass(noise(0.9, 5), 1400), 0.001, 0.11)
    boom = env(sine(0.9, lambda t: 110 * math.exp(-t * 8) + 40), 0.001, 0.18)
    tail = env(lowpass(noise(0.9, 6), 500), 0.02, 0.3)
    write("gun_rifle", echo(mix((crack, 0.9), (body, 1.0), (boom, 1.0), (tail, 0.4)), 0.14, 0.35, 2))


def empty_click():
    click = env(bandpass(noise(0.08, 7), 3500, 4), 0.0003, 0.008)
    click2 = [0.0] * int(0.035 * RATE) + env(bandpass(noise(0.05, 8), 2500, 4), 0.0003, 0.006)
    write("gun_empty", mix((click, 1.0), (click2, 0.6)), peak=0.5)


def sword_swing():
    # Whoosh sweeping up then down, with a faint blade ring at the start.
    sweep = lambda t: 500 + 2600 * math.sin(math.pi * min(t / 0.32, 1.0))
    whoosh = bell(bandpass(noise(0.36, 9), sweep, 1.6), 0.15, 0.08)
    ring = env(mix((sine(0.36, 2480), 0.5), (sine(0.36, 3710), 0.3), (sine(0.36, 5230), 0.15)), 0.004, 0.07)
    write("swing_sword", mix((whoosh, 1.0), (ring, 0.09)))


def punch_swing():
    sweep = lambda t: 300 + 900 * math.sin(math.pi * min(t / 0.2, 1.0))
    write("swing_punch", bell(bandpass(noise(0.22, 11), sweep, 1.3), 0.08, 0.045))


def hits():
    thud = env(sine(0.18, lambda t: 150 * math.exp(-t * 18) + 60), 0.001, 0.04)
    slap = env(lowpass(noise(0.18, 12), 2500), 0.0005, 0.02)
    write("hit_flesh", mix((thud, 1.0), (slap, 0.7)))
    clank = env(mix((sine(0.35, 910), 0.6), (sine(0.35, 1437), 0.45), (sine(0.35, 2213), 0.3), (sine(0.35, 3301), 0.2)),
                0.0005, 0.06)
    knock = env(lowpass(noise(0.35, 13), 3000), 0.0005, 0.01)
    write("hit_metal", mix((clank, 0.8), (knock, 0.8)))


def enemy_laser():
    zap = env(sine(0.3, lambda t: 1900 * math.exp(-t * 9) + 250), 0.002, 0.09)
    buzz = env(bandpass(noise(0.3, 14), lambda t: 2400 * math.exp(-t * 6) + 300, 3), 0.002, 0.07)
    write("enemy_laser", mix((zap, 0.8), (buzz, 0.5)), peak=0.7)


def hurt():
    # Fren gets hit: a dull body thump with a short low "hm" (not a scream: it's a fren game).
    thump = env(sine(0.25, lambda t: 120 * math.exp(-t * 10) + 70), 0.001, 0.06)
    grunt = env(bandpass(mix((sine(0.25, 180), 0.6), (sine(0.25, 360), 0.3)), 400, 1.2), 0.01, 0.08)
    write("hurt", mix((thump, 0.9), (grunt, 0.6)))


def heal():
    notes = [(0.0, 523.3), (0.09, 659.3), (0.18, 784.0)]
    sig = silence(0.6)
    for start, f in notes:
        tone = env(mix((sine(0.4, f), 0.7), (sine(0.4, f * 2), 0.2)), 0.005, 0.12)
        off = int(start * RATE)
        for i, x in enumerate(tone):
            sig[off + i] += x
    write("heal", sig, peak=0.45)


def pickup():
    write("pickup", env(mix((sine(0.25, lambda t: 880 + 900 * t), 0.6), (sine(0.25, 1760), 0.15)), 0.003, 0.06), peak=0.4)


def engine():
    # A seamless 1 s loop (the game loops it and raises the pitch with speed). Only whole-number
    # frequencies, so every part completes its cycles exactly at the loop point: no click.
    n = RATE
    sig = []
    for i in range(n):
        t = i / RATE
        firing = 0.5 + 0.5 * math.sin(2 * math.pi * 24 * t)   # cylinders thumping
        x = (math.sin(2 * math.pi * 48 * t) * 0.8 + math.sin(2 * math.pi * 96 * t + 0.6) * 0.45
             + math.sin(2 * math.pi * 144 * t + 1.1) * 0.25 + math.sin(2 * math.pi * 216 * t) * 0.12)
        sig.append(x * (0.55 + 0.45 * firing ** 3))
    write("engine", lowpass(sig, 900), peak=0.6, fade_out=False)


def horn():
    # Two slightly sour tones, a little square: a beat-up car horn.
    sq = lambda f: [max(-0.6, min(0.6, math.sin(2 * math.pi * f * i / RATE) * 1.6)) for i in range(int(0.5 * RATE))]
    tone = mix((sq(392), 0.6), (sq(494), 0.5))
    write("horn", env(lowpass(tone, 2500), 0.01, 0.25, hold=0.25), peak=0.6)


if __name__ == "__main__":
    footsteps()
    handgun()
    rifle()
    empty_click()
    sword_swing()
    punch_swing()
    hits()
    enemy_laser()
    hurt()
    heal()
    pickup()
    engine()
    horn()
