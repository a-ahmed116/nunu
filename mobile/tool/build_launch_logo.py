from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "design/logo/nunu-launch.png"
ANDROID_RES = ROOT / "mobile/android/app/src/main/res"
IOS_ASSETS = ROOT / "mobile/ios/Runner/Assets.xcassets/LaunchImage.imageset"


def render(path, size):
    with Image.open(SOURCE) as source:
        source.resize((size, size), Image.LANCZOS).save(path)


def main():
    for density, size in (("mdpi", 288), ("hdpi", 432), ("xhdpi", 576), ("xxhdpi", 864), ("xxxhdpi", 1152)):
        directory = ANDROID_RES / f"drawable-{density}"
        directory.mkdir(parents=True, exist_ok=True)
        render(directory / "launch_logo.png", size)
    for name, size in (("LaunchImage.png", 288), ("LaunchImage@2x.png", 576), ("LaunchImage@3x.png", 864)):
        render(IOS_ASSETS / name, size)


if __name__ == "__main__":
    main()
