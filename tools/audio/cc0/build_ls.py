"""Build the Last Stand sound bank (0.44) from CC0 recordings.

    python tools/audio/cc0/build_ls.py SRC OUT [name ...]

SRC = the unpacked source packs (piss1\\_sound_src after unzipping, see SOURCES.md): folders kenney/ and oga/.
OUT = folder for the WAVs (the game reads audio/sfx_ls/). Optional names build only those sounds.

jan's brief (2026-12-15): grounded and physical (wood, iron, stone, flesh), crunchy kills with variation,
parchment and leather UI, readable, never harsh. So: every layer is high- and low-passed, the presence
band is dipped, tails are shortened, and every sound is levelled to a loudness tier (see TIER).
A few layers are synthesised (sub thumps, electric crackle, blast noise) because no recording fits.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import dsp  # noqa: E402

SR = dsp.SR
SRC = Path(".")
_cache: dict[str, np.ndarray] = {}

# Folder aliases so recipes stay short.
ALIAS = {
    "imp": "kenney/kenney_impact-sounds/Audio/",
    "rpg": "kenney/kenney_rpg-audio/Audio/",
    "ui": "kenney/kenney_interface-sounds/Audio/",
    "cas": "kenney/kenney_casino-audio/Audio/",
    "wm": "oga/100-CC0-wood-metal-SFX/",
    "orpg": "oga/80-CC0-RPG-SFX/",
    "cre": "oga/80-CC0-creature-SFX/",
    "bfh": "oga/sfx_breaking_and_falling/",
    "pun": "oga/ind/hits/",
    "sw": "oga/swishes/swishes/",
    "mag": "oga/",
    "wm2": "oga/wood_and_metal_vol.2_0/wood_and_metal_vol.2/",
}

# Peak short-term loudness per tier (dB, 60 ms window). Frequent sounds sit low so big cues read.
TIER = {"big": -8.0, "strong": -11.0, "mid": -13.5, "small": -17.0, "tiny": -21.0, "hover": -28.0}


def S(key: str) -> np.ndarray:
    """'imp:impactPunch_heavy_000' -> trimmed mono signal (cached)."""
    if key not in _cache:
        a, n = key.split(":", 1)
        base = SRC / ALIAS[a]
        hits = sorted(p for p in base.glob(n + ".*") if p.suffix.lower() in (".ogg", ".wav", ".aif", ".flac", ".mp3"))
        if not hits:
            hits = sorted(base.glob(n + "*"))
        if not hits:
            raise FileNotFoundError(key)
        _cache[key] = dsp.trim(dsp.load(hits[0]), -48.0)
    return _cache[key]


def L(key: str, g: float = 0.0, at: float = 0.0, *, p: float = 1.0, hp: float = 40.0, lp: float = 16000.0,
      length: float | None = None, start: float = 0.0, tau: float | None = None, fo: float = 25.0) -> tuple:
    """One layer: source, gain dB, offset s, pitch ratio, filters, cut, tail decay, fade-out ms."""
    x = dsp.cut(S(key), start, length)
    x = dsp.pitch(x, p)
    if hp > 0:
        x = dsp.hp(x, hp)
    if lp < 20000:
        x = dsp.lp(x, lp)
    if tau:
        x = dsp.decay(x, tau)
    x = dsp.fade(x, 0.5, fo)
    return (x, g, at)


# ---------------------------------------------------------------- synth layers (own, no samples)
_rng = np.random.default_rng(44)


def sub(f0: float = 70.0, f1: float = 42.0, dur: float = 0.16, g: float = 0.0, at: float = 0.0) -> tuple:
    """Pitch-dropping sine thump for weight under impacts."""
    t = np.arange(int(dur * SR)) / SR
    f = f1 + (f0 - f1) * np.exp(-t / (dur * 0.25))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) * np.exp(-t / (dur * 0.35))
    return (dsp.fade(x.astype(np.float32), 1.0, 20.0), g, at)


def crackle(dur: float = 0.12, dens: float = 900.0, hp: float = 1800.0, lp: float = 7000.0, g: float = 0.0,
            at: float = 0.0, seed: int = 0) -> tuple:
    """Electric crackle: random sparse clicks + filtered noise burst."""
    r = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = np.zeros(n, np.float32)
    k = int(dens * dur)
    idx = r.integers(0, n, k)
    x[idx] = r.uniform(-1, 1, k) * np.exp(-t[idx] / (dur * 0.4))
    noise = r.normal(0, 0.25, n) * np.exp(-t / (dur * 0.3))
    x = x + noise.astype(np.float32)
    x = dsp.lp(dsp.hp(x, hp), lp)
    return (dsp.fade(x, 0.5, 15.0), g, at)


def blast(dur: float = 0.6, lp0: float = 3000.0, g: float = 0.0, at: float = 0.0, seed: int = 0) -> tuple:
    """Low rumble noise for explosions (decaying, darkening)."""
    r = np.random.default_rng(seed)
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = r.normal(0, 1, n).astype(np.float32)
    # two passes: bright start, dark tail
    a = dsp.lp(x, lp0) * np.exp(-t / 0.05)
    b = dsp.lp(x, 400.0, 2) * np.exp(-t / (dur * 0.35))
    y = (a * 0.6 + b * 1.6).astype(np.float32)
    return (dsp.fade(dsp.hp(y, 30.0), 1.0, 80.0), g, at)


def make(layers: list[tuple], tier: str, *, harsh: float = -3.0, drive: float = 0.0, tail_ms: float = 30.0,
         max_len: float | None = None) -> np.ndarray:
    x = dsp.mix(*layers)
    if max_len:
        x = x[: int(max_len * SR)]
    x = dsp.shelf_cut_harsh(x, 3500.0, harsh)
    x = dsp.hp(x, 28.0)
    if drive:
        x = dsp.soft_clip(x / (np.abs(x).max() + 1e-9), drive)
    x = dsp.fade(dsp.trim(x, -60.0), 0.5, tail_ms)
    return dsp.level(x, TIER[tier])


# ================================================================ recipes
# Each entry: name -> list of variants (each a zero-arg function returning a signal).
R: dict[str, list] = {}


def rec(name: str):
    def deco(fn):
        R.setdefault(name, []).append(fn)
        return fn
    return deco


def variants(name: str, n: int):
    def deco(fn):
        for i in range(n):
            R.setdefault(name, []).append(lambda i=i: fn(i))
        return fn
    return deco


# ---------------------------------------------------------------- foes getting hit / dying
@variants("hit", 4)
def _hit(i):   # projectile lands on a foe: short, dull, flesh-and-leather
    src = ["imp:impactPunch_medium_000", "imp:impactPunch_medium_001", "imp:impactPunch_medium_003", "imp:impactPunch_medium_004"][i]
    return make([L(src, 0, lp=5000, tau=0.05, length=0.12), L("imp:impactSoft_medium_00%d" % i, -6, lp=2000), L(KILL_CRUNCH[i], -16, hp=1200, lp=5000, length=0.05)], "small", harsh=-5)


KILL_BODY = ["pun:hit02", "pun:hit07", "pun:hit20", "pun:hit22", "pun:hit24", "pun:hit33"]
KILL_CRUNCH = ["bfh:bfh1_wood_breaking_01", "bfh:bfh1_wood_breaking_02", "wm:wood_cracking_02", "wm:wood_cracking_03",
               "bfh:bfh1_wood_breaking_04", "wm:wood_cracking_04"]


@variants("kill", 6)
def _kill(i):   # jan 4b: short meaty pop with a tiny bass hit, crunch on top, six variants
    return make([
        L(KILL_BODY[i], 0, lp=6000, tau=0.07, length=0.18, p=[1.0, 0.95, 1.05, 1.0, 0.92, 1.08][i]),
        L(KILL_CRUNCH[i], -9, hp=1500, lp=7500, length=0.09, at=0.004, tau=0.04),
        sub(85.0, 48.0, 0.11, -7),
    ], "mid", harsh=-4, tail_ms=40)


@variants("elite_kill", 3)
def _elite_kill(i):
    return make([
        L(["pun:hit34", "pun:hit20", "pun:hit02"][i], 0, lp=6000, tau=0.1, length=0.25, p=0.9),
        L(["bfh:bfh1_rock_breaking_01", "bfh:bfh1_rock_breaking_03", "bfh:bfh1_wood_breaking_03"][i], -6, hp=600, lp=8000, length=0.25, tau=0.09),
        L(["imp:impactMetal_heavy_000", "imp:impactMetal_heavy_002", "imp:impactMetal_heavy_004"][i], -12, lp=4500, tau=0.08),
        sub(80.0, 40.0, 0.2, -3),
    ], "strong", harsh=-4, tail_ms=60)


@rec("boss_kill")
def _boss_kill():
    return make([
        L("orpg:creature_die_01", 0, p=0.7, lp=5000),
        L("bfh:bfh1_rock_breaking_02", -4, lp=7000, at=0.05),
        L("imp:impactBell_heavy_000", -8, p=0.6, lp=3000, at=0.0),
        blast(1.2, 2000.0, -4, 0.0, 3),
        sub(60.0, 30.0, 0.6, 0),
    ], "big", harsh=-3, tail_ms=300)


@rec("boss_roar")
def _boss_roar():
    return make([L("orpg:creature_roar_02", 0, p=0.72, lp=6000), L("cre:monster_04", -5, p=0.85, lp=3000),
                 sub(55.0, 35.0, 0.5, -6)], "big", harsh=-3, tail_ms=200)


@rec("boss_intro")
def _boss_intro():
    return make([L("orpg:creature_roar_03", 0, p=0.65, lp=5000), L("imp:impactBell_heavy_001", -6, p=0.5, lp=2500),
                 blast(1.0, 1200.0, -8, 0.0, 5)], "big", harsh=-3, tail_ms=300)


# ---------------------------------------------------------------- the keep and towers taking hits
@variants("core_hit", 3)
def _core_hit(i):   # the keep is hit: stone + iron, low and heavy, clearly "bad"
    return make([
        L(["imp:impactMining_000", "imp:impactMining_002", "imp:impactMining_004"][i], 0, lp=5000, p=0.85, tau=0.15),
        L(["imp:impactSoft_heavy_000", "imp:impactSoft_heavy_002", "imp:impactSoft_heavy_004"][i], -2),
        L(["imp:impactPlate_heavy_001", "imp:impactPlate_heavy_003", "imp:impactPlate_heavy_001"][i], -12, lp=3000, p=0.8, tau=0.08),
    ], "strong", harsh=-5, tail_ms=80)


@variants("tower_hit", 4)
def _tower_hit(i):   # a foe whacks a tower: wood knock + small splinter
    return make([
        L(["wm:wood_hit_05", "wm:wood_hit_07", "wm:wood_hit_09", "bfh:bfh1_wood_hit_02"][i], 0, lp=4500, tau=0.06),
        L(["imp:impactWood_medium_000", "imp:impactWood_medium_002", "imp:impactWood_medium_003", "imp:impactWood_medium_004"][i], -4),
    ], "small", harsh=-5)


@variants("tower_wreck", 2)
def _tower_wreck(i):
    return make([
        L(["wm:wood_breaking_01", "wm:wood_breaking_02"][i], 0, lp=7000, p=0.85),
        L(["bfh:bfh1_falling_03", "bfh:bfh1_falling_06"][i], -5, lp=6000, at=0.08, tau=0.25),
        L("bfh:bfh1_rock_falling_02", -8, lp=5000, at=0.12),
        sub(70.0, 38.0, 0.35, -2),
    ], "big", harsh=-4, tail_ms=150)


@variants("bash", 3)
def _bash(i):   # foe melee swing on walls / towers / keep (ember foes)
    return make([L(["wm:wood_slam_01", "wm:wood_slam_04", "wm:metal_slam_01"][i], 0, lp=5000, p=0.85, tau=0.08),
                 L(["sw:swish-8", "sw:swish-3", "sw:swish-9"][i], -8, lp=3000, p=0.8), sub(75.0, 45.0, 0.12, -6)], "mid", harsh=-5)


# ---------------------------------------------------------------- tower basic attacks (one voice per tower)
@variants("shot_ballista", 3)
def _shot_ballista(i):   # crossbow: latch click, string thunk, bolt whoosh
    return make([L(["rpg:metalLatch", "orpg:lock_02", "rpg:metalLatch"][i], -4, hp=800, lp=7000, length=0.05),
                 L(["imp:impactPlank_medium_000", "imp:impactPlank_medium_003", "imp:impactPlank_medium_004"][i], 0, lp=5000, tau=0.05),
                 L(["sw:swish-1", "sw:swish-5", "sw:swish-13"][i], -3, at=0.01, lp=6000, p=1.15)], "small", harsh=-5)


@variants("shot_bell", 3)
def _shot_bell(i):   # the bell's pulse: a real struck bell, tail cut short
    return make([L(["imp:impactBell_heavy_002", "imp:impactBell_heavy_003", "imp:impactBell_heavy_002"][i], 0,
                   p=[0.8, 0.75, 0.85][i], lp=4000, tau=0.25), sub(90.0, 60.0, 0.12, -10)], "small", harsh=-6, tail_ms=120)


@variants("shot_mortar", 3)
def _shot_mortar(i):   # launch: deep thump + short tube whoosh
    return make([L(["imp:impactSoft_heavy_001", "imp:impactSoft_heavy_003", "imp:impactSoft_heavy_004"][i], 0),
                 L(["imp:impactWood_heavy_000", "imp:impactWood_heavy_002", "imp:impactWood_heavy_004"][i], -5, lp=3000),
                 L(["imp:impactPlank_medium_001", "imp:impactPlank_medium_002", "imp:impactPlank_medium_001"][i], -6, lp=2500, p=0.7),
                 L(["sw:swish-7", "sw:swish-8", "sw:swish-3"][i], -6, p=0.7, lp=2500, at=0.02)], "small", harsh=-6)


@variants("shot_coil", 3)
def _shot_coil(i):   # tesla snap: crackle + iron ping, dull top so it never hisses
    return make([crackle(0.09, 1400, 1500, 6000, 0, 0, i), L(["imp:impactMetal_light_001", "imp:impactMetal_light_004",
                 "imp:impactMetal_light_002"][i], -9, lp=5000, tau=0.04), sub(140.0, 90.0, 0.06, -8)], "small", harsh=-6)


@variants("shot_prism", 3)
def _shot_prism(i):   # glassy tick: small gem ping
    return make([L(["orpg:item_gem_02", "orpg:item_gem_03", "imp:impactGlass_light_002"][i], 0, lp=6500, tau=0.06, p=0.9)],
                "tiny", harsh=-6)


@variants("shot_spore", 3)
def _shot_spore(i):   # wet puff
    return make([L(["cre:spit_03", "orpg:creature_slime_03", "cre:spit_01"][i], 0, lp=3500, tau=0.08, length=0.18, p=0.9),
                 L("imp:impactSoft_medium_00%d" % (i + 1), -6)], "small", harsh=-6)


@variants("shot_winch", 3)
def _shot_winch(i):   # chain rattle + reel click
    return make([L(["orpg:chain_01", "orpg:chain_02", "orpg:chain_01"][i], 0, lp=3200, length=0.2, tau=0.08, p=[0.75, 0.7, 0.65][i]),
                 L("imp:impactMetal_medium_00%d" % i, -3, lp=3500),
                 L("rpg:metalClick", -8, lp=5000, length=0.06)], "small", harsh=-6)


@variants("shot_cds", 3)
def _shot_cds(i):   # cage toss: iron clank + spring
    return make([L(["wm:metal_spring_01", "wm:metal_spring_02", "wm:metal_hit_01"][i], -2, lp=4000, tau=0.08, p=0.85),
                 L(["imp:impactMetal_medium_001", "imp:impactMetal_medium_002", "imp:impactMetal_medium_004"][i], -5, lp=4000)], "small", harsh=-6)


# ---------------------------------------------------------------- the lens (heard the most: soft, round, never tiring)
@variants("lens_tick", 4)
def _lens_tick(i):
    return make([L("imp:impactSoft_medium_00%d" % i, 0), L(["rpg:handleSmallLeather", "rpg:handleSmallLeather2",
                 "rpg:dropLeather", "rpg:handleSmallLeather"][i], -2, hp=300, lp=3500, length=0.05, p=0.8),
                 L("imp:impactWood_light_00%d" % i, -6, lp=2500, p=0.8), sub(110.0, 70.0, 0.07, -9)], "small", harsh=-8)


@variants("slam", 2)
def _slam(i):   # lens slam / ground pound
    return make([L(["imp:impactSoft_heavy_000", "imp:impactSoft_heavy_002"][i], 0),
                 L(["bfh:bfh1_rock_falling_01", "bfh:bfh1_rock_falling_03"][i], -5, lp=5000, length=0.4, tau=0.12),
                 sub(65.0, 35.0, 0.3, -1)], "strong", harsh=-5, tail_ms=80)


@variants("zap", 3)
def _zap(i):   # lens arc
    return make([crackle(0.07, 1600, 1800, 6500, 0, 0, 10 + i), sub(160.0, 110.0, 0.05, -10)], "tiny", harsh=-6)


# ---------------------------------------------------------------- specials (big, must cut through)
@rec("special_ballista")
def _sp_ballista():
    return make([L("wm:metal_slam_01", -2, lp=6000, tau=0.15), L("imp:impactPlank_medium_001", 0, p=0.8),
                 L("sw:swish-9", -2, p=0.8, at=0.02, lp=4000), L("sw:swish-2", -4, p=0.7, at=0.06, lp=4000),
                 sub(70.0, 40.0, 0.25, -2)], "big", harsh=-4, tail_ms=120)


@rec("special_bell")
def _sp_bell():
    return make([L("imp:impactBell_heavy_000", 0, p=0.7, lp=3500, tau=0.6), L("imp:impactBell_heavy_001", -6, p=0.525, lp=2500, tau=0.6),
                 sub(60.0, 45.0, 0.4, -4)], "big", harsh=-5, tail_ms=400)


@rec("special_mortar")
def _sp_mortar():
    return make([blast(0.9, 3000.0, 0, 0.0, 7), L("bfh:bfh1_rock_breaking_01", -6, lp=6000, at=0.01),
                 L("imp:impactSoft_heavy_001", -2), sub(55.0, 28.0, 0.5, 0)], "big", harsh=-4, tail_ms=250)


@rec("special_coil")
def _sp_coil():
    return make([crackle(0.35, 2500, 1200, 7000, 0, 0, 21), crackle(0.2, 1500, 800, 4000, -3, 0.08, 22),
                 L("wm:metal_hit_03", -8, lp=5000), sub(90.0, 50.0, 0.3, -3)], "big", harsh=-5, tail_ms=150)


# ---------------------------------------------------------------- misc combat
@variants("boom", 3)
def _boom(i):
    return make([blast(0.7, 2500.0, 0, 0.0, 30 + i), L(["bfh:bfh1_rock_falling_01", "bfh:bfh1_rock_falling_03", "bfh:bfh1_falling_03"][i], -7, lp=5000, at=0.03),
                 sub(60.0, 30.0, 0.35, -1)], "strong", harsh=-4, tail_ms=200)


@variants("thump", 3)
def _thump(i):
    return make([L("imp:impactWood_heavy_00%d" % i, 0, lp=3000), L("imp:impactWood_medium_00%d" % i, -4, lp=3000), sub(80.0, 50.0, 0.1, -8)], "small", harsh=-6)


@variants("lob", 2)
def _lob(i):
    return make([L(["sw:swish-8", "sw:swish-7"][i], 0, p=0.75, lp=3000), L("imp:impactSoft_medium_001", -6)], "tiny", harsh=-6)


@variants("swoop", 3)
def _swoop(i):
    return make([L(["sw:swish-3", "sw:swish-4", "sw:swish-6"][i], 0, p=0.8, lp=3500)], "small", harsh=-6)


@rec("heal")
def _heal():
    return make([L("mag:magical_3", 0, length=0.5, lp=5000, tau=0.2, fo=150)], "small", harsh=-6, tail_ms=150)


@rec("hop")
def _hop():
    return make([L("rpg:cloth2", 0, lp=5000, length=0.15), L("imp:footstep_grass_001", -4)], "small", harsh=-6)


@rec("lantern_plant")
def _lantern_plant():
    return make([L("orpg:item_wood_02", 0, lp=5000), L("imp:impactWood_medium_001", -4)], "small", harsh=-6)


@rec("lantern_fire")
def _lantern_fire():
    return make([L("orpg:spell_fire_07", 0, lp=5000, length=0.4, tau=0.15, fo=100)], "small", harsh=-6)


@rec("glimmer")
def _glimmer():
    return make([L("mag:magical_6", 0, length=0.6, lp=6000, tau=0.25, fo=200)], "tiny", harsh=-6, tail_ms=200)


@rec("pulse")
def _pulse():
    return make([L("imp:impactBell_heavy_004", 0, p=0.7, lp=3000, tau=0.15), sub(80.0, 55.0, 0.15, -6)], "small", harsh=-6)


@rec("ready")
def _ready():   # a tower's special is ready: small clear ping, distinct from everything else
    return make([L("orpg:item_gem_01", 0, lp=7000, tau=0.15), L("imp:impactBell_heavy_004", -10, p=1.4, lp=5000, tau=0.1)], "small", harsh=-5, tail_ms=100)


@rec("mark_pop")
def _mark_pop():
    return make([L("orpg:item_gem_02", 0, lp=6000, p=0.85)], "tiny", harsh=-6)


@variants("coin", 3)
def _coin(i):   # gold nugget: a dull clink, not a bright arcade ding
    return make([L(["cas:chips-collide-1", "cas:chips-collide-2", "cas:chips-stack-1"][i], 0, lp=4500, p=0.8, tau=0.06),
                 L("rpg:handleCoins2", -10, lp=5000, length=0.08)], "small", harsh=-6)


@rec("sting_elite")
def _sting_elite():
    return make([L("cre:roar_01", 0, p=0.8, lp=4000), L("imp:impactMetal_heavy_003", -6, p=0.8, lp=3500), sub(70.0, 40.0, 0.25, -4)], "strong", harsh=-4, tail_ms=150)


@rec("sting_final")
def _sting_final():
    return make([L("imp:impactBell_heavy_000", 0, p=0.5, lp=2500, tau=0.8), L("cre:monster_04", -4, p=0.8, lp=2500), sub(50.0, 30.0, 0.6, -2)], "big", harsh=-4, tail_ms=400)


@rec("heartbeat")
def _heartbeat():
    return make([L("imp:impactSoft_medium_001", 0, lp=1200), sub(60.0, 40.0, 0.12, -3), L("imp:impactSoft_medium_003", -4, at=0.22, lp=1200), sub(55.0, 38.0, 0.12, -4, 0.22)], "mid", harsh=-6)


# ---------------------------------------------------------------- UI: parchment and leather (jan 5c), dry and short
@variants("ui_click", 3)
def _ui_click(i):
    return make([L(["rpg:handleSmallLeather", "rpg:handleSmallLeather2", "rpg:bookPlace1"][i], 0, lp=4500, length=0.07, tau=0.03)], "small", harsh=-6)


@variants("ui_hover", 2)
def _ui_hover(i):
    return make([L(["cas:card-slide-1", "cas:card-place-2"][i], 0, hp=600, lp=5000, length=0.05, tau=0.02)], "hover", harsh=-8)


@variants("pick", 2)
def _pick(i):   # pick a card / freeze toggle
    return make([L(["cas:card-place-1", "cas:card-place-3"][i], 0, lp=4500, length=0.15, tau=0.05), L("rpg:handleSmallLeather", -8, lp=5000, length=0.05)], "small", harsh=-6)


@rec("card_deal")
def _card_deal():   # three cards dealt
    return make([L("cas:card-slide-2", 0, lp=6000, length=0.15, tau=0.05), L("cas:card-slide-3", -1, lp=6000, length=0.15, at=0.09, tau=0.05),
                 L("cas:card-slide-5", -2, lp=6000, length=0.15, at=0.18, tau=0.05)], "small", harsh=-6)


@rec("reroll")
def _reroll():
    return make([L("cas:card-shove-2", 0, lp=6000, length=0.3, tau=0.12), L("cas:card-place-2", -3, lp=6000, at=0.2, length=0.12)], "small", harsh=-6)


@variants("place", 2)
def _place(i):   # tower set down: wood on earth + leather
    return make([L(["imp:impactPlank_medium_001", "imp:impactPlank_medium_002"][i], 0, lp=4000), L("imp:impactSoft_medium_002", -3),
                 L("rpg:dropLeather", -10, lp=5000, length=0.1)], "mid", harsh=-6)


@rec("remove")
def _remove():
    return make([L("rpg:cloth3", 0, lp=5000, length=0.2, tau=0.08), L("imp:impactWood_light_002", -4, lp=4000)], "small", harsh=-6)


@rec("sell")
def _sell():
    return make([L("rpg:handleCoins", 0, lp=6000, length=0.35, tau=0.12, p=0.9), L("rpg:dropLeather", -6, lp=5000)], "small", harsh=-6)


@rec("upgrade")
def _upgrade():   # buy / merge step: leather strap pulled tight + buckle
    return make([L("rpg:clothBelt", 0, lp=4500, length=0.18, tau=0.06), L("rpg:metalLatch", -4, lp=4500, at=0.06, p=0.85),
                 L("imp:impactPlank_medium_003", -6, lp=3000, at=0.06)], "small", harsh=-6)


@rec("set_bonus")
def _set_bonus():   # a merge to L3 / a set completes: buckle + soft bell
    return make([L("rpg:metalLatch", -2, lp=6000), L("imp:impactBell_heavy_003", 0, p=1.0, lp=4000, at=0.04, tau=0.35),
                 L("rpg:bookClose", -6, lp=5000)], "strong", harsh=-6, tail_ms=200)


@rec("denied")
def _denied():   # muffled double knock, clearly "no", never shrill
    return make([L("imp:impactWood_light_001", 0, p=0.7, lp=1800), L("imp:impactWood_light_003", -1, p=0.65, lp=1800, at=0.09)], "small", harsh=-8)


@rec("reveal_rare")
def _reveal_rare():
    return make([L("cas:card-place-4", 0, lp=4500, length=0.2), L("orpg:item_gem_04", -6, lp=5000, at=0.05, tau=0.2)], "mid", harsh=-6, tail_ms=150)


@rec("reveal_mythic")
def _reveal_mythic():
    return make([L("cas:card-place-4", 0, lp=6000, length=0.2), L("imp:impactBell_heavy_003", -4, lp=4000, at=0.05, tau=0.4)], "mid", harsh=-6, tail_ms=200)


@rec("wave_start")
def _wave_start():   # war drum + low bell: the wave is coming
    return make([L("imp:impactSoft_heavy_000", 0), sub(55.0, 35.0, 0.4, -1), L("imp:impactSoft_heavy_002", -3, at=0.28),
                 sub(55.0, 35.0, 0.4, -4, 0.28), L("imp:impactBell_heavy_001", -8, p=0.5, lp=2000, at=0.28, tau=0.6)], "big", harsh=-6, tail_ms=400)


@rec("wave_clear")
def _wave_clear():   # bell rings out, relief
    return make([L("imp:impactBell_heavy_000", 0, p=0.9, lp=4000, tau=0.7), L("imp:impactBell_heavy_003", -6, p=1.2, lp=4000, at=0.18, tau=0.5)],
                "strong", harsh=-6, tail_ms=500)


@rec("victory")
def _victory():
    return make([L("imp:impactBell_heavy_000", 0, p=0.9, lp=4000, tau=1.0), L("imp:impactBell_heavy_001", -3, p=1.2, lp=4000, at=0.25, tau=0.9),
                 L("imp:impactBell_heavy_000", -3, p=1.35, lp=4000, at=0.5, tau=1.0), sub(55.0, 40.0, 0.5, -6)], "big", harsh=-6, tail_ms=700)


@rec("defeat")
def _defeat():
    return make([L("imp:impactBell_heavy_001", 0, p=0.5, lp=2000, tau=1.2), L("bfh:bfh1_rock_falling_01", -6, lp=4000, at=0.1),
                 blast(1.2, 800.0, -6, 0.0, 50), sub(45.0, 28.0, 0.8, -2)], "big", harsh=-6, tail_ms=800)


def build(src: Path, out: Path, only: list[str]) -> None:
    global SRC
    SRC = src
    out.mkdir(parents=True, exist_ok=True)
    for name, fns in R.items():
        if only and name not in only:
            continue
        for k, fn in enumerate(fns):
            x = fn()
            fname = name + ("" if k == 0 else "_%d" % (k + 1)) + ".wav"
            dsp.save(out / fname, x)
        print("%-16s %d variant(s)" % (name, len(fns)))


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(1)
    build(Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3:])
