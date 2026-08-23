"""
Downscale generated 768x768 images to game-ready tile sizes.
Tiles: 32x32 (game grid size). Keeps originals in source/.
"""

from pathlib import Path
from PIL import Image

TILES_DIR = Path(__file__).parent / "assets" / "tiles"
SOURCE_DIR = TILES_DIR / "source"
GAME_TILE = 32

# All assets become 32x32 tiles (colonists fit inside one cell)
TARGETS = {
    "grass.png": GAME_TILE,
    "dirt.png": GAME_TILE,
    "stone_wall.png": GAME_TILE,
    "wood_floor.png": GAME_TILE,
    "water.png": GAME_TILE,
    "sand.png": GAME_TILE,
    "colonist_idle.png": GAME_TILE,
    "colonist_walk_0.png": GAME_TILE,
    "colonist_walk_1.png": GAME_TILE,
}


def main():
    SOURCE_DIR.mkdir(parents=True, exist_ok=True)

    for filename, size in TARGETS.items():
        src = TILES_DIR / filename
        if not src.exists():
            print(f"SKIP (missing): {filename}")
            continue

        # Move original to source/
        original_path = SOURCE_DIR / filename
        if not original_path.exists():
            src.rename(original_path)
        img = Image.open(original_path).convert("RGBA")

        # Downscale with LANCZOS for clean color averaging
        small = img.resize((size, size), Image.LANCZOS)
        small.save(TILES_DIR / filename, optimize=True)
        print(f"{filename}: {img.size[0]}x{img.size[1]} -> {size}x{size}")

    print("Done.")


if __name__ == "__main__":
    main()
