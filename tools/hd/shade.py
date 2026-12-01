"""Relights the Warm & Soft sprites for a more 3D look (alpha 0.4 preview).
Builds a height map from the silhouette (dome) plus the original shading as bump,
then lights it from the top-left: 6 quantised light steps, cool purple shadows,
warm highlights, one specular glint, a cool bounce rim on the lower-right edge and
contact darkening at the base. Pixel grid and silhouettes are unchanged.
Usage: python3 tools/shade.py <in_dir> <out_dir>"""
import sys, os, math, glob
from PIL import Image

L = (-0.55, -0.75, 0.62)
_n = math.sqrt(sum(c*c for c in L)); L = tuple(c/_n for c in L)
H = (L[0], L[1], L[2] + 1.0); _n = math.sqrt(sum(c*c for c in H)); H = tuple(c/_n for c in H)
SHADOW = (58, 34, 92)
WARM = (255, 240, 205)
RIM = (150, 215, 255)
STRENGTH = 1.0
STEPS = [0.50, 0.66, 0.82, 0.96, 1.08, 1.20]
EXTRUDE = 0
RIM_ON = True

def lum(c): return (0.299*c[0] + 0.587*c[1] + 0.114*c[2]) / 255.0
def mix(a, b, t): return tuple(int(round(a[i] + (b[i]-a[i])*t)) for i in range(3))

def shade(img):
    img = img.convert("RGBA"); w, h = img.size; px = img.load()
    m = [[px[x, y][3] > 0 for x in range(w)] for y in range(h)]
    def inside(x, y): return 0 <= x < w and 0 <= y < h and m[y][x]
    edge = [[m[y][x] and not all(inside(x+dx, y+dy) for dx, dy in ((1,0),(-1,0),(0,1),(0,-1))) for x in range(w)] for y in range(h)]
    # chamfer distance to the outside
    INF = 99.0
    d = [[(0.0 if not m[y][x] else INF) for x in range(w)] for y in range(h)]
    for _ in range(2):
        for y in range(h):
            for x in range(w):
                if not m[y][x]: continue
                for dx, dy, c in ((-1,0,1),(0,-1,1),(-1,-1,1.41),(1,-1,1.41)):
                    xx, yy = x+dx, y+dy
                    v = d[yy][xx] if 0 <= xx < w and 0 <= yy < h else 0.0
                    d[y][x] = min(d[y][x], v + c)
        for y in range(h-1, -1, -1):
            for x in range(w-1, -1, -1):
                if not m[y][x]: continue
                for dx, dy, c in ((1,0,1),(0,1,1),(1,1,1.41),(-1,1,1.41)):
                    xx, yy = x+dx, y+dy
                    v = d[yy][xx] if 0 <= xx < w and 0 <= yy < h else 0.0
                    d[y][x] = min(d[y][x], v + c)
    R = max(2.5, min(w, h) / (4.5 / STRENGTH))
    hm = [[0.0]*w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if m[y][x]:
                t = min(d[y][x], R) / R
                hm[y][x] = math.sqrt(1 - (1 - t)**2) * R * 0.9 + lum(px[x, y]) * 0.6
    def hv(x, y): return hm[y][x] if inside(x, y) else 0.0
    out = Image.new("RGBA", (w, h)); op = out.load()
    best = (-1.0, None)
    ys = [y for y in range(h) if any(m[y])]; bottom = max(ys) if ys else h-1
    for y in range(h):
        for x in range(w):
            c = px[x, y]
            if c[3] == 0: op[x, y] = (0, 0, 0, 0); continue
            if edge[y][x] and lum(c) < 0.25:
                # outline: keep, warm it slightly on the lit side
                lit = (not inside(x-1, y)) or (not inside(x, y-1))
                op[x, y] = (mix(c[:3], (120, 70, 60), 0.18 if lit else 0.0)) + (c[3],); continue
            gx = (hv(x+1, y) - hv(x-1, y)) / 2.0
            gy = (hv(x, y+1) - hv(x, y-1)) / 2.0
            n = (-gx, -gy, 1.0); nn = math.sqrt(sum(a*a for a in n)); n = tuple(a/nn for a in n)
            diff = max(0.0, sum(n[i]*L[i] for i in range(3)))
            k = 0.25 + 0.95 * diff
            step = STEPS[min(len(STEPS)-1, max(0, int((k - 0.25) / 0.95 * len(STEPS))))]
            base = c[:3]
            step = 1.0 + (step - 1.0) * STRENGTH
            if step < 1.0:
                col = mix(base, SHADOW, min(0.7, (1.0 - step) * 0.95))
            else:
                col = mix(base, WARM, min(0.22, (step - 1.0) * 0.9))
            # cool bounce light on the lower-right rim
            if RIM_ON and (not inside(x+1, y+1) or not inside(x+1, y)) and (not edge[y][x] or lum(c) >= 0.25) and diff < 0.75:
                col = mix(col, RIM, min(0.6, 0.28 * STRENGTH))
            # contact darkening at the base
            if y >= bottom - 1:
                col = mix(col, SHADOW, 0.25 * STRENGTH)
            spec = sum(n[i]*H[i] for i in range(3))
            if spec > best[0] and not edge[y][x]: best = (spec, (x, y))
            op[x, y] = col + (c[3],)
    if best[1]:
        x, y = best[1]; c = op[x, y]
        op[x, y] = mix(c[:3], (255, 252, 238), 0.75) + (c[3],)
    if EXTRUDE > 0:
        out = extrude(out, EXTRUDE)
    return out

def extrude(img, depth):
    """Adds a darker side face below the silhouette so the sprite reads as a raised block."""
    w, h = img.size; src = img.load()
    out = Image.new("RGBA", (w, h)); op = out.load()
    for y in range(h):
        for x in range(w):
            op[x, y] = src[x, y]
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0: continue
            for k in range(1, depth + 1):
                if y - k >= 0 and src[x, y - k][3] > 0:
                    c = src[x, y - k]
                    op[x, y] = mix(c[:3], SHADOW, 0.55 + 0.15 * k) + (255,)
                    break
    return out

if __name__ == "__main__":
    if len(sys.argv) > 3: STRENGTH = float(sys.argv[3])
    if len(sys.argv) > 4: EXTRUDE = int(sys.argv[4])
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(dst, exist_ok=True)
    for f in sorted(glob.glob(os.path.join(src, "*.png"))):
        shade(Image.open(f)).save(os.path.join(dst, os.path.basename(f)))
        print("shaded", os.path.basename(f))
