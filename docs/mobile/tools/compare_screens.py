import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

ROOT = Path(__file__).resolve().parents[3]
DESIGN = ROOT / "docs/mobile/design/screens"
APP = ROOT / "mobile/build/screens"
OUT = ROOT / "mobile/build/compare"


def compare(name: str) -> float | None:
    app_file = APP / f"{name}.png"
    if not app_file.exists():
        return None
    design = Image.open(DESIGN / f"{name}.png").convert("RGB")
    app = Image.open(app_file).convert("RGB").resize(design.size, Image.LANCZOS)
    diff = ImageChops.difference(design, app)
    sheet = Image.new("RGB", (design.width * 3 + 40, design.height), (128, 128, 128))
    for index, image in enumerate((design, app, diff.point(lambda value: min(255, value * 3)))):
        sheet.paste(image, (index * (design.width + 20), 0))
    sheet.save(OUT / f"{name}.png")
    return sum(ImageStat.Stat(diff).mean) / 3 / 255 * 100


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    names = sys.argv[1:] or sorted(path.stem for path in DESIGN.glob("*.png"))
    missing = 0
    for name in names:
        score = compare(name)
        missing += score is None
        print(f"{name:20} {'MISSING' if score is None else f'{score:5.2f}% different'}")
    print(f"design | app | difference sheets: {OUT}")
    return 1 if missing else 0


if __name__ == "__main__":
    sys.exit(main())
