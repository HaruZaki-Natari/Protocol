"""Draws the on-screen touch control icons as transparent pixel-art PNGs.

Each icon is drawn on a 16x16 grid in white, then scaled 4x with nearest-neighbour so the
edges stay crisp. The game tints them with the chosen touch theme colour.
Run: python3 tools/gen_icons.py   (needs Pillow)
"""
import os
from PIL import Image, ImageDraw

W = (255, 255, 255, 255)
OUT = os.path.join(os.path.dirname(__file__), "..", "art", "ui", "icons")


def canvas():
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(cat, name, im):
    d = os.path.join(OUT, cat)
    os.makedirs(d, exist_ok=True)
    im.resize((64, 64), Image.NEAREST).save(os.path.join(d, name + ".png"))


def ring(d, cx, cy, r, w=1):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=W, width=w)


def icons():
    # Joysticks
    im, d = canvas(); ring(d, 8, 8, 7); d.ellipse([5, 5, 10, 10], fill=W); save("joysticks", "stick", im)
    im, d = canvas(); ring(d, 8, 8, 7); d.line([8, 2, 8, 14], fill=W); d.line([2, 8, 14, 8], fill=W); save("joysticks", "aim", im)

    # Combat: A fire (bolt), X dash (double chevron), RB slash (arc), reload, weapon switch, ram
    im, d = canvas(); d.polygon([(9, 1), (3, 9), (7, 9), (6, 15), (13, 6), (9, 6)], fill=W); save("combat", "fire", im)
    im, d = canvas(); d.line([(3, 3), (8, 8), (3, 13)], fill=W, width=2); d.line([(8, 3), (13, 8), (8, 13)], fill=W, width=2); save("combat", "dash", im)
    im, d = canvas(); d.arc([1, 1, 15, 15], 200, 340, fill=W, width=3); d.line([(12, 2), (15, 6)], fill=W, width=2); save("combat", "slash", im)
    im, d = canvas(); d.arc([2, 2, 14, 14], 40, 320, fill=W, width=2); d.polygon([(12, 1), (15, 6), (9, 6)], fill=W); save("combat", "reload", im)
    im, d = canvas(); d.arc([2, 3, 14, 13], 180, 360, fill=W, width=2); d.arc([2, 3, 14, 13], 0, 180, fill=W, width=2)
    d.polygon([(0, 8), (4, 4), (4, 12)], fill=W); d.polygon([(16, 8), (12, 4), (12, 12)], fill=W); save("combat", "weapon_switch", im)
    im, d = canvas(); d.polygon([(1, 5), (10, 5), (10, 2), (15, 8), (10, 14), (10, 11), (1, 11)], fill=W); save("combat", "ram", im)

    # World interact: enter car, talk, loot bag, vault, shop, clinic, interact
    im, d = canvas(); d.rectangle([1, 5, 13, 11], fill=W); d.ellipse([3, 9, 6, 13], fill=W); d.ellipse([9, 9, 12, 13], fill=W); d.polygon([(10, 2), (15, 8), (10, 8)], fill=W); save("world_interact", "enter_car", im)
    im, d = canvas(); d.rounded_rectangle([1, 2, 15, 11], radius=3, fill=W); d.polygon([(4, 10), (4, 15), (8, 10)], fill=W); d.rectangle([4, 5, 5, 6], fill=(0, 0, 0, 0)); d.rectangle([8, 5, 9, 6], fill=(0, 0, 0, 0)); d.rectangle([12, 5, 12, 6], fill=(0, 0, 0, 0)); save("world_interact", "talk", im)
    im, d = canvas(); d.polygon([(4, 5), (12, 5), (14, 15), (2, 15)], fill=W); d.arc([5, 1, 11, 7], 180, 360, fill=W, width=2); save("world_interact", "loot", im)
    im, d = canvas(); d.rectangle([1, 2, 15, 14], outline=W, width=1); ring(d, 8, 8, 3); d.line([8, 8, 13, 5], fill=W); save("world_interact", "vault", im)
    im, d = canvas(); d.rectangle([2, 5, 14, 14], fill=W); d.polygon([(1, 5), (3, 1), (13, 1), (15, 5)], fill=W); d.rectangle([6, 9, 10, 14], fill=(0, 0, 0, 0)); save("world_interact", "shop", im)
    im, d = canvas(); d.rectangle([6, 2, 10, 14], fill=W); d.rectangle([2, 6, 14, 10], fill=W); save("world_interact", "clinic", im)
    im, d = canvas(); d.ellipse([1, 1, 15, 15], outline=W, width=2); d.rectangle([7, 4, 9, 5], fill=W); d.rectangle([7, 7, 9, 12], fill=W); save("world_interact", "interact", im)

    # Vehicle HUD: gas, brake, drift, exit, repair
    im, d = canvas(); d.polygon([(8, 1), (14, 9), (10, 9), (10, 15), (6, 15), (6, 9), (2, 9)], fill=W); save("vehicle", "gas", im)
    im, d = canvas(); d.rectangle([1, 4, 15, 11], fill=W); d.rectangle([3, 6, 13, 9], fill=(0, 0, 0, 0)); save("vehicle", "brake", im)
    im, d = canvas(); d.arc([1, 3, 15, 17], 270, 60, fill=W, width=3); d.polygon([(10, 9), (15, 10), (13, 14)], fill=W); save("vehicle", "drift", im)
    im, d = canvas(); d.rectangle([1, 2, 9, 14], outline=W, width=2); d.polygon([(7, 8), (15, 8), (12, 5)], fill=W); d.line([(12, 11), (15, 8)], fill=W, width=2); save("vehicle", "exit", im)
    im, d = canvas(); d.line([(3, 13), (10, 6)], fill=W, width=3); d.arc([7, 1, 15, 9], 200, 20, fill=W, width=3); save("vehicle", "repair", im)

    # HUD slots: menu, map, empty slot
    im, d = canvas(); d.rectangle([2, 3, 14, 4], fill=W); d.rectangle([2, 7, 14, 8], fill=W); d.rectangle([2, 11, 14, 12], fill=W); save("hud_slots", "menu", im)
    im, d = canvas(); d.polygon([(1, 3), (6, 1), (10, 3), (15, 1), (15, 13), (10, 15), (6, 13), (1, 15)], outline=W); d.line([6, 1, 6, 13], fill=W); d.line([10, 3, 10, 15], fill=W); save("hud_slots", "map", im)
    im, d = canvas(); d.rounded_rectangle([1, 1, 15, 15], radius=3, outline=W, width=1); save("hud_slots", "slot", im)


if __name__ == "__main__":
    icons()
    count = sum(len(f) for _, _, f in os.walk(OUT))
    print("icons written:", count)
