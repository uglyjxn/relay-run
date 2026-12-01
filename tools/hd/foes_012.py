"""Alpha 0.12 foes (jan picked them from the enemy mock-ups, 2026-12-01): Broodsack + its Mites,
Sapper + its powder keg, Glimmer. Same Warm & Soft HD kit as hd_sprites.py; registered in its CHARS."""


def broodsack(c):
    c.ramp("sack", ["ffe4f0", "f0b0cc", "d080a8", "9a5480", "5e2c50"])
    c.ramp("leg", ["c492b8", "a26e9c", "80507e", "5e3860", "3e2040"])
    for x in (3.4, 7.2, 11.0, 14.8):             # stubby legs
        c.rect("leg", x - 0.8, 13.0, x + 0.8, 16.4)
    c.ellipse("sack", 9.0, 8.4, 8.0, 6.8)
    c.ellipse("sack", 9.0, 2.2, 2.0, 1.6)        # knot on top
    # mites visible through the skin
    for x, y in ((5.4, 7.0), (11.6, 6.4), (8.6, 10.6), (13.2, 10.2), (4.8, 11.0)):
        c.dot(x, y, "5e2c50", 2); c.dot(x + 0.75, y, "ff6a8a", 1)
    c.dot(6.8, 4.6, "ffffff", 1)


def mite(c):
    c.ramp("sack", ["ffe4f0", "f0b0cc", "d080a8", "9a5480", "5e2c50"])
    c.ellipse("sack", 4.5, 4.0, 3.6, 3.0)
    c.rect("plum", 1.2, 5.6, 2.2, 7.6); c.rect("plum", 6.8, 5.6, 7.8, 7.6)
    c.dot(5.6, 3.0, "ff3a6a"); c.dot(3.6, 3.0, "ff3a6a")


def sapper(c):
    c.ramp("keg", ["ffe2b0", "d8a05a", "b8783c", "94582c", "6e4020"])
    c.rect("olive", 4.2, 12.4, 6.8, 16.4); c.rect("olive", 9.2, 12.4, 11.8, 16.4)
    c.ellipse("tan", 8.0, 9.4, 4.6, 4.2)                            # body
    c.rrect("keg", 0.6, 3.6, 8.0, 12.6, 1.6)                       # powder keg on the back
    c.ellipse("tan", 10.6, 6.4, 3.4, 3.2)                           # head
    c.ellipse("olive", 10.6, 4.4, 3.8, 2.0)                         # helmet
    c.dot(11.4, 6.8, "1c1510"); c.dot(13.0, 6.8, "1c1510")
    if c.hd():
        c.line((0.8, 5.8), (7.8, 5.8), "543a18"); c.line((0.8, 10.4), (7.8, 10.4), "543a18")
        c.line((3.8, 3.6), (2.6, 1.0), "3a3040", 1)                # fuse
        c.dot(2.2, 0.2, "fff0a0", 2); c.dot(1.6, 0.0, "ff8a3a", 1); c.dot(2.8, -0.2, "ff6a2a", 1)
        c.rect("hide", 4.2, 15.4, 6.8, 16.4); c.rect("hide", 9.2, 15.4, 11.8, 16.4)


def glimmer(c):
    c.ramp("wing", ["f4f4ff", "d8dcff", "b0b8f4", "8088d0", "50589a"])
    c.ramp("glow", ["f0ffff", "c8fff8", "8af0e8", "46c0c0", "1e7a80"])
    c.ellipse("wing", 4.6, 5.0, 4.4, 4.4); c.ellipse("wing", 13.4, 5.0, 4.4, 4.4)
    c.ellipse("wing", 5.4, 11.4, 3.0, 2.6); c.ellipse("wing", 12.6, 11.4, 3.0, 2.6)
    c.ellipse("glow", 9.0, 8.6, 2.0, 5.2)                           # glowing body
    c.line((8.2, 3.6), (6.4, 0.6), "8088d0"); c.line((9.8, 3.6), (11.6, 0.6), "8088d0")
    c.dot(8.2, 5.4, "1e3e70"); c.dot(9.6, 5.4, "1e3e70")
    if c.hd():
        for x, y in ((4.0, 4.0), (14.0, 4.0)): c.dot(x, y, "8af0e8", 2)
        c.dot(8.6, 9.6, "ffffff", 1)


def keg(c):
    c.ramp("keg", ["ffe2b0", "d8a05a", "b8783c", "94582c", "6e4020"])
    c.rrect("keg", 0.6, 2.0, 8.4, 10.4, 1.6)
    if c.hd():
        c.line((0.8, 4.0), (8.2, 4.0), "543a18"); c.line((0.8, 8.4), (8.2, 8.4), "543a18")
        c.line((4.6, 2.0), (5.8, 0.4), "3a3040")


FOES = {"broodsack": (18, 17, broodsack, "2e1028"), "mite": (9, 8, mite, "2e1028"),
        "sapper": (15, 17, sapper, "1c1510"), "glimmer": (18, 14, glimmer, "1c1c40"),
        "keg": (9, 11, keg, "1c1510")}
