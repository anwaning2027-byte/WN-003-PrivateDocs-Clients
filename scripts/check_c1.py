"""Run local C1 checks without mobile SDKs."""
from pathlib import Path
import hashlib, importlib, json, re, subprocess, sys
import xml.etree.ElementTree as XML

ROOT = Path(__file__).resolve().parents[1]
PIN = "7c182411c4e09fca2dc3f287ed9d4b3eb638828f"
CORE = ROOT / "third_party/privatedocs-core"
sys.path.insert(0, str(ROOT / ".local/syntax"))
for row in (ROOT / "docs/UI1-FREEZE.sha256").read_text().splitlines():
    sha, path = row.split("  ",1)
    assert hashlib.sha256((ROOT/path).read_bytes()).hexdigest()==sha,path
git=["git","-c","safe.directory="+CORE.as_posix(),"-C",str(CORE)]
assert subprocess.check_output([*git,"rev-parse","HEAD"]).decode().strip()==PIN
assert not subprocess.check_output([*git,"status","--porcelain","--untracked-files=no"]).strip()
print("PASS frozen UI-0/UI-1 files and pinned untouched core",flush=True)
for script in ("scripts/sync_design.py","scripts/xcode_project.py"):
    subprocess.run([sys.executable,script,"--check"],cwd=ROOT,check=True)
man=XML.parse(ROOT/"apps/android/app/src/main/AndroidManifest.xml")
namespace="{http://schemas.android.com/apk/res/android}"
assert all(p.get(namespace+"name")!="android.permission.INTERNET" for p in man.findall("uses-permission"))
for name in ("AppScope/app.json5","entry/src/main/module.json5","build-profile.json5","entry/build-profile.json5"):
    data=json.loads((ROOT/"apps/harmonyos"/name).read_text(encoding="utf-8"))
    if name.endswith("module.json5"):
        assert not data["module"].get("requestPermissions")
        assert data["module"]["deviceTypes"] == ["phone", "tablet"]
    if name == "AppScope/app.json5":
        assert data["app"]["bundleName"] == "online.anwaning.privatedocs.native"
android_config = (ROOT / "apps/android/app/build.gradle.kts").read_text(encoding="utf-8")
assert re.findall(r'applicationId\s*=\s*"([^"]+)"', android_config) == ["online.anwaning.privatedocs"]
ios_config = (ROOT / "apps/ios/PrivateDocs.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
assert set(re.findall(r'PRODUCT_BUNDLE_IDENTIFIER\s*=\s*"([^"]+)"', ios_config)) == {"online.anwaning.privatedocs"}
print("PASS platform identifiers, HarmonyOS universal target and no declared Android/OHOS network permissions")

from jsonschema import Draft202012Validator
from referencing import Registry, Resource
schema_dir=CORE/"shared/schemas"
registry=Registry().with_resources(
    (f"https://local.invalid/{p.name}", Resource.from_contents(json.loads(p.read_text(encoding="utf-8"))))
    for p in schema_dir.glob("*.json")
)
def validate(name,data):
    content=json.loads((schema_dir/name).read_text(encoding="utf-8"))
    content["$id"]=f"https://local.invalid/{name}"
    Draft202012Validator(content,registry=registry).validate(data)

vectors=CORE/"shared/test-vectors"
for schema,vector in (("plan-v1.schema.json","k2-plan.json"),
                      ("single-image-plan-v2.schema.json","k3-plan.json"),("pdf-plan-v1.schema.json","k5a-pdf-plan.json")):
    validate(schema,json.loads((vectors/vector).read_text(encoding="utf-8")))
model=[
    {"version":2,"encoding":{"format":"jpeg","quality":85,"matte":[255,255,255]},"regions":[]},
    {"version":2,"encoding":{"format":"png","effort":"balanced"},"watermark":{
        "text":"仅限办理","date":"2026-12-14","size_px":30,"opacity":102,"color":[56,86,112],
        "placement":"center","style":"regular","angle_degrees":-30},"target":None},
    {"version":2,"encoding":{"format":"webp"},"target":{"max_kb":200,"allow_resize":True},
     "regions":[{"rect":{"left":10,"top":12,"right":32,"bottom":45},"effect":{"kind":"solid","color":[38,55,71]}}]},
]
for plan in model: validate("single-image-plan-v2.schema.json",plan)
validate("pdf-plan-v1.schema.json",{"version":1,"layout":{"paper":"a4","orientation":"portrait","margin_points":24},
    "pages":[{"input_index":0,"edit":model[1]}]})
print("PASS core vectors and representative image/PDF plans against JSON Schema")

bridge=(ROOT/"shared/bridge/client_bridge.c").read_text()
header=(ROOT/"shared/bridge/client_bridge.h").read_text()
assert all("case "+op+":" in bridge for op in re.findall(r"\bC1_[A-Z_]+\b",header))
jni=(ROOT/"apps/android/app/src/main/cpp/transport.cpp").read_text()
kt=(ROOT/"apps/android/app/src/main/java/online/anwaning/privatedocs/Kernel.kt").read_text()
for method in re.findall(r"external fun (\w+)",kt):
    assert "Java_online_anwaning_privatedocs_NativeTransport_"+method in jni
napi=(ROOT/"apps/harmonyos/entry/src/main/cpp/transport.cpp").read_text()
for method in ("invoke","inspect"): assert '{"'+method+'"' in napi
print("PASS shared C command and JNI/Node-API symbols")

try:
    from tree_sitter import Language, Parser
except ImportError:
    print("Syntax parse skipped: optional parsers are not installed")
    sys.exit(0)

def arkui_projection(text):
    """Translate only the ArkUI component-block shape for a generic TS parser."""
    masked=list(text)
    token=re.compile(r"""//[^\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|\x60(?:\\.|[^\x60\\])*\x60""")
    for m in token.finditer(text):
        masked[m.start():m.end()]=[' ' if c!='\n' else '\n' for c in m.group()]
    flat=''.join(masked)
    def end(pos,left,right):
        levels=1
        while levels and pos+1<len(flat):
            pos+=1
            if flat[pos]==left:levels+=1
            elif flat[pos]==right:levels-=1
        return pos
    inserts=[]
    for match in re.finditer(r"\b(?:Row|Column|Stack|Scroll|Flex|Button)\s*\(",flat):
        close=end(match.end()-1,'(',')')
        brace=close+1
        while brace<len(flat) and flat[brace].isspace():brace+=1
        if brace==len(flat) or flat[brace]!='{':continue
        last=end(brace,'{','}')
        args=flat[match.end():close].strip()
        inserts.extend([(close,close+1,',()=> ' if args else '()=> '),(last+1,last+1,')')])
    for start,stop,repl in sorted(inserts,reverse=True):text=text[:start]+repl+text[stop:]
    return re.sub(r"\bstruct (?=[A-Za-z])","class ",text)

parsers={".swift":("swift","language"),".kt":("kotlin","language"),".kts":("kotlin","language"),
         ".c":("c","language"),".h":("c","language"),".cpp":("cpp","language"),
         ".ets":("typescript","language_typescript"),".ts":("typescript","language_typescript")}
errors=[]
count=0
for gl in ("apps","shared/bridge"):
    for path in sorted((ROOT/gl).rglob("*")):
        if not path.is_file() or path.suffix not in parsers:continue
        mod,name=parsers[path.suffix]
        parser=Parser(Language(getattr(importlib.import_module("tree_sitter_"+mod),name)()))
        content=path.read_text(encoding="utf-8")
        if path.suffix==".ets":content=arkui_projection(content)
        if path.suffix==".cpp":content=re.sub(r"\b(?:JNIEXPORT|JNICALL)\b", "", content)
        if path.suffix==".h":content=re.sub(r'#ifdef __cplusplus\n(?:extern "C" \{|\})\n#endif\n', "", content)
        payload=content.encode()
        result=parser.parse(payload).root_node
        count+=1
        def walk(node):
            if node.type=="ERROR" or node.is_missing:
                excerpt=payload[node.start_byte:min(node.end_byte,node.start_byte+60)].decode(errors="replace")
                errors.append((path.relative_to(ROOT),node.start_point.row+1,node.start_point.column+1,excerpt,node.type))
            else:
                for child in node.children:
                    if child.has_error:walk(child)
        if result.has_error:walk(result)
for error in errors:print(*error)
if errors:raise SystemExit(1)
print(f"PASS generic syntax parse of {count} sources; ArkUI projected to TypeScript, no SDK type checking")
