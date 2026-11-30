"""
Tao anh thu nho (thumbnail) cho tung mon / trai cay tu bo du lieu YOLO.

Moi class chon 1 anh dep nhat: chi co 1 vat the, khung bao lon, anh du net. Cat theo khung, thu
nho 256x256 JPEG. Ket qua: mobile/assets/food_thumbs/<class_id>.jpg  (trai cay: id + 1000)

Chay trong thu muc goc du an (food-clean):
  py -m pip install pillow
  py tools/make_food_thumbs.py --root "DUONG_DAN\\dataset" --out mobile/assets/food_thumbs
  py tools/make_food_thumbs.py --root backend/dataset_fruit --offset 1000 --out mobile/assets/food_thumbs

--root la thu muc co 'images' va 'labels' (dinh dang YOLO). Quet ca train/val/valid/test.
"""
import argparse
import os
import sys
from pathlib import Path

from PIL import Image, ImageOps

IMG_EXT = {".jpg", ".jpeg", ".png", ".webp"}
SPLITS = ("train", "val", "valid", "test")
SIZE = 256


def read_boxes(label_file):
    boxes = []
    try:
        for line in Path(label_file).read_text(encoding="utf-8", errors="ignore").splitlines():
            p = line.split()
            if len(p) < 5:
                continue
            c = int(float(p[0]))
            xc, yc, w, h = (float(v) for v in p[1:5])
            boxes.append((c, xc, yc, w, h))
    except Exception:
        pass
    return boxes


def find_image(images_dir, stem):
    for ext in IMG_EXT:
        for e in (ext, ext.upper()):
            p = images_dir / (stem + e)
            if p.exists():
                return p
    return None


def score(box):
    """Khung nen chiem 35-85% anh va gan giua anh thi tot nhat."""
    _, xc, yc, w, h = box
    area = w * h
    if area < 0.15:
        return -1.0
    s = 1.0 - abs(area - 0.6)
    s -= (abs(xc - 0.5) + abs(yc - 0.5)) * 0.5
    return s


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--root", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--offset", type=int, default=0)
    a = ap.parse_args()

    root = Path(a.root)
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)

    best = {}  # class -> (score, image_path, box)
    for split in SPLITS:
        ldir = root / "labels" / split
        idir = root / "images" / split
        if not ldir.is_dir() or not idir.is_dir():
            continue
        for lf in ldir.glob("*.txt"):
            boxes = read_boxes(lf)
            if len(boxes) != 1:        # chi lay anh co dung 1 vat the cho sach
                continue
            s = score(boxes[0])
            if s < 0:
                continue
            c = boxes[0][0]
            if c in best and best[c][0] >= s:
                continue
            img = find_image(idir, lf.stem)
            if img is not None:
                best[c] = (s, img, boxes[0])

    if not best:
        print("Khong tim thay anh nao. Kiem tra --root co 'images' va 'labels' (dang YOLO).")
        sys.exit(1)

    done = 0
    for c in sorted(best):
        _, path, (_, xc, yc, w, h) = best[c]
        try:
            im = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
        except Exception as e:
            print("Bo qua", path, e)
            continue
        W, H = im.size
        side = max(w * W, h * H) * 1.08
        side = min(side, min(W, H))
        cx, cy = xc * W, yc * H
        left = min(max(cx - side / 2, 0), W - side)
        top = min(max(cy - side / 2, 0), H - side)
        crop = im.crop((int(left), int(top), int(left + side), int(top + side)))
        crop = crop.resize((SIZE, SIZE), Image.LANCZOS)
        crop.save(out / f"{c + a.offset}.jpg", "JPEG", quality=80, optimize=True)
        done += 1

    total = sum(f.stat().st_size for f in out.glob("*.jpg"))
    print(f"Xong: {done} anh, tong {total/1024:.0f} KB -> {out}")
    missing = [c for c in range(max(best) + 1) if c not in best]
    if missing:
        print("Class chua co anh:", missing, "(app se hien icon thay the)")


if __name__ == "__main__":
    main()
