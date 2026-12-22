"""Paints the small tiling textures. Usage: python tools/gen_textures.py (needs numpy, scipy, pillow)"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as gf
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures")
r = np.random.default_rng(3); N = 256
def n(s): x = gf(r.standard_normal((N, N)), s, mode="wrap"); return (x - x.min()) / (x.max() - x.min())
yy, xx = np.mgrid[0:N, 0:N]
def save(name, a): Image.fromarray((np.clip(a, 0, 1) * 255).astype("u1")).save(f"{OUT}/{name}.png")
def col(m, a, b): return np.array(a) * (1 - m[..., None]) + np.array(b) * m[..., None]
os.makedirs(OUT, exist_ok=True)
# wallpaper: sprigs that read as rows of closed eyes once you've noticed
u, v = (xx % 64 - 32) / 32, ((yy + 32 * (xx // 64 % 2)) % 64 - 32) / 32
lid = np.abs(v - .32 * (u ** 2) + .1) < .06; lid &= np.abs(u) < .62
lash = np.zeros_like(lid)
for k in (-.45, -.22, 0, .22, .45): lash |= (np.abs(u - k - (v + .02) * k * .9) < .035) & (v > .32 * k * k - .1) & (v < .32 * k * k + .16)
w = col(n(18), (.44, .43, .34), (.36, .37, .31)); w[(lid | lash)] *= .68
w *= (1 - .10 * (xx % 32 < 1.5))[..., None]; st = np.clip(n(26) * 1.8 - 1, 0, 1); w = w * (1 - .45 * st[..., None]) + np.array([.24, .18, .10]) * .45 * st[..., None]
save("wallpaper", w * (.9 + .2 * n(1.0))[..., None])
g = gf(r.standard_normal((N, N)), (18, .8), mode="wrap"); g = (g - g.min()) / np.ptp(g)
b = col(g, (.25, .17, .11), (.40, .29, .19)); pl = xx // 32; b *= (.8 + .3 * r.random(8)[pl])[..., None]; b[(xx % 32 < 1.6)] *= .3
for i in range(8): b[(pl == i) & (np.abs(yy - r.integers(N)) < 1)] *= .35
save("boards", b)
save("plaster", col(n(9), (.52, .50, .45), (.42, .40, .36)) * (.92 + .16 * n(1))[..., None] * (1 - .35 * np.clip(n(30) * 2 - 1.1, 0, 1))[..., None])
t = col(n(12), (.56, .57, .51), (.46, .48, .43)); t[(xx % 64 < 2) | (yy % 64 < 2)] = (.2, .19, .17); save("tiles", t * (.94 + .12 * n(1))[..., None])
wv = .5 + .25 * np.sin(xx * np.pi / 2) + .25 * np.sin(yy * np.pi / 2); save("cloth", col(wv * .5 + n(8) * .5, (.52, .54, .55), (.72, .72, .70)))
save("wood", col(g, (.22, .13, .08), (.34, .21, .13)))
save("metal", col(n(3), (.48, .50, .50), (.58, .60, .59)) * (1 - .4 * np.clip(n(10) * 2.4 - 1.5, 0, 1))[..., None])
save("carpet", col(n(.8), (.26, .11, .11), (.36, .17, .15)) * (1 - .22 * (np.abs(xx % 64 - 32) + np.abs(yy % 64 - 32) < 14))[..., None])
