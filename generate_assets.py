"""
ColonyLife Asset Generator
Uses local AI image generation API to create pixel art tiles for the game.
Generates: grass, dirt, stone_wall, wood_floor, colonist sprites.
"""

import os
import sys
import json
import time
import urllib.request
import urllib.error
import base64
from pathlib import Path

API_URL = "http://127.0.0.1:8000/v1/images/generations"
OUTPUT_DIR = Path(__file__).parent / "assets" / "tiles"
TILE_SIZE = 64  # Godot pixel art tile size

# Asset definitions: filename -> prompt
ASSETS = {
    "grass.png": (
        "Top-down pixel art tile of lush green grass with subtle texture variation, "
        "32-bit retro game style, seamless tileable, dark green and light green patches, "
        "no borders, clean edges, Rimworld-style colony sim aesthetic, 64x64 sprite"
    ),
    "dirt.png": (
        "Top-down pixel art tile of dry brown dirt ground with small pebbles and cracks, "
        "32-bit retro game style, seamless tileable, earthy brown tones, "
        "no borders, clean edges, Rimworld-style colony sim aesthetic, 64x64 sprite"
    ),
    "stone_wall.png": (
        "Top-down pixel art tile of grey stone wall bricks with mortar lines, "
        "32-bit retro game style, seamless tileable, medieval fortress stone texture, "
        "no borders, clean edges, Rimworld-style colony sim aesthetic, 64x64 sprite"
    ),
    "wood_floor.png": (
        "Top-down pixel art tile of wooden plank floor with visible grain and nail heads, "
        "32-bit retro game style, seamless tileable, warm brown wood tones, "
        "no borders, clean edges, Rimworld-style colony sim aesthetic, 64x64 sprite"
    ),
    "colonist_idle.png": (
        "Top-down pixel art sprite of a human colonist character standing idle, "
        "simple clothing, 32-bit retro game style, transparent background, "
        "Rimworld-style colony sim character, centered in frame, 64x64 sprite"
    ),
    "colonist_walk_0.png": (
        "Top-down pixel art sprite of a human colonist character walking frame 1, "
        "left foot forward, simple clothing, 32-bit retro game style, transparent background, "
        "Rimworld-style colony sim character, centered in frame, 64x64 sprite"
    ),
    "colonist_walk_1.png": (
        "Top-down pixel art sprite of a human colonist character walking frame 2, "
        "right foot forward, simple clothing, 32-bit retro game style, transparent background, "
        "Rimworld-style colony sim character, centered in frame, 64x64 sprite"
    ),
    "water.png": (
        "Top-down pixel art tile of shallow blue water with gentle ripple pattern, "
        "32-bit retro game style, seamless tileable, calm river/lake water texture, "
        "no borders, clean edges, Rimworld-style colony sim aesthetic, 64x64 sprite"
    ),
    "sand.png": (
        "Top-down pixel art tile of sandy beach ground with fine grain texture, "
        "32-bit retro game style, seamless tileable, warm yellow sand tones, "
        "no borders, clean edges, Rimworld-style colony sim aesthetic, 64x64 sprite"
    ),
}


def generate_image(prompt: str, filename: str) -> bool:
    """Call the local AI API to generate an image and save it."""
    payload = json.dumps({
        "model": "wan",
        "prompt": prompt,
        "n": 1,
        "size": f"{TILE_SIZE}x{TILE_SIZE}",
    }).encode("utf-8")

    req = urllib.request.Request(
        API_URL,
        data=payload,
        headers={"Content-Type": "application/json"},
        method="POST",
    )

    print(f"  Generating {filename}...")
    try:
        with urllib.request.urlopen(req, timeout=120) as resp:
            result = json.loads(resp.read().decode("utf-8"))
    except urllib.error.URLError as e:
        print(f"  ERROR generating {filename}: {e}")
        return False
    except Exception as e:
        print(f"  ERROR generating {filename}: {e}")
        return False

    if not result.get("data"):
        print(f"  ERROR: No data returned for {filename}")
        return False

    image_data = result["data"][0]
    output_path = OUTPUT_DIR / filename

    # API may return b64_json or url
    if "b64_json" in image_data:
        img_bytes = base64.b64decode(image_data["b64_json"])
        with open(output_path, "wb") as f:
            f.write(img_bytes)
        print(f"  Saved {filename} (base64, {len(img_bytes)} bytes)")
        return True
    elif "url" in image_data:
        img_url = image_data["url"]
        print(f"  Downloading from URL: {img_url[:80]}...")
        try:
            dl_req = urllib.request.Request(
                img_url,
                headers={
                    "User-Agent": (
                        "Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
                        "AppleWebKit/537.36 (KHTML, like Gecko) "
                        "Chrome/120.0.0.0 Safari/537.36"
                    ),
                    "Accept": "image/*,*/*;q=0.8",
                },
                method="GET",
            )
            with urllib.request.urlopen(dl_req, timeout=120) as img_resp:
                img_bytes = img_resp.read()
            with open(output_path, "wb") as f:
                f.write(img_bytes)
            file_size = os.path.getsize(output_path)
            print(f"  Saved {filename} ({file_size} bytes)")
            return True
        except Exception as e:
            print(f"  ERROR downloading {filename}: {e}")
            return False
    else:
        print(f"  ERROR: Unexpected response format for {filename}")
        return False


def main():
    print("=" * 60)
    print("ColonyLife Asset Generator")
    print(f"API: {API_URL}")
    print(f"Output: {OUTPUT_DIR}")
    print(f"Assets to generate: {len(ASSETS)}")
    print("=" * 60)

    # Ensure output directory exists
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    # Verify API is reachable
    print("\nChecking API connectivity...")
    try:
        check_req = urllib.request.Request(
            "http://127.0.0.1:8000/v1/models", method="GET"
        )
        with urllib.request.urlopen(check_req, timeout=5) as resp:
            models = json.loads(resp.read().decode("utf-8"))
            model_ids = [m["id"] for m in models.get("data", [])]
            print(f"  API OK. Available models: {', '.join(model_ids)}")
    except Exception as e:
        print(f"  WARNING: Could not reach API: {e}")
        print("  Continuing anyway...")

    # Generate each asset
    success_count = 0
    fail_count = 0

    for filename, prompt in ASSETS.items():
        print(f"\n[{success_count + fail_count + 1}/{len(ASSETS)}] {filename}")
        if generate_image(prompt, filename):
            success_count += 1
        else:
            fail_count += 1
        # Small delay between requests to avoid overwhelming the API
        time.sleep(1)

    print("\n" + "=" * 60)
    print(f"DONE: {success_count} succeeded, {fail_count} failed")
    print(f"Output directory: {OUTPUT_DIR}")
    if fail_count > 0:
        print("Some assets failed. Re-run the script to retry.")
        sys.exit(1)
    print("=" * 60)


if __name__ == "__main__":
    main()
