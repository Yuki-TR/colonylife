"""
Process AI-generated colonist character:
- remove flat gray background via edge flood-fill
- crop to content, pad square, downscale to 32x32 RGBA
"""
import sys
from collections import deque
from pathlib import Path

from PIL import Image

SRC = Path(r"C:\Users\tr\AppData\Local\Temp\opencode\asset_test\colonist_v1.png")
OUT_DIR = Path(__file__).parent / "assets" / "tiles"
SIZE = 32


def remove_bg(img: Image.Image) -> Image.Image:
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()
    bg = px[0, 0][:3]

    def is_bg(x, y):
        r, g, b, a = px[x, y]
        return abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2]) < 60

    visited = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(x, y) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg(x, y) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx] and is_bg(nx, ny):
                visited[ny][nx] = True
                q.append((nx, ny))
    return img


def main():
    img = Image.open(SRC)
    print(f"source: {img.size}")
    cut = remove_bg(img)

    bbox = cut.getbbox()
    print(f"content bbox: {bbox}")
    if bbox is None:
        print("ERROR: nothing left after bg removal")
        sys.exit(1)
    cut = cut.crop(bbox)

    # pad to square (character centered)
    cw, ch = cut.size
    side = max(cw, ch)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(cut, ((side - cw) // 2, (side - ch) // 2))

    small = canvas.resize((SIZE, SIZE), Image.LANCZOS)
    small.save(OUT_DIR / "colonist_idle.png", optimize=True)
    small.save(OUT_DIR / "colonist_walk_0.png", optimize=True)
    # walk frame 2: same sprite (bob applied in engine)
    small.save(OUT_DIR / "colonist_walk_1.png", optimize=True)

    opaque_ratio = sum(1 for p in small.getdata() if p[3] > 0) / (SIZE * SIZE)
    print(f"saved 32x32 sprites, opaque coverage: {opaque_ratio:.0%}")


if __name__ == "__main__":
    main()
