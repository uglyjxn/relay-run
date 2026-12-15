"""Puts a checked UI pack (piss1\\Claude-Handoff\\UI-Kit\\packs\\<name>, made with tools/ui_handoff) into the game.

jan 2026-12-15: packs go live only after jan OKs them on a pick page. So the default is a dry run that lists what would
change; --install writes the files.

  python3 tools/ui_art/import_ui_pack.py PACK_DIR                       dry run: check + list changes
  python3 tools/ui_art/import_ui_pack.py PACK_DIR --variant bone        prefer the "bone" variant of each slot
  python3 tools/ui_art/import_ui_pack.py PACK_DIR --install --backup DIR
        writes the LIVE slots (the shop pieces the game draws from art/ui/vault/) into art/ui/vault/, strips split into
        brazier_0..3 / rune_0..5; every replaced file is first copied to DIR (never delete: use
        Desktop\\piss1-removed\\<date>_pre-ui-<pack>\\). Run  godot --headless --import  afterwards.

Live slots whose margins / cap differ from the game's, and every NEW slot (HUD, panels, transitions), need code:
they are listed, not installed.
"""
import os
import shutil
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.insert(0, os.path.join(ROOT, "tools", "ui_handoff"))
import check_pack  # noqa: E402

VAULT = os.path.join(ROOT, "art", "ui", "vault")


def main():
    args = sys.argv[1:]
    if not args or args[0].startswith("-"):
        print(__doc__)
        sys.exit(2)
    pack_dir = args[0]
    prefer = args[args.index("--variant") + 1] if "--variant" in args else ""
    install = "--install" in args
    backup = args[args.index("--backup") + 1] if "--backup" in args else ""
    if install and not backup:
        print("--install needs --backup DIR (replaced files are moved there, never deleted)")
        sys.exit(2)
    # the checker reads slots.json / palette next to itself: use the copy in the pack's UI-Kit if there is one
    kit = os.path.normpath(os.path.join(pack_dir, "..", ".."))
    if os.path.isfile(os.path.join(kit, "slots.json")):
        check_pack.HERE = kit
    else:
        print("note: no slots.json next to the pack; building one is done by tools/ui_handoff/build_handoff.py")
    ok = check_pack.check(pack_dir, prefer)
    if not ok:
        print("The pack has errors: nothing imported.")
        sys.exit(1)
    slots = {s["slot"]: s for s in check_pack.load_json(os.path.join(check_pack.HERE, "slots.json"))["slots"]}
    pk = check_pack.Pack(pack_dir, list(slots.values()), [], prefer)
    pk.run()
    writes = []          # (dest file name, PIL image)
    needs_code = []
    for slot in sorted(pk.by_slot):
        a, im, spec = pk.get(slot)
        tag = slot + ("~" + a["variant"] if a.get("variant") else "")
        if spec.get("status") != "live":
            needs_code.append("%s (new %s: %s)" % (tag, spec.get("kind"), spec.get("use", "")[:60]))
            continue
        if spec["kind"] == "nine" and a.get("margins", spec.get("margins")) != spec.get("margins"):
            needs_code.append("%s (margins %s, game uses %s)" % (tag, a.get("margins"), spec.get("margins")))
            continue
        if spec["kind"] == "three_h" and a.get("cap", spec.get("cap")) != spec.get("cap"):
            needs_code.append("%s (cap %s, game uses %s)" % (tag, a.get("cap"), spec.get("cap")))
            continue
        if spec["kind"] == "strip":
            n = int(a.get("frames", spec["frames"]))
            fw = im.size[0] // n
            for i in range(n):
                writes.append(((spec["files"] % i) + ".png", im.crop((i * fw, 0, i * fw + fw, im.size[1])), tag))
        else:
            writes.append((slot + ".png", im, tag))
    print("\n%s: %d files to write into art/ui/vault/" % ("INSTALL" if install else "DRY RUN", len(writes)))
    for name, im, tag in writes:
        print("  %-20s <- %s %dx%d" % (name, tag, im.size[0], im.size[1]))
    if needs_code:
        print("\nNeed a code change first (not installed):")
        for s in needs_code:
            print("  " + s)
    if not install:
        print("\nNothing written. Add --install --backup DIR after jan's OK.")
        return
    os.makedirs(os.path.join(backup, "art", "ui", "vault"), exist_ok=True)
    for name, im, tag in writes:
        dst = os.path.join(VAULT, name)
        if os.path.isfile(dst):
            shutil.copy2(dst, os.path.join(backup, "art", "ui", "vault", name))
        im.convert("RGBA").save(dst)
    with open(os.path.join(backup, "README.txt"), "a", encoding="utf-8") as f:
        f.write("art/ui/vault pieces replaced by UI pack %s%s\n" % (os.path.basename(os.path.normpath(pack_dir)), (" variant " + prefer) if prefer else ""))
    print("\nInstalled. Old files in %s. Now run: godot --headless --import" % backup)


if __name__ == "__main__":
    main()
