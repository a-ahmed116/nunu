#!/usr/bin/env python3
import re
import sys
from PIL import Image, ImageChops, ImageStat

MINT = (0x7F, 0xCD, 0xB0)
AMBER = (0xFF, 0xB0, 0x20)
RED = (0xFF, 0x5A, 0x4F)
NAMES = {"mint": MINT, "amber": AMBER, "red": RED}


def screen_size(text):
    match = re.search(r"(\d+)x(\d+)", text)
    if not match:
        raise SystemExit("no screen size")
    return int(match.group(1)), int(match.group(2))


def smaller(box, screen):
    left, top, right, bottom = box
    return (
        right > left
        and bottom > top
        and (right - left) < screen[0]
        and (bottom - top) < screen[1]
    )


def is_pinned(activities, pkg):
    for line in activities.splitlines():
        if pkg in line and "Task{" in line and "mode=pinned" in line:
            return True
    return False


def find_bounds(activities, windows, pkg, size_text):
    screen = screen_size(size_text)
    if not is_pinned(activities, pkg):
        raise SystemExit("pinned task for %s not found" % pkg)
    blocks = re.split(r"(?=\n\s*Window #\d+)", "\n" + windows)
    for block in blocks:
        header = next((line for line in block.splitlines() if line.strip()), "")
        if pkg not in header:
            continue
        match = re.search(r"Frames:.*frame=\[(\d+),(\d+)\]\[(\d+),(\d+)\]", block)
        if not match:
            continue
        box = tuple(int(v) for v in match.groups())
        if smaller(box, screen):
            return box
    raise SystemExit("pinned window bounds for %s not found" % pkg)


def crop_window(path, box):
    image = Image.open(path).convert("RGB")
    return image.crop(box)


def has_video(path, box):
    crop = crop_window(path, box)
    colorful = 0
    for pixel in crop.get_flattened_data():
        if max(pixel) - min(pixel) > 30:
            colorful += 1
            if colorful > 200:
                return True
    return False


def inside(crop):
    width, height = crop.size
    inset = 8
    if width <= inset * 2 or height <= inset * 2:
        return crop
    return crop.crop((inset, inset, width - inset, height - inset))


def changed(path_a, path_b, box, crop_a_path, crop_b_path):
    crop_a = crop_window(path_a, box)
    crop_b = crop_window(path_b, box)
    crop_a.save(crop_a_path)
    crop_b.save(crop_b_path)
    inner_a = inside(crop_a)
    inner_b = inside(crop_b)
    mean = ImageStat.Stat(inner_a).mean
    if sum(mean) / 3 < 8:
        raise SystemExit("pinned window is black")
    if ImageChops.difference(inner_a, inner_b).getbbox() is None:
        raise SystemExit("pinned window did not change")


def close_to(pixel, target, slack=48):
    return all(abs(pixel[i] - target[i]) <= slack for i in range(3))


def edge_samples(crop):
    width, height = crop.size
    inset = 1
    xs = [width // 4, width // 2, (3 * width) // 4]
    ys = [height // 4, height // 2, (3 * height) // 4]
    samples = []
    for x in xs:
        samples.append(crop.getpixel((x, inset)))
        samples.append(crop.getpixel((x, height - 1 - inset)))
    for y in ys:
        samples.append(crop.getpixel((inset, y)))
        samples.append(crop.getpixel((width - 1 - inset, y)))
    return samples


def rim_colour(path, box):
    crop = crop_window(path, box)
    samples = edge_samples(crop)
    scores = {name: 0 for name in NAMES}
    for pixel in samples:
        for name, target in NAMES.items():
            if close_to(pixel, target):
                scores[name] += 1
    best = max(scores, key=scores.get)
    if scores[best] < 6:
        return "none"
    return best


def parse_box(values):
    return tuple(int(v) for v in values)


def main():
    command = sys.argv[1]
    if command == "pinned":
        activities = open(sys.argv[2], encoding="utf-8", errors="replace").read()
        if not is_pinned(activities, sys.argv[3]):
            raise SystemExit(1)
        return
    if command == "bounds":
        activities = open(sys.argv[2], encoding="utf-8", errors="replace").read()
        windows = open(sys.argv[3], encoding="utf-8", errors="replace").read()
        box = find_bounds(activities, windows, sys.argv[4], sys.argv[5])
        print("%d %d %d %d" % box)
        return
    if command == "video":
        box = parse_box(sys.argv[3:7])
        if not has_video(sys.argv[2], box):
            raise SystemExit(1)
        return
    if command == "changed":
        box = parse_box(sys.argv[6:10])
        changed(sys.argv[2], sys.argv[3], box, sys.argv[4], sys.argv[5])
        print("pinned window changed")
        return
    if command == "rim":
        box = parse_box(sys.argv[3:7])
        colour = rim_colour(sys.argv[2], box)
        print(colour)
        if colour == "none":
            raise SystemExit(1)
        return
    if command == "ready":
        box = parse_box(sys.argv[3:7])
        if not has_video(sys.argv[2], box):
            raise SystemExit(1)
        colour = rim_colour(sys.argv[2], box)
        print(colour)
        if colour == "none":
            raise SystemExit(1)
        return
    if command == "crop":
        box = parse_box(sys.argv[4:8])
        crop_window(sys.argv[2], box).save(sys.argv[3])
        return
    raise SystemExit("unknown command")


if __name__ == "__main__":
    main()
