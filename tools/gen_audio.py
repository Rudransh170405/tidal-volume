"""Synthesises every sound in the game. Usage: python tools/gen_audio.py (needs numpy, scipy)"""
import os, wave
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(41)
t_ = lambda d: np.arange(int(SR * d)) / SR
nz = lambda d: rng.standard_normal(int(SR * d))
def bp(x, lo, hi, o=2): return sosfilt(butter(o, [lo, hi], "bandpass", fs=SR, output="sos"), x)
def lp(x, f, o=2): return sosfilt(butter(o, f, "low", fs=SR, output="sos"), x)
def hp(x, f, o=2): return sosfilt(butter(o, f, "high", fs=SR, output="sos"), x)
def env(n, *pts):
    return np.interp(np.arange(n) / SR, [p[0] for p in pts], [p[1] for p in pts])
def room(x, d=1.2, wet=.35, f=2600):
    ir = lp(nz(d), f) * np.exp(-t_(d) * 5 / d); ir /= np.sqrt((ir ** 2).sum())
    y = fftconvolve(x, ir); y[:len(x)] += x / max(wet, .01) * 1.0
    return y * wet
def save(name, x, peak=.85, fade=.01):
    x = np.asarray(x, float); x = x / (np.abs(x).max() + 1e-9) * peak
    k = int(SR * fade)
    if k: x[:k] *= np.linspace(0, 1, k); x[-k:] *= np.linspace(1, 0, k)
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
def loop(x, k=.5):
    k = int(SR * k); r = np.linspace(0, 1, k); y = x[:-k].copy(); y[:k] = y[:k] * np.sqrt(r) + x[-k:] * np.sqrt(1 - r); return y
def breath(d, f1, f2, wet, a=.35, seed_tone=0):
    n = int(SR * d); x = bp(nz(d), f1, f1 * 1.9) + .6 * bp(nz(d), f2, f2 * 1.5)
    x *= env(n, (0, 0), (d * a, 1), (d * .75, .55), (d, 0)) ** 1.4
    if seed_tone: x += seed_tone * lp(np.sign(np.sin(2 * np.pi * np.cumsum(62 + 9 * nz(d) * .4) / SR)), 420) * env(n, (0, 0), (d * .4, 1), (d, 0)) * .3
    return x + wet * bp(nz(d) * (rng.random(n) < .004), 300, 1800) * 6

def main():
    # the bag and his chest
    save("squeeze", breath(1.1, 420, 1500, .1) + .5 * bp(nz(1.1), 90, 240) * env(int(SR * 1.1), (0, 1), (.15, .1), (1.1, 0)), .6)
    save("refill", breath(1.2, 900, 2600, 0, .2), .3)
    save("exhale", breath(1.9, 300, 900, .5, .15), .55)
    n = int(SR * .8); save("overpressure", np.sign(np.sin(2 * np.pi * 130 * t_(.8))) * (np.sin(2 * np.pi * 27 * t_(.8)) > 0) * env(n, (0, 1), (.5, .6), (.8, 0)) + breath(.8, 700, 2400, 2), .4)
    # the other lungs. slower than his, larger than the hall.
    for i in range(3):
        save(f"answer_{i}", room(breath(2.4 + i * .3, 170 + 25 * i, 620, 1.2, .55, .9), 2.2, .5, 900), .8)
    for i in range(4):   # one step: a drag, then weight on boards
        d = 1.3; n = int(SR * d); x = bp(nz(d), 250, 1100) * env(n, (0, 0), (.1, .5), (.5 + .05 * i, .35), (.6 + .05 * i, 0), (d, 0)) * .5
        k = int(SR * (.62 + .05 * i)); th = np.sin(2 * np.pi * 58 * t_(.35)) * np.exp(-t_(.35) * 14); x[k:k + len(th)] += th * 2.4
        kn = bp(nz(.05), 500, 1900) * np.exp(-t_(.05) * 90); x[k:k + len(kn)] += kn * 1.6
        save(f"step_{i}", room(x, .9, .4, 1400), .8)
    for i in range(3):
        d = .28; save(f"foot_{i}", lp(nz(d), 320 + 60 * i) * np.exp(-t_(d) * 26) + .25 * bp(nz(d), 700, 1700) * np.exp(-t_(d) * 60), .35)
    # house
    d = 14; t = t_(d)
    drone = sum(np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * r * t)) * a for f, r, a in ((41, .07, 1), (43.3, .11, .7), (61.7, .05, .45), (82.4, .13, .22)))
    save("drone", loop(drone + .9 * lp(nz(d), 90), 2), .5, 0)
    rain = hp(nz(d), 1400) * .22 + lp(nz(d), 500) * .5 + bp(nz(d) * (rng.random(int(SR * d)) < .002), 1200, 5000) * 5
    save("rain", loop(rain, 2), .45, 0)
    d = 16; t = t_(d); w = sum(np.sin(2 * np.pi * f * t + 3 * np.sin(2 * np.pi * r * t)) * (1 + np.sin(2 * np.pi * r * 1.7 * t + f)) for f, r in ((220, .03), (233.1, .05), (311.1, .04), (466, .02)))
    save("dread", loop(room(w, 2, .5, 1500)[:len(t)] + 5 * bp(nz(d), 200, 260), 3), .4, 0)
    save("hum", loop(sum(np.sin(2 * np.pi * 50 * k * t_(4)) / k for k in (1, 2, 3, 5)), .5), .3, 0)
    d = 5.0; n = int(SR * d); v = breath(d, 500, 1500, 0, .2) * .5 + .3 * np.sin(2 * np.pi * 97 * t_(d)) * env(n, (0, .2), (1.8, 1), (2, .2), (5, .2)); save("ventilator", v, .5, 0)
    d = 3.2; n = int(SR * d); save("power_down", sum(np.sin(2 * np.pi * np.cumsum(f * np.exp(-t_(d) * 1.1)) / SR) for f in (150, 303, 610)) * np.exp(-t_(d) * 1.2) + room(np.r_[bp(nz(.04), 300, 2500) * 9, np.zeros(n)], .8, .5)[:n], .7)
    save("power_up", (sum(np.sin(2 * np.pi * np.cumsum(f * (1 - np.exp(-t_(2) * 3))) / SR) for f in (100, 200, 403))) * env(int(SR * 2), (0, 0), (.3, 1), (2, 0)), .5)
    # pulse oximeter, one clean blip; pitch follows saturation at runtime
    save("beep", np.sin(2 * np.pi * 880 * t_(.11)) * env(int(SR * .11), (0, 0), (.006, 1), (.09, .8), (.11, 0)), .4)
    # telephone
    d = 2.0; t = t_(d); ring = (np.sin(2 * np.pi * 1210 * t) + .8 * np.sin(2 * np.pi * 1497 * t) + .4 * np.sin(2 * np.pi * 2830 * t)) * (.55 + .45 * np.sign(np.sin(2 * np.pi * 21 * t))) * env(len(t), (0, 0), (.02, 1), (1.7, 1), (2, 0))
    save("ring", room(ring, 1.2, .4, 5000), .75)
    save("pickup", room(np.r_[bp(nz(.05), 600, 3500), np.zeros(1500), bp(nz(.09), 300, 1800)], .4, .3), .5)
    save("line", loop(bp(nz(6), 300, 2600) * .3 + np.sin(2 * np.pi * 50 * t_(6)) * .4 + bp(nz(6) * (rng.random(SR * 6) < .0006), 800, 3000) * 8, .5), .14, 0)
    save("dead_tone", loop(np.sin(2 * np.pi * 350 * t_(3)) + np.sin(2 * np.pi * 440 * t_(3)), .3), .22, 0)
    # wordless voice syllables through a telephone
    vow = [(700, 1150), (430, 1900), (320, 2200), (480, 900), (560, 1650), (380, 1000)]
    for who, f0, k in (("op", 196, 1.0), ("ivo", 104, .86)):
        for i, (a, b) in enumerate(vow):
            d = .17; t = t_(d); ph = np.cumsum(f0 * (1 + .08 * np.sin(5 * t + i) - .25 * t)) / SR; src = 2 * (ph % 1) - 1 + .12 * nz(d)
            x = (bp(src, a * k * .85, a * k * 1.15) + .6 * bp(src, b * k * .9, b * k * 1.1)) * env(len(t), (0, 0), (.025, 1), (.11, .8), (d, 0))
            save(f"voice_{who}_{i}", np.tanh(bp(x, 320, 2900) * 5), .4 if who == "op" else .5)
    # incidents
    save("thud", room(np.sin(2 * np.pi * np.cumsum(70 * np.exp(-t_(.6) * 3)) / SR) * np.exp(-t_(.6) * 8) + lp(nz(.6), 200) * np.exp(-t_(.6) * 20) * 2, 1.6, .5, 700), .95)
    fall = np.zeros(SR * 2)
    for tt, g in ((0, .5), (.16, .7), (.30, .6), (.42, 1), (.50, 1.6)):
        k = int(tt * SR); b = lp(nz(.4), 420) * np.exp(-t_(.4) * 22) * 3 + np.sin(2 * np.pi * 62 * t_(.4)) * np.exp(-t_(.4) * 12); fall[k:k + len(b)] += b * g
    save("fall", room(fall, 1.2, .5, 1500), .95)
    d = 1.5; t = t_(d); save("creak", room(bp(np.sign(np.sin(2 * np.pi * np.cumsum(38 + 60 * t + 14 * np.sin(9 * t)) / SR)), 350, 1500) * env(len(t), (0, 0), (.4, 1), (1.1, .5), (d, 0)), .9, .4), .5)
    save("door", room(np.r_[bp(nz(.06), 300, 2500), np.zeros(3000), lp(nz(.2), 500) * np.exp(-t_(.2) * 20) * 2], .8, .4), .6)
    d = 4; t = t_(d); save("erase", (sum(np.sin(2 * np.pi * f * t) for f in (277, 294, 415, 440, 622)) * .25 + bp(nz(d), 400, 3000)) [::-1] * np.exp(-t * 1.4)[::-1], .7)
    d = 5; t = t_(d); st = sum(np.sin(2 * np.pi * np.cumsum(f * (1 - .10 * t / d)) / SR + i) for i, f in enumerate((55, 58.3, 116, 123, 233, 247, 370))) + 3 * lp(nz(d), 140)
    save("lapse", room(st * env(len(t), (0, 0), (.05, 1), (1, .5), (d, 0)), 2, .5, 1500), .85)
    save("blink", bp(nz(.05), 1500, 4500) * np.exp(-t_(.05) * 90), .22)
    save("paper", bp(nz(.5), 1500, 7000) * np.abs(lp(nz(.5), 25)) * env(int(SR * .5), (0, 0), (.1, 1), (.5, 0)), .3)
    save("pencil", bp(nz(.32), 2200, 6500) * (.4 + .6 * np.abs(np.sin(2 * np.pi * 9 * t_(.32)))) * env(int(SR * .32), (0, 0), (.04, 1), (.32, 0)), .25)
    save("key", bp(sum(np.sin(2 * np.pi * f * t_(.5)) * np.exp(-t_(.5) * k) for f, k in ((3100, 18), (4270, 24), (5230, 30))), 1500, 7000), .3)
    save("tick", bp(nz(.03), 1800, 5000) * np.exp(-t_(.03) * 160), .3)
    hb = np.zeros(int(SR * .9))
    for tt, g in ((0, 1), (.26, .7)):
        b = np.sin(2 * np.pi * 48 * t_(.25)) * np.exp(-t_(.25) * 18); k = int(tt * SR); hb[k:k + len(b)] += b * g
    save("heart", hb, .8)
    kn = np.zeros(int(SR * 1.6))
    for tt in (0, .33, .66):
        b = (lp(nz(.2), 700) * np.exp(-t_(.2) * 34) * 3 + np.sin(2 * np.pi * 110 * t_(.2)) * np.exp(-t_(.2) * 25)); k = int(tt * SR); kn[k:k + len(b)] += b
    save("knock", room(kn, 1.0, .45, 1800), .9)
def scares():
    """Version 2. Its own generator, so the sounds above stay bit-for-bit the same."""
    global rng
    rng = np.random.default_rng(3)
    d = 1.6; t = t_(d); n = len(t)
    vib = 1 + .05 * np.sin(2 * np.pi * 31 * t) + .03 * lp(nz(d), 60) * 6
    src = sum(2 * ((np.cumsum(f * vib * (1 + .5 * np.exp(-t * 9) - .22 * t)) / SR) % 1) - 1 for f in (410, 433, 617, 652))
    x = np.tanh((bp(src, 700, 1500) + .8 * bp(src, 2300, 3900) + .9 * bp(nz(d), 1200, 5200)) * 2.2)
    hit = np.sin(2 * np.pi * np.cumsum(95 * np.exp(-t * 5) + 32) / SR) * np.exp(-t * 3.5) * 1.6
    save("scream", room((x + hit) * env(n, (0, 0), (.006, 1), (.9, .8), (d, 0)), 1.6, .45, 4000), .92, .002)
    d = 2.6; t = t_(d)
    st = sum(np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * 6.3 * t)) for f in (932, 988, 1397, 1480, 2093)) * np.exp(-t * 2.2)
    save("sting", room(st + 5 * np.sin(2 * np.pi * 49 * t) * np.exp(-t * 3) + 2 * bp(nz(d), 900, 4000) * np.exp(-t * 12), 1.8, .5, 3000), .85, .003)
    x = np.zeros(int(SR * 1.8))
    for k in range(26):
        a = int(SR * rng.random() ** 1.8 * 1.3); f = rng.uniform(1500, 6200); b = np.sin(2 * np.pi * f * t_(.25)) * np.exp(-t_(.25) * rng.uniform(14, 40)) + bp(nz(.25), 2000, 8000) * np.exp(-t_(.25) * 45)
        x[a:a + len(b)] += b * rng.uniform(.3, 1)
    save("crash", room(x, .8, .4, 5000), .9, .002)
    d = 5.5; t = t_(d); save("thunder", room(lp(nz(d), 150, 3) * env(len(t), (0, 0), (.05, 1), (.5, .5), (.9, .9), (d, 0)) * 3 + lp(nz(d), 900) * np.exp(-t * 5), 2, .5, 600), .9)
    d = 6; save("static", loop(hp(nz(d), 900) * .5 + bp(nz(d) * (rng.random(int(SR * d)) < .01), 500, 4000) * 2 + .4 * np.sin(2 * np.pi * 50 * t_(d)), .6), .3, 0)
    d = 7; x = np.zeros(int(SR * d))
    for k in range(17):
        a = int(rng.random() * (d - .5) * SR); f = rng.uniform(700, 1500); tt = t_(.22); b = np.sin(2 * np.pi * np.cumsum(f * (1 + 1.2 * np.exp(-tt * 30))) / SR) * np.exp(-tt * 22); x[a:a + len(b)] += b
    save("drip", loop(room(x, 1.2, .5, 3000)[:int(SR * d)], .5), .35, 0)
    d = .9; t = t_(d); save("slam", room(np.sin(2 * np.pi * np.cumsum(85 * np.exp(-t * 6)) / SR) * np.exp(-t * 7) * 2 + lp(nz(d), 1600) * np.exp(-t * 30) * 2, 1.2, .5, 1200), .95, .002)
    d = 2.2; n = int(SR * d); w = bp(nz(d), 1500, 5200) * np.abs(lp(nz(d), 7)) * env(n, (0, 0), (.3, 1), (1.7, .8), (d, 0)); save("whisper", w, .5)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); main(); scares(); print(len(os.listdir(OUT)), "sounds")
