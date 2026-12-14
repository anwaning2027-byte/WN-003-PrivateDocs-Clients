"""Generate the original, fictional sample rasters and icon masks with Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

PATH = Path(__file__).resolve().parent
FONT = Path("C:/Windows/Fonts/msyh.ttc")
BOLD = Path("C:/Windows/Fonts/msyhbd.ttc")

def font(pt, bold=False):
    return ImageFont.truetype(str(BOLD if bold else FONT), pt)

def field(draw, x, y, label, value):
    draw.text((x, y), label, "#597080", font=font(27))
    draw.text((x, y + 42), value, "#263747", font=font(38, True))

def card():
    img = Image.new("RGB", (1200, 900), "#dce5e7")
    d = ImageDraw.Draw(img)
    for y in range(40, 900, 12):
        d.line((0, y, 1200, y), fill="#d7e1e3", width=1)
    d.rounded_rectangle((72, 150, 1132, 774), radius=40, fill="#bccbd0")
    d.rounded_rectangle((62, 131, 1138, 741), radius=40, fill="#faf8f3")
    d.rounded_rectangle((91, 160, 1109, 713), radius=27, outline="#ced8dc", width=3)
    d.text((129, 210), "虚构资料卡", "#263747", font=font(53, True))
    d.text((131, 296), "示例用途  /  仅供体验", "#94612e", font=font(29))
    d.line((132, 358, 690, 358), fill="#dce4e6", width=3)
    field(d, 130, 392, "示例姓名", "样例人")
    field(d, 130, 535, "示例编号", "DEMO 003-0000")
    d.rounded_rectangle((754, 205, 1045, 601), radius=22, fill="#dce6eb")
    d.ellipse((826, 278, 967, 419), fill="#91a8b9")
    d.rounded_rectangle((794, 428, 1007, 559), radius=52, fill="#91a8b9")
    d.text((756, 632), "合成插图 · 无个人资料", "#536678", font=font(24))
    return img

def paper(title, caption, highlight):
    img = Image.new("RGB", (900, 1200), "#dce5e7")
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((77, 82, 831, 1135), radius=32, fill="#becdd0")
    d.rounded_rectangle((64, 64, 828, 1114), radius=27, fill="#fcfaf7")
    d.rectangle((105, 125, 123, 245), fill=highlight)
    d.text((153, 121), title, "#263747", font=font(48, True))
    d.text((155, 196), caption, "#6d5b4c", font=font(27))
    for cy, (label, value) in enumerate([("材料索引", "DEMO / 003"), ("用途说明", "仅用于演示交付流程"), ("备注", "本页全部内容为虚构")]):
        y = 315 + cy * 192
        d.line((116, y - 30, 764, y - 30), fill="#dce4e6", width=3)
        field(d, 117, y, label, value)
    d.text((116, 1021), "合成示例  /  隐私文档", "#667582", font=font(27))
    return img

def chat():
    img = Image.new("RGBA", (900, 1200), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((46, 41, 854, 1158), radius=64, fill="#eef3f4")
    d.rounded_rectangle((80, 73, 820, 244), radius=30, fill="#385670")
    d.text((129, 127), "演示对话", "#fff", font=font(49, True))
    d.text((123, 296), "虚构内容 · 请勿作为真实记录使用", "#536678", font=font(24))
    rows = [
        (118, 390, 632, 515, "这是用于展示遮挡的消息。", "#fff"),
        (267, 573, 783, 697, "示例编号：DEMO-003", "#d5e3ec"),
        (118, 751, 690, 875, "分享截图前，可以覆盖这行文字。", "#fff"),
    ]
    for x, y, r, b, msg, fg in rows:
        d.rounded_rectangle((x, y, r, b), 25, fill=fg)
        d.text((x + 27, y + 41), msg, "#263747", font=font(26))
    return img

card().save(PATH / "document.png", optimize=True)
paper("入职材料", "提交清单 · 虚构样例", "#6f8f9d").save(PATH / "employment.png", optimize=True)
paper("租房材料", "资料副本 · 虚构样例", "#ac885e").save(PATH / "rental.png", optimize=True)
chat().save(PATH / "chat.png", optimize=True)

paths = {
    "image": [[(4, 19),(9, 13),(13, 17),(16, 14),(20, 19)]],
    "plus": [[(12, 5),(12, 19)],[(5, 12),(19, 12)]],
    "right": [[(9, 5),(16, 12),(9, 19)]],
    "left": [[(15, 5),(8, 12),(15, 19)]],
    "up": [[(5, 15),(12, 8),(19, 15)]],
    "down": [[(5, 9),(12, 16),(19, 9)]],
    "close": [[(6, 6),(18, 18)],[(18, 6),(6, 18)]],
    "check": [[(4, 13),(9, 18),(20, 7)]],
    "mask": [[(7, 4),(4, 4),(4, 8)],[(17, 4),(20, 4),(20, 8)],[(4, 17),(4, 20),(7, 20)],[(17, 20),(20, 20),(20, 17)],[(8, 12),(16, 12)]],
    "compress": [[(4, 4),(10, 10),(10, 5)],[(10, 10),(5, 10)],[(20, 20),(14, 14),(14, 19)],[(14, 14),(19, 14)]],
    "format": [[(3, 8),(20, 8),(16, 4)],[(21, 16),(4, 16),(8, 20)]],
    "undo": [[(9, 5),(4, 10),(9, 15)],[(4, 10),(15, 10),(19, 13),(19, 17)]],
    "redo": [[(15, 5),(20, 10),(15, 15)],[(20, 10),(9, 10),(5, 13),(5, 17)]],
    "share": [[(12, 15),(12, 3),(8, 7)],[(12, 3),(16, 7)],[(6, 11),(4, 11),(4, 21),(20, 21),(20, 11),(18, 11)]],
    "save": [[(12, 3),(12, 15),(8, 11)],[(12, 15),(16, 11)],[(4, 17),(4, 21),(20, 21),(20, 17)]],
    "folder": [[(3, 19),(3, 6),(10, 6),(12, 8),(21, 8),(21, 19),(3, 19)]],
    "home": [[(3, 11),(12, 4),(21, 11)],[(6, 10),(6, 20),(18, 20),(18, 10)]],
    "grip": [[(6, 7),(18, 7)],[(6, 12),(18, 12)],[(6, 17),(18, 17)]],
    "delete": [[(4, 6),(20, 6)],[(7, 6),(8, 21),(16, 21),(17, 6)],[(9, 6),(9, 3),(15, 3),(15, 6)]],
    "alert": [[(12, 3),(22, 20),(2, 20),(12, 3)],[(12, 9),(12, 13)],[(12, 16),(12, 17)]],
    "privacy": [[(12, 3),(20, 6),(19, 15),(12, 21),(5, 15),(4, 6),(12, 3)],[(8, 12),(11, 15),(16, 9)]],
    "pdf": [[(15, 3),(20, 8),(20, 21),(5, 21),(5, 3),(15, 3),(15, 8),(20, 8)],[(8, 12),(16, 12)],[(8, 16),(14, 16)]],
    "batch": [[(6, 7),(6, 3),(21, 3),(21, 17),(17, 17)],[(3, 7),(17, 7),(17, 21),(3, 21),(3, 7)],[(6, 12),(14, 12)],[(6, 16),(12, 16)]],
    "watermark": [[(7, 15),(9, 11),(9, 6),(11, 3),(14, 3),(16, 6),(15, 11),(17, 15)],[(4, 15),(20, 15),(20, 19),(4, 19),(4, 15)],[(6, 22),(18, 22)]],
    "person": [[(4, 21),(4, 18),(8, 15),(16, 15),(20, 18),(20, 21)]],
    "key": [[(13, 10),(21, 18),(18, 21),(15, 18),(17, 16),(15, 14)]],
    "theme": [[(12, 2),(12, 4)],[(12, 20),(12, 22)],[(2, 12),(4, 12)],[(20, 12),(22, 12)],[(5, 5),(7, 7)],[(17, 17),(19, 19)],[(5, 19),(7, 17)],[(17, 7),(19, 5)]],
    "eye": [[(2, 12),(6, 8),(12, 6),(18, 8),(22, 12),(18, 16),(12, 18),(6, 16),(2, 12)]],
    "info": [[(12, 11),(12, 17)],[(12, 7),(12, 8)]],
    "expand": [[(8, 4),(4, 4),(4, 8)],[(16, 4),(20, 4),(20, 8)],[(20, 16),(20, 20),(16, 20)],[(4, 16),(4, 20),(8, 20)]],
}
icons = PATH / "icons"
icons.mkdir(exist_ok=True)
for name, strokes in paths.items():
    img = Image.new("RGBA", (96, 96), (255, 255, 255, 0))
    draw = ImageDraw.Draw(img)
    def xy(coords):
        return [p * 4 for p in coords]
    for line in strokes:
        draw.line([tuple(xy(p)) for p in line], fill="white", width=7, joint="curve")
        for x, y in [line[0], line[-1]]:
            draw.ellipse((x*4-3,y*4-3,x*4+3,y*4+3), fill="white")
    if name in {"image"}:
        draw.rounded_rectangle(xy((3, 4, 21, 20)), radius=10, outline="white", width=7)
        draw.ellipse(xy((13, 8, 16, 11)), fill="white")
    if name in {"eye", "person", "theme", "info", "key"}:
        rects = {"eye": (9,9,15,15), "person": (8,3,16,11), "theme": (7,7,17,17),
                 "info": (3,3,21,21), "key": (3,3,14,14)}
        draw.ellipse(xy(rects[name]), outline="white", width=7)
    img.resize((48, 48), Image.Resampling.LANCZOS).save(icons / (name + ".png"))

brand = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
d = ImageDraw.Draw(brand)
d.rounded_rectangle((0, 0, 95, 95), radius=23, fill="#385670")
d.rounded_rectangle((29, 20, 68, 76), radius=8, outline="#eff4f6", width=4)
d.line((39, 34, 57, 34), fill="#eff4f6", width=4)
d.line((39, 43, 48, 43), fill="#eff4f6", width=4)
d.rounded_rectangle((38, 51, 59, 63), radius=3, fill="#e4be89")
brand.save(PATH / "brand.png")
