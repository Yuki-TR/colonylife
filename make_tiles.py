"""
Procedural pixel-art tile generator for ColonyLife.
Creates clean 32x32 game tiles that AI generation could not produce reliably.
Style: Rimworld-like muted palette, subtle noise, seamless edges.
"""
import random
from pathlib import Path

from PIL import Image, ImageDraw

TILES_DIR = Path(__file__).parent / "assets" / "tiles"
SIZE = 32

random.seed(42)  # reproducible


def clamp(v, lo=0, hi=255):
    return max(lo, min(hi, int(v)))


def vary(color, amount):
    """Slightly darken/lighten an RGB color."""
    r, g, b = color
    d = random.randint(-amount, amount)
    return (clamp(r + d), clamp(g + d), clamp(b + d))


def noise_fill(px, base_color, amount=10):
    """Fill entire tile with noisy base color."""
    for y in range(SIZE):
        for x in range(SIZE):
            px[x, y] = vary(base_color, amount) + (255,)


def add_speckles(px, color, count, size_max=1):
    """Random small speckles (pebbles, blades, grain)."""
    for _ in range(count):
        x = random.randint(0, SIZE - 1)
        y = random.randint(0, SIZE - 1)
        s = random.choice([1, 1, 1, size_max]) if size_max > 1 else 1
        for dx in range(s):
            for dy in range(s):
                if x + dx < SIZE and y + dy < SIZE:
                    px[x + dx, y + dy] = color


def make_grass():
    img = Image.new("RGBA", (SIZE, SIZE))
    px = img.load()
    base = (74, 118, 54)  # muted green
    noise_fill(px, base, 12)
    # light grass blades
    add_speckles(px, (96, 146, 66, 255), 60)
    add_speckles(px, (110, 160, 76, 255), 30)
    add_speckles(px, (58, 96, 44, 255), 40)
    return img


def make_dirt():
    img = Image.new("RGBA", (SIZE, SIZE))
    px = img.load()
    base = (112, 84, 56)
    noise_fill(px, base, 14)
    # pebbles
    for _ in range(8):
        x = random.randint(1, SIZE - 3)
        y = random.randint(1, SIZE - 3)
        c = vary((140, 116, 88), 8)
        px[x, y] = c + (255,)
        px[x + 1, y] = c + (255,)
        px[x, y + 1] = vary((90, 66, 44), 6) + (255,)
    # dark cracks
    add_speckles(px, (86, 62, 40, 255), 35)
    return img


def make_stone_wall():
    img = Image.new("RGBA", (SIZE, SIZE))
    px = img.load()
    mortar = (72, 70, 74)
    stone_base = (128, 126, 132)

    # fill with mortar
    for y in range(SIZE):
        for x in range(SIZE):
            px[x, y] = vary(mortar, 4) + (255,)

    # brick rows: rows of height 8, offset every other row, brick width 16
    row_h = 8
    brick_w = 16
    for row in range(SIZE // row_h):
        offset = 0 if row % 2 == 0 else brick_w // 2
        y0 = row * row_h
        bx = -offset
        while bx < SIZE:
            # draw one brick (leaving 1px mortar gap right/bottom)
            tone = random.randint(-10, 10)
            bw = min(brick_w - 1, SIZE - 1 - bx) if bx >= 0 else brick_w - 1
            bh = row_h - 1
            x_start = max(bx, 0)
            x_end = min(bx + bw, SIZE)
            for yy in range(y0, min(y0 + bh, SIZE)):
                for xx in range(x_start, x_end):
                    c = vary(stone_base, 8)
                    # top-left highlight / bottom-right shade per brick
                    if xx == bx or yy == y0:
                        c = (clamp(c[0] + 12 + tone // 2),) * 3
                        c = (clamp(stone_base[0] + tone + 12), clamp(stone_base[1] + tone + 12),
                             clamp(stone_base[2] + tone + 12))
                    elif xx == x_end - 1 or yy == y0 + bh - 1:
                        c = (clamp(stone_base[0] + tone - 14), clamp(stone_base[1] + tone - 14),
                             clamp(stone_base[2] + tone - 14))
                    else:
                        c = (clamp(stone_base[0] + tone), clamp(stone_base[1] + tone),
                             clamp(stone_base[2] + tone))
                    px[xx, yy] = c + (255,)
            bx += brick_w
    return img


def make_wood_floor():
    img = Image.new("RGBA", (SIZE, SIZE))
    px = img.load()
    planks = [(150, 108, 64), (140, 100, 58), (158, 114, 68), (134, 96, 56)]
    plank_h = 8
    for y in range(SIZE):
        plank_idx = y // plank_h
        base = planks[plank_idx % len(planks)]
        is_gap = (y % plank_h == plank_h - 1)
        for x in range(SIZE):
            if is_gap:
                c = vary((92, 62, 34), 5)
            else:
                # horizontal grain streaks
                grain = random.random()
                if grain < 0.08:
                    c = vary((120, 82, 46), 6)
                elif grain < 0.16:
                    c = vary((168, 124, 74), 6)
                else:
                    c = vary(base, 7)
                # vertical seam between boards every 16px, staggered
                seam_x = 16 if (plank_idx % 2 == 0) else 8
                if x == seam_x:
                    c = vary((92, 62, 34), 5)
            px[x, y] = c + (255,)
    return img


def make_water():
    img = Image.new("RGBA", (SIZE, SIZE))
    px = img.load()
    base = (48, 92, 138)
    noise_fill(px, base, 6)
    # horizontal ripple highlights
    for _ in range(7):
        y = random.randint(1, SIZE - 2)
        x = random.randint(0, SIZE - 8)
        length = random.randint(4, 9)
        for i in range(length):
            if x + i < SIZE:
                px[x + i, y] = vary((78, 130, 178), 8) + (255,)
    add_speckles(px, (36, 74, 116, 255), 25)
    return img


def make_sand():
    img = Image.new("RGBA", (SIZE, SIZE))
    px = img.load()
    base = (194, 172, 122)
    noise_fill(px, base, 9)
    add_speckles(px, (210, 190, 142, 255), 45)
    add_speckles(px, (172, 150, 102, 255), 35)
    return img


def main():
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    makers = {
        "grass.png": make_grass,
        "dirt.png": make_dirt,
        "stone_wall.png": make_stone_wall,
        "wood_floor.png": make_wood_floor,
        "water.png": make_water,
        "sand.png": make_sand,
    }
    for name, maker in makers.items():
        img = maker()
        img.save(TILES_DIR / name, optimize=True)
        print(f"{name}: {img.size}")
    print("Done.")


if __name__ == "__main__":
    main()
