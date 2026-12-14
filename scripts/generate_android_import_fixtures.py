"""Regenerate the small synthetic Android import vectors."""
from pathlib import Path

from PIL import Image, ImageDraw
from pillow_heif import register_heif_opener

root = Path(__file__).resolve().parents[1] / "apps/android/app/src/test/resources/import"
root.mkdir(parents=True, exist_ok=True)
register_heif_opener()

image = Image.new("RGB", (40, 24), (236, 199, 42))
draw = ImageDraw.Draw(image)
draw.rectangle((0, 0, 18, 10), fill=(234, 26, 34))
draw.rectangle((21, 0, 39, 10), fill=(27, 140, 55))
draw.rectangle((0, 13, 18, 23), fill=(34, 67, 206))
image.save(root / "plain.png")
image.save(root / "plain.jpg", quality=95, subsampling=0)
for value, name in [(0, "undefined-orientation.jpg"), (6, "orientation-six.jpg"), (9, "invalid-orientation.jpg")]:
    exif = Image.Exif()
    exif[274] = value
    image.save(root / name, quality=95, subsampling=0, exif=exif)
image.save(root / "plain.heic", format="HEIF", quality=90)
