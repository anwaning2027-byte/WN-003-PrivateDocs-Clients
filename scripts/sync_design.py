"""Generate platform design values from the approved UI tokens."""
import argparse
import json
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]
D = ROOT / "shared/design"
colors = json.loads((D / "tokens.json").read_text(encoding="utf-8"))
scenes = json.loads((D / "scenarios.json").read_text(encoding="utf-8"))
quoted = lambda s: json.dumps(s, ensure_ascii=False)

swift = "import SwiftUI\nimport UIKit\n\nstruct C1Scenario: Identifiable { let id,name,description,format,tool:String; let watermark:String? }\n"
swift += "enum Design {\n    private static func tone(_ light:UInt32,_ dark:UInt32)->Color {\n"
swift += "        Color(uiColor:UIColor { traits in let rgb = traits.userInterfaceStyle == .dark ? dark : light\n"
swift += "            return UIColor(red:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255,alpha:1)\n        })\n    }\n"
for key, light in colors["light"].items():
    swift += f"    static let {key} = tone(0x{light[1:]},0x{colors['dark'][key][1:]})\n"
swift += f"    static let canvas = tone(0x{colors['canvas'][1:]},0x{colors['canvas'][1:]})\n"
swift += "    static let scenarios:[C1Scenario] = [\n"
for s in scenes:
    t = ", ".join(f"{k}:{quoted(s[k])}" for k in ("id","name","description","format","tool"))
    swift += f"        C1Scenario({t}, watermark:{quoted(s['text']) if s['text'] else 'nil'}),\n"
swift += "    ]\n}\n"

kt = """package online.anwaning.privatedocs

import androidx.compose.ui.graphics.Color
data class Scenario(val id:String,val name:String,val description:String,val format:String,val tool:String,val text:String?)
object Design {
"""
names = ", ".join("val "+k+":Color" for k in colors["light"])
kt += f"    data class Palette({names})\n"
for mode in ("light","dark"):
    values = ", ".join("Color(0xFF"+v[1:]+")" for v in colors[mode].values())
    kt += f"    val {mode} = Palette({values})\n"
kt += "    val canvas = Color(0xFF"+colors["canvas"][1:]+")\n    val scenarios = listOf(\n"
for s in scenes:
    values = ", ".join(quoted(s[k]) if s[k] is not None else "null" for k in ("id","name","description","format","tool","text"))
    kt += f"        Scenario({values}),\n"
kt += "    )\n}\n"

ets = "export class Palette {\n"
for k in colors["light"]:
    ets += f"  {k}: string = {quoted(colors['light'][k])};\n"
ets += "}\nexport const light: Palette = new Palette();\nexport function darkPalette(): Palette {\n  const p: Palette = new Palette();\n"
for k,v in colors["dark"].items():
    ets += f"  p.{k} = {quoted(v)};\n"
ets += "  return p;\n}\n"
ets += f"export const canvasColor: string = {quoted(colors['canvas'])};\n"
scenario_fields = ("id", "name", "description", "format", "tool", "text")
ets += "export class Scenario {\n"
ets += "".join(f"  {field}: string;\n" for field in scenario_fields)
ets += "\n  constructor(" + ", ".join(f"{field}: string" for field in scenario_fields) + ") {\n"
ets += "".join(f"    this.{field} = {field};\n" for field in scenario_fields)
ets += "  }\n}\nexport const scenarios: Scenario[] = [\n"
for s in scenes:
    values = ", ".join(quoted(s[k] or "") for k in ("id","name","description","format","tool","text"))
    ets += f"  new Scenario({values}),\n"
ets += "];\n"

parser = argparse.ArgumentParser()
parser.add_argument("--check", action="store_true")
parser.add_argument("--harmony-runtime", action="store_true")
args = parser.parse_args()
targets = {
    "apps/ios/PrivateDocs/Design.swift": swift,
    "apps/android/app/src/main/java/online/anwaning/privatedocs/Design.kt": kt,
    "apps/harmonyos/entry/src/main/ets/Design.ets": ets,
}
for name, content in targets.items():
    path = ROOT / name
    if args.check:
        assert path.read_text(encoding="utf-8") == content, name
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content,encoding="utf-8",newline="\n")

proto=ROOT/"prototypes/ui1/site"
resources = ROOT/"shared/runtime"
for directory,names in {
    "samples": ["brand.png","document.png","employment.png","rental.png","chat.png"],
    "icons": ["pdf.png","batch.png","person.png","key.png","mask.png","image.png","privacy.png","right.png"],
    "licenses": ["MIT.txt","OFL-NotoSansSC.txt","LICENSE-ICC.txt","DEPENDENCIES.txt"]
}.items():
    p = proto / ("assets" if directory=="samples" else "assets/icons" if directory=="icons" else "licenses")
    for name in names:
        dest=resources/directory/name
        if args.check:
            assert dest.read_bytes() == (p/name).read_bytes(), dest
        else:
            dest.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(p/name,dest)
if args.harmony_runtime:
    h=ROOT/"apps/harmonyos/entry/src/main/resources/rawfile/runtime"
    shutil.copytree(resources,h,dirs_exist_ok=True)
print("Checked shared design and runtime resources" if args.check else "Generated shared design and runtime resources")
