from pathlib import Path

import cairosvg

ROOT = Path(__file__).resolve().parents[2]
SVG_PATH = ROOT / "design/logo/nunu-word.svg"
ANDROID_RES = ROOT / "mobile/android/app/src/main/res"
IOS_ASSETS = ROOT / "mobile/ios/Runner/Assets.xcassets/LaunchImage.imageset"


def render(path, size):
    cairosvg.svg2png(url=str(SVG_PATH), write_to=str(path), output_width=size, output_height=size)


def main():
    for density, size in (("mdpi", 288), ("hdpi", 432), ("xhdpi", 576), ("xxhdpi", 864), ("xxxhdpi", 1152)):
        directory = ANDROID_RES / f"drawable-{density}"
        directory.mkdir(parents=True, exist_ok=True)
        render(directory / "launch_logo.png", size)
    for name, size in (("LaunchImage.png", 288), ("LaunchImage@2x.png", 576), ("LaunchImage@3x.png", 864)):
        render(IOS_ASSETS / name, size)


if __name__ == "__main__":
    main()
