"""Check the C5 icon resources and their platform configuration without mobile SDKs."""
from hashlib import sha256
import json
from pathlib import Path
from xml.etree import ElementTree

from PIL import Image, ImageChops


ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "shared/branding"
ANDROID = ROOT / "apps/android/app/src/main"
HARMONY = ROOT / "apps/harmonyos"
IOS = ROOT / "apps/ios"
ANDROID_NS = "{http://schemas.android.com/apk/res/android}"


def png(path, size, mode):
    with Image.open(path) as image:
        assert image.format == "PNG" and image.size == (size, size) and image.mode == mode, path
        image.verify()
    return path


def max_alpha_radius(path):
    with Image.open(path) as image:
        half = image.width / 2
        opaque = image.getchannel("A").point(lambda value: 255 if value >= 16 else 0)
        return max(((x + 0.5 - half) ** 2 + (y + 0.5 - half) ** 2) ** 0.5
                   for y in range(image.height) for x in range(image.width) if opaque.getpixel((x, y)))


assert sha256((BRAND / "privatedocs-icon-master.png").read_bytes()).hexdigest() == (
    "52fd5e40b179c9f4baededc8ba085a7006bc443ba42f881256afe7606a657dde"
)
png(BRAND / "privatedocs-icon-master.png", 1254, "RGB")
manifest = ElementTree.parse(ANDROID / "AndroidManifest.xml")
assert manifest.find("application").get(ANDROID_NS + "icon") == "@mipmap/ic_launcher"
android_res = ANDROID / "res"
for qualifier, size in (("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)):
    png(android_res / f"mipmap-{qualifier}/ic_launcher.png", size, "RGB")
for api, layers in ((26, ["background", "foreground"]), (33, ["background", "foreground", "monochrome"])):
    icon = ElementTree.parse(android_res / f"mipmap-anydpi-v{api}/ic_launcher.xml").getroot()
    assert icon.tag == "adaptive-icon" and [element.tag for element in icon] == layers
    for element in icon:
        layer = element.tag
        assert element.get(ANDROID_NS + "drawable") == f"@drawable/ic_launcher_{layer}"
        path = png(android_res / f"drawable-nodpi/ic_launcher_{layer}.png", 432,
                   "RGB" if layer == "background" else "RGBA")
        if layer != "background":
            assert max_alpha_radius(path) <= 132, f"{path} exceeds the centered 66 dp circle"
mono = android_res / "drawable-nodpi/ic_launcher_monochrome.png"
with Image.open(mono) as monochrome:
    alpha = monochrome.getchannel("A")
    for channel in ("R", "G", "B"):
        assert not ImageChops.subtract(alpha, monochrome.getchannel(channel)).getbbox(), mono
play = png(BRAND / "store/google-play-512.png", 512, "RGBA")
with Image.open(play) as listing:
    assert listing.getchannel("A").getextrema() == (255, 255) and play.stat().st_size <= 1_024_000
print("Android adaptive, legacy, monochrome and Play listing icon checks passed.")

app_scope = HARMONY / "AppScope"
app = json.loads((app_scope / "app.json5").read_text(encoding="utf-8"))["app"]
module_root = HARMONY / "entry/src/main"
ability = json.loads((module_root / "module.json5").read_text(encoding="utf-8"))["module"]["abilities"][0]
assert app["icon"] == ability["icon"] == "$media:launcher_icon"
assert ability["startWindowIcon"] == "$media:app_icon"
media = app_scope / "resources/base/media"
layered = json.loads((media / "launcher_icon.json").read_text(encoding="utf-8"))["layered-image"]
assert layered == {"background": "$media:launcher_background", "foreground": "$media:launcher_foreground"}
png(media / "launcher_background.png", 1024, "RGB")
assert max_alpha_radius(png(media / "launcher_foreground.png", 1024, "RGBA")) < 512
png(module_root / "resources/base/media/app_icon.png", 216, "RGB")
agc = png(BRAND / "store/appgallery-216.png", 216, "RGB")
assert agc.stat().st_size < 500_000
print("HarmonyOS layered launcher, splash and AppGallery listing icon checks passed.")

catalog = IOS / "PrivateDocs/Assets.xcassets/AppIcon.appiconset"
images = json.loads((catalog / "Contents.json").read_text(encoding="utf-8"))["images"]
assert images == [{"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}]
png(catalog / "AppIcon.png", 1024, "RGB")
project = (IOS / "PrivateDocs.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
assert "folder.assetcatalog; path = PrivateDocs/Assets.xcassets;" in project
assert project.count('ASSETCATALOG_COMPILER_APPICON_NAME = "AppIcon";') == 2
print("iOS AppIcon asset catalog, target references and opaque 1024 px artwork checks passed.")
