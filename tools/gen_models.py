"""Sculpts every organic mesh in the game from signed distance fields and writes .glb.
Usage: python tools/gen_models.py [name ...]     (needs numpy, scikit-image)"""
import json, os, struct, sys
import numpy as np
from skimage.measure import marching_cubes

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models")
V = lambda *a: np.array(a, float)

# ---------- sdf helpers -------------------------------------------------
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)
def ell(p, c, r):
    q = p - c; r = np.asarray(r, float)
    k0 = np.linalg.norm(q / r, axis=-1); k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
def cap(p, a, b, ra, rb=None):
    rb = ra if rb is None else rb
    a, b = np.asarray(a, float), np.asarray(b, float)
    ba = b - a; t = np.clip(((p - a) @ ba) / max(ba @ ba, 1e-9), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ba, axis=-1) - (ra + (rb - ra) * t)
def noise(p, f, s=0):
    return np.sin(p[..., 0] * f + 1.3 + s) * np.sin(p[..., 1] * f * 1.13 + s * 2.1) * np.sin(p[..., 2] * f * .91 + 2.2 + s)
def blend(c, w, to): return c * (1 - w[:, None]) + V(*to) * w[:, None]

def mesh(sdf, lo, hi, step, color, name):
    lo, hi = np.array(lo, float), np.array(hi, float)
    ax = [np.arange(lo[i], hi[i] + step, step) for i in range(3)]
    d = sdf(np.stack(np.meshgrid(*ax, indexing="ij"), -1))
    v, f, _, _ = marching_cubes(d, 0, spacing=(step,) * 3)
    v = v + lo
    e = step * .5
    n = np.stack([sdf(v + e * np.eye(3)[i]) - sdf(v - e * np.eye(3)[i]) for i in range(3)], -1)
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    # glTF front faces are counter-clockwise: make every face agree with its normal
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    flip = (fn * n[f[:, 0]]).sum(1) < 0
    f = f.copy(); f[flip] = f[flip][:, ::-1]
    # cheap cavity occlusion: how much solid sits just above the surface
    occ = sum(np.clip(1 - sdf(v + n * step * r) / (step * r), 0, 1) for r in (2, 4, 7))
    ao = np.clip(1.05 - occ / 3 * .9, .15, 1)
    glb(name, v, n, np.clip(color(v, n) * ao[:, None], 0, 1), f)
    print(f"{name}: {len(v)} verts {len(f)} tris", flush=True)

def glb(name, v, n, c, f):
    c = np.concatenate([c, np.ones((len(c), 1))], 1)
    views, off, blob = [], 0, b""
    for i, b in enumerate([v.astype("<f4"), n.astype("<f4"), c.astype("<f4"), f.astype("<u4").reshape(-1)]):
        raw = b.tobytes()
        views.append(dict(buffer=0, byteOffset=off, byteLength=len(raw), target=34963 if i == 3 else 34962))
        blob += raw; off += len(raw)
    acc = [dict(bufferView=0, componentType=5126, count=len(v), type="VEC3", min=v.astype("f4").min(0).tolist(), max=v.astype("f4").max(0).tolist()),
           dict(bufferView=1, componentType=5126, count=len(v), type="VEC3"),
           dict(bufferView=2, componentType=5126, count=len(v), type="VEC4"),
           dict(bufferView=3, componentType=5125, count=int(f.size), type="SCALAR")]
    j = dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=name)],
             meshes=[dict(name=name, primitives=[dict(attributes=dict(POSITION=0, NORMAL=1, COLOR_0=2), indices=3)])],
             accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))])
    js = json.dumps(j).encode(); js += b" " * (-len(js) % 4)
    with open(f"{OUT}/{name}.glb", "wb") as fh:
        fh.write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)))
        fh.write(struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + blob)

# ---------- Ivo's head: y up, faces +z, metres -----------------------------
EYE = (.034, .012, .073)
def sym(p):
    s = p.copy(); s[..., 0] = np.abs(s[..., 0]); return s
def head_sdf(p, mouth=True, gaunt=1.0):
    s = sym(p)
    d = ell(s, V(0, .045, -.012), (.077, .094, .097))
    d = smin(d, ell(s, V(0, -.035, .028), (.052, .072, .058)), .03)
    d = smin(d, ell(s, V(0, -.092, .062), (.021, .016, .016)), .022)
    d = smin(d, cap(s, (.056, -.012, .05), (.068, -.004, .012), .012, .010), .02)
    d = smin(d, cap(s, (.012, .036, .087), (.048, .032, .070), .009, .008), .014)
    d = smax(d, -ell(s, V(.056, -.047, .052), (.018, .026, .024 * gaunt)), .022)
    d = smax(d, -ell(s, V(*EYE) + V(0, 0, .012), (.0215, .0150, .021)), .009)
    d = smin(d, cap(s, (0, .018, .088), (0, -.018, .110), .0065, .0095), .010)
    d = smin(d, ell(s, V(.010, -.022, .099), (.0075, .006, .009)), .005)
    d = smax(d, -ell(s, V(.006, -.029, .106), (.0032, .003, .005)), .002)
    if mouth:
        d = smin(d, cap(s, (0, -.048, .090), (.018, -.051, .080), .0062, .004), .006)
        d = smin(d, cap(s, (0, -.062, .088), (.016, -.060, .080), .0068, .004), .006)
        d = smax(d, -ell(s, V(0, -.0555, .096), (.021, .0034, .018)), .003)
    d = smin(d, ell(s, V(.081, .004, -.008), (.007, .030, .018)), .006)
    return smax(d, -ell(s, V(.089, .006, -.002), (.006, .018, .009)), .005)
def bust_sdf(p):
    d = head_sdf(p); s = sym(p)
    d = smin(d, cap(s, (0, -.05, -.02), (0, -.19, -.035), .044, .047), .025)
    d = smin(d, cap(s, (.012, -.17, .012), (.046, -.075, -.02), .008, .008), .012)
    d = smin(d, cap(s, (0, -.235, -.05), (.155, -.245, -.055), .052, .046), .05)
    d = smin(d, cap(s, (.012, -.196, .004), (.14, -.196, -.02), .008, .007), .014)
    d = smin(d, ell(s, V(0, -.35, -.05), (.155, .15, .075)), .05)
    return smax(d, -ell(s, V(0, -.165, .022), (.0095, .0095, .02)), .004)
def skin(v, n):
    c = np.tile(V(.71, .60, .53), (len(v), 1)) * (1 + .05 * noise(v, 90))[:, None]
    x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
    c = blend(c, .55 * np.exp(-(((x - .034) / .021) ** 2 + ((y - .006) / .017) ** 2)) * (z > .03), (.34, .19, .24))
    c = blend(c, .6 * np.exp(-((x / .024) ** 4 + ((y + .0555) / .012) ** 4)) * (z > .06), (.42, .23, .24))
    hair = 1 / (1 + np.exp(np.clip(-(y - .083 - .9 * (z - .02) + .012 * noise(v, 260)) * 260, -50, 50))) * (z < .078)
    c = blend(c, hair, (.12, .09, .08))
    return c * (1 - np.clip((-y - .045) / .03, 0, 1) * (y > -.12) * .22)[:, None]

# ---------- the walker ----------------------------------------------------
def rot(ax, a):
    c, s = np.cos(a), np.sin(a)
    return {"x": V([1, 0, 0], [0, c, -s], [0, s, c]), "y": V([c, 0, s], [0, 1, 0], [-s, 0, c]), "z": V([c, -s, 0], [s, c, 0], [0, 0, 1])}[ax]
def figure(J, R, noisek=.0024):
    """J: joints in metres, R: head rotation. Emaciated, over-long, and it has no mouth."""
    def f(p):
        d = cap(p, J["pelvis"], J["spine"], .085, .075)
        d = smin(d, ell(p, J["chest"], (.135, .17, .10)), .10)
        up = J["neck"] - J["chest"]
        for i in range(5):
            c0 = J["chest"] + up * (-.55 + i * .28)
            for sx in (-1, 1):
                d = smin(d, cap(p, c0 + V(sx * .02, 0, .095), c0 + V(sx * .125, .02, .02), .008), .010)
        d = smin(d, cap(p, J["chest"] + up * .7, J["head"] - R @ V(0, .06, .01), .040, .034), .05)
        for s in "LR":
            sh, el, h, kn, an = (J[k + s] for k in ("sh", "el", "wr", "kn", "an"))
            d = smin(d, cap(p, J["chest"] + up * .62, sh, .05, .040), .05)
            d = smin(d, cap(p, sh, el, .036, .024), .022)
            d = smin(d, cap(p, el, h, .027, .016), .016)
            dr = J["ha" + s] / np.linalg.norm(J["ha" + s])
            sd = np.cross(dr, V(.2, .3, 1)); sd /= np.linalg.norm(sd); bend = np.cross(sd, dr)
            d = smin(d, cap(p, h, h + dr * .075, .018, .026), .015)
            for o, L in ((-.028, .12), (-.010, .15), (.010, .14), (.028, .11)):
                k = h + dr * .085 + sd * o; m = k + dr * L * .5 + sd * o * .5
                t = m + dr * L * .45 + bend * L * .35 * J.get("curl", 1)
                d = smin(d, cap(p, k, m, .0095, .008), .006); d = smin(d, cap(p, m, t, .008, .005), .004)
            d = smin(d, cap(p, h + dr * .03 - sd * .02, h + dr * .09 - sd * .075, .010, .006), .008)
            d = smin(d, cap(p, J["pelvis"], J["hip" + s], .075, .06), .04)
            d = smin(d, cap(p, J["hip" + s], kn, .060, .036), .03)
            d = smin(d, ell(p, kn, (.042, .042, .042)), .02)
            d = smin(d, cap(p, kn, an, .038, .022), .02)
            d = smin(d, cap(p, an, an + J["ft" + s], .026, .020), .02)
        d = smin(d, head_sdf((p - J["head"]) @ R / 1.12, mouth=False, gaunt=1.25) * 1.12, .02)
        return d + noisek * noise(p, 38)
    def col(v, n):
        c = np.tile(V(.52, .47, .45), (len(v), 1)) * (1 + .16 * noise(v, 21) + .08 * noise(v, 70, 2))[:, None]
        q = (v - J["head"]) @ R / 1.12
        x, near = np.abs(q[:, 0]), np.linalg.norm(q, axis=1) < .14
        c *= (1 - .93 * np.exp(-(((x - .034) / .024) ** 2 + ((q[:, 1] - .008) / .02) ** 2)) * (q[:, 2] > .03) * near)[:, None]
        # a bruise where the mouth should be
        c = blend(c, .5 * np.exp(-((x / .03) ** 4 + ((q[:, 1] + .055) / .012) ** 2)) * (q[:, 2] > .05) * near, (.30, .12, .14))
        for s in "LR":
            for k, r in (("wr", .30), ("an", .2)):
                c *= (1 - .55 * np.clip(1 - np.linalg.norm(v - J[k + s], axis=1) / r, 0, 1))[:, None]
        return c
    return f, col

def pose(**k):
    J = dict(pelvis=V(0, 1.02, 0), spine=V(0, 1.2, .02), chest=V(0, 1.42, .06), neck=V(0, 1.62, .13), head=V(0, 1.77, .24),
             shL=V(.19, 1.56, .08), shR=V(-.19, 1.56, .08), elL=V(.30, 1.18, .02), elR=V(-.30, 1.18, .02),
             wrL=V(.30, .80, .14), wrR=V(-.30, .80, .14), haL=V(0, -1, .15), haR=V(0, -1, .15),
             hipL=V(.10, .98, 0), hipR=V(-.10, .98, 0), knL=V(.12, .52, .08), knR=V(-.12, .52, .08),
             anL=V(.12, .05, -.04), anR=V(-.12, .05, -.04), ftL=V(.02, -.02, .16), ftR=V(-.02, -.02, .16))
    J.update(k); return J

EAR = V(.25, .9, -.1)     # right hand cupped to the ear, as if to a receiver
POSES = {
 "walker_0": (pose(pelvis=V(0, .42, -.42), spine=V(0, .52, -.25), chest=V(0, .60, 0), neck=V(0, .66, .22), head=V(.02, .70, .37),
        shL=V(.19, .60, .14), shR=V(-.19, .60, .14), elL=V(.38, .36, .34), elR=V(-.36, .42, .12), wrL=V(.24, .06, .60), wrR=V(-.40, .06, .26),
        haL=V(.1, -.08, 1), haR=V(-.2, -.08, 1), hipL=V(.10, .40, -.44), hipR=V(-.10, .40, -.44), knL=V(.30, .10, -.30), knR=V(-.16, .08, -.82),
        anL=V(.36, .05, -.74), anR=V(-.42, .06, -1.12), ftL=V(.08, -.01, -.14), ftR=V(-.13, 0, .08), curl=.2), rot("x", -.35) @ rot("z", .35)),
 "walker_1": (pose(chest=V(.02, 1.36, .16), neck=V(.03, 1.50, .30), head=V(.05, 1.58, .44), spine=V(0, 1.18, .06), shL=V(.20, 1.44, .20), shR=V(-.17, 1.48, .20),
        elL=V(.34, 1.12, .34), wrL=V(.30, .92, .66), haL=V(0, -.2, 1), elR=V(-.40, 1.30, .38), wrR=V(-.13, 1.55, .46), haR=EAR,
        knL=V(.14, .54, .26), anL=V(.14, .05, .22), knR=V(-.12, .50, -.10), anR=V(-.20, .10, -.46), ftR=V(-.14, -.05, .07)), rot("x", .18) @ rot("z", -.45)),
 "walker_2": (pose(chest=V(-.04, 1.40, .10), neck=V(-.07, 1.57, .20), head=V(-.12, 1.68, .31), shL=V(.15, 1.54, .12), shR=V(-.23, 1.46, .12),
        elL=V(.26, 1.20, -.04), wrL=V(.33, .82, -.10), elR=V(-.46, 1.30, .28), wrR=V(-.28, 1.63, .34), haR=EAR, haL=V(.1, -1, -.05),
        knR=V(-.13, .55, .24), anR=V(-.24, .05, .24), ftR=V(-.15, -.02, .06), knL=V(.12, .50, -.06), anL=V(.13, .09, -.38)), rot("z", .55) @ rot("x", .05)),
 "walker_3": (pose(head=V(0, 1.79, .22), elL=V(.27, 1.20, .30), wrL=V(.17, 1.02, .62), haL=V(-.1, .25, 1), elR=V(-.42, 1.42, .22), wrR=V(-.17, 1.74, .26), haR=EAR),
        rot("x", -.10) @ rot("z", -.22)),
}
FALLEN = (pose(pelvis=V(0, .13, 0), spine=V(.03, .14, .16), chest=V(.02, .15, .36), neck=V(-.02, .14, .55), head=V(-.06, .13, .69),
        shL=V(.19, .12, .48), shR=V(-.18, .14, .48), elL=V(.44, .06, .56), elR=V(-.36, .06, .28), wrL=V(.60, .05, .80), wrR=V(-.22, .05, .04),
        haL=V(.3, .05, 1), haR=V(.5, 0, -1), hipL=V(.10, .12, -.02), hipR=V(-.10, .12, -.02), knL=V(.34, .10, -.34), knR=V(-.14, .08, -.46),
        anL=V(.10, .06, -.66), anR=V(-.16, .06, -.90), ftL=V(-.1, .02, -.13), ftR=V(-.09, .02, -.12), curl=.4), rot("x", -1.35) @ rot("y", .5))
def fallen_col(v, n):
    c = np.tile(V(.62, .50, .43), (len(v), 1))
    c[(v[:, 2] < .53) & (np.linalg.norm(v - FALLEN[0]["wrR"], axis=1) > .1)] = V(.17, .20, .29)
    c[v[:, 2] < -.02] = V(.13, .12, .13)
    c[(np.linalg.norm(v - FALLEN[0]["head"], axis=1) < .15) & (v[:, 2] > .72)] = V(.12, .09, .08)
    return c

# ---------- what it looks like when it finally gets a mouth ------------------
def scream_sdf(p):
    s = sym(p)
    q = p.copy(); q[..., 1] = np.where(p[..., 1] < -.03, -.03 + (p[..., 1] + .03) * .62, p[..., 1])   # jaw dragged down
    d = head_sdf(q, mouth=False, gaunt=1.5) * .75
    d = smax(d, -ell(s, V(.034, .012, .085), (.024, .020, .030)), .006)
    d = smax(d, -ell(p, V(0, -.098, .085), (.034, .058, .050)), .006)
    for x, k in ((-.021, .004), (-.008, -.003), (.006, .004), (.019, -.002)):      # skin that hasn't finished tearing
        d = smin(d, cap(p, (x, -.040, .092), (x + k, -.155, .070), .0030, .0022), .005)
    d = smin(d, cap(s, (0, -.10, -.02), (0, -.24, -.05), .036, .040), .03)
    d = smin(d, cap(s, (0, -.27, -.05), (.17, -.30, -.07), .045, .036), .05)
    return smin(d, ell(s, V(0, -.42, -.06), (.13, .17, .08)), .06)
def scream_col(v, n):
    c = np.tile(V(.60, .55, .52), (len(v), 1)) * (1 + .18 * noise(v, 34) + .08 * noise(v, 110, 2))[:, None]
    x = np.abs(v[:, 0]); front = v[:, 2] > .02
    c = blend(c, .97 * np.exp(-(((x - .034) / .024) ** 4 + ((v[:, 1] - .010) / .021) ** 4)) * front, (.01, .01, .01))
    c = blend(c, .92 * np.exp(-((x / .036) ** 6 + ((v[:, 1] + .098) / .060) ** 6)) * front, (.10, .015, .02))
    return c

# ---------- first person: one hand, one bag ---------------------------------
def hand_sdf(p):
    w = V(.035, -.045, .095)
    d = cap(p, (.05, -.20, .30), w, .036, .024)
    d = smin(d, ell(p, V(.012, .012, .078), (.040, .034, .024)), .03)
    for x, L in ((-.030, .92), (-.008, 1.05), (.014, 1.0), (.035, .82)):
        k = V(x, .046, .062); m = V(x * 1.12, .075, .062 - .048 * L); t = V(x * 1.15, .060, .062 - .092 * L); u = V(x * 1.12, .034, .062 - .112 * L)
        d = smin(d, cap(p, k, m, .0115, .0100), .010); d = smin(d, cap(p, m, t, .0102, .0088), .004); d = smin(d, cap(p, t, u, .0088, .0070), .004)
        d = smin(d, ell(p, k, (.012, .011, .012)), .008)
    d = smin(d, cap(p, (-.02, -.005, .080), (-.055, -.040, .058), .015, .011), .014)
    return smin(d, cap(p, (-.055, -.040, .058), (-.060, -.058, .020), .011, .008), .005)
def hand_col(v, n):
    c = np.tile(V(.70, .54, .47), (len(v), 1)) * (1 + .06 * noise(v, 120))[:, None]
    c = blend(c, .25 * np.clip(noise(v, 60, 1) * .5 + .3, 0, 1) * (v[:, 1] > .03), (.55, .22, .2))
    sl = v[:, 2] > .15
    c[sl] = V(.21, .25, .27) * (1 + .12 * np.sin(v[sl, 1] * 500))[:, None]
    return c
def bag_sdf(p):
    d = ell(p, V(0, 0, 0), (.115, .056, .056))
    d = smin(d, cap(p, (.10, 0, 0), (.150, 0, 0), .020), .012); d = smin(d, cap(p, (-.10, 0, 0), (-.165, 0, 0), .017, .015), .012)
    d = smin(d, cap(p, (-.165, 0, 0), (-.165, -.05, 0), .015, .013), .006)
    return d - .0012 * np.sin(p[..., 0] * 330) * (np.abs(p[..., 0]) < .09)
def bag_col(v, n):
    c = np.tile(V(.36, .46, .47), (len(v), 1)); c[np.abs(v[:, 0]) > .102] = V(.20, .22, .24); return c

# ---------- Nell, as he sees her --------------------------------------------
def nell_sdf(p):
    s = sym(p)
    d = smin(head_sdf(p, gaunt=.6), ell(s, V(0, .062, -.036), (.090, .098, .092)), .012)
    d = smin(d, ell(s, V(.078, -.03, -.03), (.020, .095, .05)), .015)
    d = smin(d, cap(s, (0, -.06, -.02), (0, -.17, -.03), .040, .046), .02)
    d = smin(d, cap(s, (0, -.24, -.04), (.17, -.27, -.045), .055, .055), .05)
    return smin(d, ell(s, V(0, -.42, -.03), (.18, .2, .10)), .06)
def nell_col(v, n):
    c = np.tile(V(.62, .47, .41), (len(v), 1)); x, y, z = np.abs(v[:, 0]), v[:, 1], v[:, 2]
    face = ((x / .062) ** 2 + ((y + .012) / .085) ** 2 < 1) & (z > .02)
    hair = ~face & (y > -.13); c[hair] = V(.17, .12, .10) * (1 + .25 * np.sin(v[hair, 0] * 700))[:, None]
    c[face & (((x - .034) / .019) ** 2 + ((y - .010) / .012) ** 2 < 1)] = V(.05, .04, .04)
    c[face & ((x / .021) ** 2 + ((y + .055) / .009) ** 2 < 1)] = V(.45, .2, .2)
    c[y < -.2] = V(.21, .25, .27); return c

def build(w):
    if w == "ivo": mesh(bust_sdf, (-.24, -.50, -.15), (.24, .16, .14), .0042, skin, w)
    elif w == "nell": mesh(nell_sdf, (-.27, -.62, -.15), (.27, .18, .15), .0055, nell_col, w)
    elif w == "hand": mesh(hand_sdf, (-.09, -.26, -.08), (.12, .12, .35), .0038, hand_col, w)
    elif w == "bag": mesh(bag_sdf, (-.19, -.08, -.08), (.18, .08, .08), .0045, bag_col, w)
    elif w == "scream": mesh(scream_sdf, (-.26, -.62, -.18), (.26, .16, .15), .0045, scream_col, w)
    elif w == "fallen": mesh(figure(*FALLEN, noisek=0)[0], (-.62, -.02, -1.1), (.85, .36, 1.05), .014, fallen_col, w)
    else:
        f, c = figure(*POSES[w])
        pts = np.array([v for k, v in POSES[w][0].items() if isinstance(v, np.ndarray) and k[:2] not in ("ha", "ft")])
        mesh(f, np.minimum(pts.min(0) - .24, [9, -.03, 9]), pts.max(0) + [.24, .24, .32], .013, c, w)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for w in sys.argv[1:] or ["ivo", "nell", "hand", "bag", "fallen", "scream", *POSES]: build(w)
