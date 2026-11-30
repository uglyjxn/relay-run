"""Generates the new Warm & Soft enemy sprites (Darter, Harrier, Mender, Breaker).
Shapes are polygons/ellipses on a pixel grid; shading is lit from the top-left
(1 highlight .. 5 deep), with a coloured outline, matching the alpha 0.2.1 sprites."""
import sys, math
from PIL import Image

def hexc(h): return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)

class Canvas:
    def __init__(s, w, h, outline):
        s.w, s.h = w, h
        s.part = [[None]*w for _ in range(h)]   # ramp name per pixel
        s.ramps = {}
        s.outline = hexc(outline)
        s.over = {}   # (x,y) -> colour (details drawn after shading)
    def ramp(s, name, cols): s.ramps[name] = [hexc(c) for c in cols]
    def fill(s, name, test):
        for y in range(s.h):
            for x in range(s.w):
                if test(x + 0.5, y + 0.5): s.part[y][x] = name
    def ellipse(s, name, cx, cy, rx, ry):
        s.fill(name, lambda x, y: ((x-cx)/rx)**2 + ((y-cy)/ry)**2 <= 1.0)
    def poly(s, name, pts):
        def inside(x, y):
            c = False; n = len(pts)
            for i in range(n):
                x1, y1 = pts[i]; x2, y2 = pts[(i+1) % n]
                if (y1 > y) != (y2 > y) and x < (x2-x1)*(y-y1)/(y2-y1) + x1: c = not c
            return c
        s.fill(name, inside)
    def rect(s, name, x0, y0, x1, y1):
        s.fill(name, lambda x, y: x0 <= x < x1 and y0 <= y < y1)
    def clear(s, test):
        for y in range(s.h):
            for x in range(s.w):
                if test(x+0.5, y+0.5): s.part[y][x] = None
    def px(s, x, y, col): s.over[(x, y)] = hexc(col)
    def get(s, x, y):
        if 0 <= x < s.w and 0 <= y < s.h: return s.part[y][x]
        return None
    def render(s):
        img = Image.new("RGBA", (s.w, s.h), (0, 0, 0, 0))
        for y in range(s.h):
            for x in range(s.w):
                p = s.part[y][x]
                if p is None:
                    if any(s.get(x+dx, y+dy) for dx, dy in ((1,0),(-1,0),(0,1),(0,-1))):
                        img.putpixel((x, y), s.outline)
                    continue
                r = s.ramps[p]
                same = lambda dx, dy: s.get(x+dx, y+dy) == p
                t = 2
                if not same(-1, -1) or not same(0, -1) and not same(-1, 0): t = 0
                elif not same(-2, -2) or not same(0, -2): t = 1
                if not same(1, 1) or not same(0, 1):
                    t = 4 if (not same(0, 1)) else 3
                elif not same(2, 2) and t == 2: t = 3
                img.putpixel((x, y), r[t])
        for (x, y), c in s.over.items():
            img.putpixel((x, y), c)
        return img

def darter():
    c = Canvas(16, 14, "2a1608")
    c.ramp("wing", ["ffe9a8", "f6c45a", "dd9636", "a8601e", "6a3812"])
    c.ramp("body", ["ffd08a", "f39a4a", "d0682e", "963a1e", "5a2010"])
    # swept wings (top and bottom), body dart pointing right
    c.poly("wing", [(1, 0.5), (4, 1.5), (10, 6.5), (6, 7.2), (2.5, 3)])
    c.poly("wing", [(1, 13.5), (4, 12.5), (10, 7.8), (6, 7.2), (2.5, 11)])
    c.poly("body", [(2, 6), (8, 5.2), (12.5, 5.6), (15.5, 7.2), (12.5, 8.8), (8, 9.2), (2, 8.4)])
    c.poly("body", [(0, 5.4), (3, 6.6), (3, 7.8), (0, 9)])   # tail fork
    c.clear(lambda x, y: x < 1.2 and 6.8 < y < 7.6)
    c.px(12, 6, "e8fbff"); c.px(13, 6, "38d0ff"); c.px(12, 7, "1a3a50")   # eye
    c.px(15, 7, "fff4d0")
    return c.render()

def harrier():
    c = Canvas(18, 16, "1c1026")
    c.ramp("wing", ["e6c6f4", "b88ad8", "8a5cb4", "5e3888", "3a1e5c"])
    c.ramp("body", ["d8b0e8", "a476c8", "7a4ea4", "54307c", "341a50"])
    c.ramp("ear", ["f4c8e0", "d48ab8", "a85c90", "783a68", "4a1e44"])
    # bat wings: scalloped lower edge
    c.poly("wing", [(0, 3), (5, 4), (8, 6.5), (8.5, 10), (6, 9), (4.5, 11), (3, 9), (0.5, 9.5)])
    c.poly("wing", [(18, 3), (13, 4), (10, 6.5), (9.5, 10), (12, 9), (13.5, 11), (15, 9), (17.5, 9.5)])
    c.ellipse("body", 9, 9.2, 3.4, 4.2)
    c.poly("ear", [(6.4, 7), (6.8, 2.5), (8.6, 5.6)])
    c.poly("ear", [(11.6, 7), (11.2, 2.5), (9.4, 5.6)])
    c.poly("body", [(7.5, 13), (9, 15.5), (10.5, 13)])  # tail tuft
    for x, y in ((7, 8), (10, 8)): c.px(x, y, "ffe066")
    for x, y in ((8, 8), (11, 8)): c.px(x, y, "fff8c8")
    c.px(8, 10, "f4f0ff"); c.px(10, 10, "f4f0ff"); c.px(9, 10, "341a50")  # fangs
    return c.render()

def mender():
    c = Canvas(16, 16, "10201a")
    c.ramp("robe", ["d6f2c4", "9cd486", "64ac6a", "3c7c58", "22503c"])
    c.ramp("hood", ["c4e8b4", "86c078", "56985e", "36704e", "1e4434"])
    c.ramp("lamp", ["fff8e0", "ffe8a8", "ffd070", "e0a040", "a06a28"])
    c.poly("robe", [(3, 15.5), (5, 7), (11, 7), (13, 15.5)])
    c.ellipse("hood", 8, 6, 4.2, 4.4)
    c.ellipse("lamp", 13, 10, 2.2, 2.6)
    c.rect("hood", 12, 12, 14, 15)   # lamp handle / arm
    # face shadow + eyes
    for x in range(6, 11):
        for y in range(5, 8): c.px(x, y, "1e4434")
    c.px(7, 6, "e8fff0"); c.px(9, 6, "e8fff0")
    # green cross stitched on the robe
    for (x, y) in ((8, 10), (7, 11), (8, 11), (9, 11), (8, 12)): c.px(x, y, "f0fff0")
    c.px(12, 9, "ffffff")
    return c.render()

def breaker():
    c = Canvas(32, 32, "1a1210")
    c.ramp("stone", ["f0dcc0", "c8a888", "947658", "644c3a", "3c2c22"])
    c.ramp("plate", ["e4d0c8", "b49c98", "84706e", "5a4a4a", "382c2e"])
    c.ramp("core", ["fff0c0", "ffc070", "ff8a3a", "d0502a", "8a2a1c"])
    c.ramp("horn", ["fff4e0", "e8d0a8", "c0a070", "8a6a44", "5a4028"])
    # legs
    c.rect("stone", 8, 24, 13, 31)
    c.rect("stone", 19, 24, 24, 31)
    # torso
    c.ellipse("stone", 16, 17, 11, 9)
    # shoulder plates
    c.ellipse("plate", 6, 13, 5, 4.5)
    c.ellipse("plate", 26, 13, 5, 4.5)
    # big right fist / maul arm
    c.ellipse("stone", 28.5, 22, 3.4, 4.6)
    c.rect("plate", 26, 25, 32, 29)
    # left arm
    c.ellipse("stone", 3.5, 20, 3, 4.2)
    # head with horns
    c.ellipse("plate", 16, 8.5, 6, 5)
    c.poly("horn", [(10.5, 7), (6, 1), (8.5, 0.5), (12.5, 5)])
    c.poly("horn", [(21.5, 7), (26, 1), (23.5, 0.5), (19.5, 5)])
    # glowing core in the chest
    c.ellipse("core", 16, 18, 3.4, 3.4)
    # visor
    for x in range(12, 21): c.px(x, 9, "2a1c1a")
    for x in (13, 14, 18, 19): c.px(x, 9, "ff9a4a")
    c.px(15, 17, "ffffff")
    # cracks
    for (x, y) in ((8, 19), (9, 20), (9, 21), (23, 20), (24, 21)): c.px(x, y, "3c2c22")
    return c.render()

out = sys.argv[1]
for name, fn in (("darter", darter), ("harrier", harrier), ("mender", mender), ("breaker", breaker)):
    fn().save(f"{out}/{name}.png")
print("ok")
