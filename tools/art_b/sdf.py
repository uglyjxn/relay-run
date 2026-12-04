"""Tiny SDF sprite renderer: models built from 3D primitives, rendered orthographically
at pixel resolution, then shaded into pixel art (several styles) plus a normal map."""
import numpy as np
from dataclasses import dataclass, field
from typing import Callable, Optional

# ---------------------------------------------------------------- math helpers
def norm(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)

def rot_y(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])

def rot_x(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])

def rot_z(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])

def deg(d):
    return np.radians(d)

def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)

# ---------------------------------------------------------------- primitives
@dataclass
class Prim:
    kind: str
    mat: str
    c: np.ndarray = field(default_factory=lambda: np.zeros(3))
    R: np.ndarray = field(default_factory=lambda: np.eye(3))   # local->world rotation
    p: dict = field(default_factory=dict)
    k: float = 0.0          # smooth blend radius with what came before
    paint: Optional[Callable] = None  # (local_p, local_n) -> array of material names or None
    sub: bool = False       # subtract instead of union

    def local(self, P):
        return (P - self.c) @ self.R   # world -> local (R orthonormal)

    def dist(self, P):
        q = self.local(P)
        k = self.kind
        if k == 'ell':
            r = np.asarray(self.p['r'], float)
            k0 = np.linalg.norm(q / r, axis=-1)
            k1 = np.linalg.norm(q / (r * r), axis=-1)
            return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)
        if k == 'sph':
            return np.linalg.norm(q, axis=-1) - self.p['r']
        if k == 'cap':  # round cone from a to b (local), radii ra rb
            a = np.asarray(self.p['a'], float); b = np.asarray(self.p['b'], float)
            ra = self.p['ra']; rb = self.p.get('rb', ra)
            ba = b - a; l2 = ba @ ba
            pa = q - a
            h = np.clip((pa @ ba) / l2, 0, 1)
            r = ra + (rb - ra) * h
            return np.linalg.norm(pa - h[..., None] * ba, axis=-1) - r
        if k == 'box':
            b = np.asarray(self.p['b'], float); rr = self.p.get('r', 0.0)
            d = np.abs(q) - (b - rr)
            return np.linalg.norm(np.maximum(d, 0), axis=-1) + np.minimum(d.max(-1), 0) - rr
        if k == 'tor':
            R0, r0 = self.p['R'], self.p['r']
            xz = np.linalg.norm(q[..., [0, 2]], axis=-1) - R0
            return np.sqrt(xz ** 2 + q[..., 1] ** 2) - r0
        if k == 'cyl':
            h, r, rr = self.p['h'], self.p['r'], self.p.get('rr', 0.0)
            d = np.stack([np.linalg.norm(q[..., [0, 2]], axis=-1) - r + rr, np.abs(q[..., 1]) - h + rr], -1)
            return np.minimum(d.max(-1), 0) + np.linalg.norm(np.maximum(d, 0), axis=-1) - rr
        raise ValueError(k)


class Model:
    def __init__(self):
        self.prims: list[Prim] = []

    def add(self, kind, mat, c=(0, 0, 0), R=None, k=0.0, paint=None, sub=False, **p):
        self.prims.append(Prim(kind, mat, np.asarray(c, float), np.eye(3) if R is None else R, p, k, paint, sub))
        return self.prims[-1]

    def mirror_x(self, prim: Prim):
        """add a copy mirrored across x=0"""
        S = np.diag([-1.0, 1, 1])
        R = S @ prim.R @ S
        p = dict(prim.p)
        for key in ('a', 'b'):
            if key in p:
                p[key] = np.asarray(p[key], float) * np.array([-1, 1, 1])
        c = prim.c * np.array([-1, 1, 1])
        np_ = Prim(prim.kind, prim.mat, c, R, p, prim.k, prim.paint, prim.sub)
        self.prims.append(np_)
        return np_

    def sdf(self, P, want_mat=False):
        d = None
        dists = []
        for i, pr in enumerate(self.prims):
            di = pr.dist(P)
            if pr.sub:
                d = np.maximum(d, -di) if pr.k <= 0 else -smin(-d, di, pr.k)
                if want_mat:  # carve the hole out of the material lookup too
                    dists = [np.maximum(x, -di) if x is not None else None for x in dists]
                dists.append(None)
                continue
            d = di if d is None else smin(d, di, pr.k)
            dists.append(di if want_mat else None)
        if want_mat:
            best = None; mat = None
            for i, di in enumerate(dists):
                if di is None:
                    continue
                if best is None:
                    best = di.copy(); mat = np.full(di.shape, i, int)
                else:
                    m = di < best
                    best = np.where(m, di, best); mat = np.where(m, i, mat)
            return d, mat
        return d

# ---------------------------------------------------------------- camera / render
ELEV = deg(28)

def render(model: Model, W, H, yaw=0.0, anchor=(0.5, 0.88), elev=ELEV, scale=1.0, steps=96):
    """returns dict of buffers. anchor = where model origin (feet) lands, as canvas fraction"""
    f = np.array([0, -np.sin(elev), -np.cos(elev)])
    up = np.array([0, np.cos(elev), -np.sin(elev)])
    right = np.array([1.0, 0, 0])
    Ry = rot_y(yaw)
    ys, xs = np.mgrid[0:H, 0:W]
    u = (xs + 0.5 - anchor[0] * W) / scale
    v = (anchor[1] * H - (ys + 0.5)) / scale
    o = u[..., None] * right + v[..., None] * up - 200 * f
    # model rotated by yaw: transform rays into model space
    o = o @ Ry; d = np.broadcast_to(f @ Ry, o.shape).copy()
    o = o.reshape(-1, 3); d = d.reshape(-1, 3)
    t = np.zeros(len(o)); hit = np.zeros(len(o), bool); alive = np.ones(len(o), bool)
    for _ in range(steps):
        idx = np.nonzero(alive)[0]
        if len(idx) == 0:
            break
        P = o[idx] + d[idx] * t[idx, None]
        dist = model.sdf(P)
        t[idx] += dist * 0.9
        h = dist < 0.02
        hit[idx[h]] = True
        alive[idx[h]] = False
        alive[idx[t[idx] > 450]] = False
    P = o + d * t[:, None]
    # normals
    e = 0.05
    n = np.zeros_like(P)
    hi = np.nonzero(hit)[0]
    Ph = P[hi]
    for ax in range(3):
        dv = np.zeros(3); dv[ax] = e
        n[hi, ax] = model.sdf(Ph + dv) - model.sdf(Ph - dv)
    n[hi] /= np.linalg.norm(n[hi], axis=1, keepdims=True) + 1e-9
    _, mid = model.sdf(Ph, want_mat=True)
    mats = np.full(len(P), '', object)
    names = np.array([pr.mat for pr in model.prims], object)
    mats[hi] = names[mid]
    # paints
    for i, pr in enumerate(model.prims):
        if pr.paint is None:
            continue
        sel = hi[mid == i]
        if len(sel) == 0:
            continue
        lp = pr.local(P[sel]); ln = n[sel] @ pr.R
        res = pr.paint(lp, ln)
        if res is not None:
            m = res != None  # noqa
            mats[sel[m]] = res[m]
    # AO
    ao = np.ones(len(P))
    if len(hi):
        occ = np.zeros(len(hi))
        for i, hstep in enumerate([0.8, 1.8, 3.2, 5.0, 7.5]):
            dd = model.sdf(Ph + n[hi] * hstep)
            occ += (hstep - np.minimum(dd, hstep)) / (2 ** i)
        # ground contact occlusion
        occ += np.clip(1.5 - Ph[:, 1], 0, 1.5) * 0.25
        ao[hi] = np.clip(1 - occ * 0.12, 0, 1)
    # world normals (model space -> world/yaw space) and camera-space normals
    nw = n @ Ry.T
    ncam = np.stack([nw @ right, nw @ up, nw @ (-f)], -1)
    depth = np.where(hit, t, np.inf)
    return dict(W=W, H=H, hit=hit.reshape(H, W), n=nw.reshape(H, W, 3), ncam=ncam.reshape(H, W, 3),
                mat=mats.reshape(H, W), ao=ao.reshape(H, W), depth=depth.reshape(H, W),
                pos=(P @ Ry.T).reshape(H, W, 3), yaw=yaw)
