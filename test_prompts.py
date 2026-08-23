"""
Test improved prompts - generate variants to compare quality.
"""
import json
import time
import urllib.request
from pathlib import Path

OUT = Path(r"C:\Users\tr\AppData\Local\Temp\opencode\asset_test")
OUT.mkdir(parents=True, exist_ok=True)

API = "http://127.0.0.1:8000/v1/images/generations"
UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/120.0.0.0"}

VARIANTS = {
    # name: prompt
    "grass_v1": (
        "seamless flat top-down grass texture, uniform green ground seen directly "
        "from above, video game tileset texture, no objects, no frame, no border, "
        "edge to edge solid pattern"
    ),
    "grass_v2": (
        "pixel art grass ground texture, top-down orthographic view, dense small "
        "green blades pattern filling entire square canvas, retro 16-bit RPG "
        "tile, uniform lighting"
    ),
    "colonist_v1": (
        "single tiny pixel art human character sprite on pure white background, "
        "full body visible, standing, front view, simple medieval peasant "
        "clothing, 16-bit RPG style, isolated centered figure"
    ),
}


def gen(prompt: str, out_path: Path) -> bool:
    payload = json.dumps({"model": "wan", "prompt": prompt, "n": 1}).encode()
    req = urllib.request.Request(API, data=payload, headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=180) as r:
            result = json.loads(r.read().decode())
        url = result["data"][0]["url"]
        dl = urllib.request.Request(url, headers=UA)
        with urllib.request.urlopen(dl, timeout=120) as resp:
            data = resp.read()
        out_path.write_bytes(data)
        print(f"OK {out_path.name} ({len(data)} bytes)")
        return True
    except Exception as e:
        print(f"FAIL {out_path.name}: {e}")
        return False


for name, prompt in VARIANTS.items():
    gen(prompt, OUT / f"{name}.png")
    time.sleep(1)
