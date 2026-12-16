"""Produce the checked-in Xcode project for the iOS source list."""
from pathlib import Path
import argparse
import hashlib

ROOT = Path(__file__).resolve().parents[1] / "apps/ios"
parser = argparse.ArgumentParser()
parser.add_argument("--check", action="store_true")
args = parser.parse_args()

def oid(name):
    return hashlib.sha256(name.encode()).hexdigest()[:24].upper()

def q(s):
    return '"' + s.replace('\\','\\\\').replace('"','\\"') + '"'

objects = []

def obj(key, body):
    objects.append(f"\t\t{oid(key)} = {{ {body} }};")
    return oid(key)

def arr(values):
    return "(" + ", ".join(values) + ("," if values else "") + ")"

refs, build_sources = [], []
for path in sorted((ROOT / "PrivateDocs").glob("*.swift")):
    name = path.relative_to(ROOT).as_posix()
    ref = obj("file:"+name, f'isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = {q(name)}; sourceTree = SOURCE_ROOT;')
    refs.append(ref)
    build_sources.append(obj("build:"+name, f"isa = PBXBuildFile; fileRef = {ref};"))
cpath = "../../shared/bridge/client_bridge.c"
c = obj("bridge",f'isa = PBXFileReference; lastKnownFileType = sourcecode.c.c; name = client_bridge.c; path = {q(cpath)}; sourceTree = SOURCE_ROOT;')
refs.append(c)
build_sources.append(obj("build:bridge",f"isa = PBXBuildFile; fileRef = {c};"))
h = obj("bridge.h",'isa = PBXFileReference; lastKnownFileType = sourcecode.c.h; path = PrivateDocs/Bridge.h; sourceTree = SOURCE_ROOT;')
refs.append(h)
runtime = obj("runtime",'isa = PBXFileReference; lastKnownFileType = folder; name = runtime; path = "../../shared/runtime"; sourceTree = SOURCE_ROOT;')
refs.append(runtime)
resource = obj("resource",f"isa = PBXBuildFile; fileRef = {runtime};")
catalog = obj("assets",'isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = PrivateDocs/Assets.xcassets; sourceTree = SOURCE_ROOT;')
refs.append(catalog)
catalog_resource = obj("build:assets",f"isa = PBXBuildFile; fileRef = {catalog};")
product = obj("product",'isa = PBXFileReference; explicitFileType = wrapper.application; path = PrivateDocs.app; sourceTree = BUILT_PRODUCTS_DIR;')
products = obj("products",f'isa = PBXGroup; children = ({product},); name = Products; sourceTree = "<group>";')
appgroup = obj("group",f'isa = PBXGroup; children = {arr(refs + [products])}; sourceTree = "<group>";')
sources = obj("sources",f"isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = {arr(build_sources)}; runOnlyForDeploymentPostprocessing = 0;")
resources = obj("resources",f"isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = {arr([resource, catalog_resource])}; runOnlyForDeploymentPostprocessing = 0;")
frameworks = obj("frameworks","isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;")

def config(prefix, name, settings):
    data = " ".join(f"{k} = {q(v)};" for k,v in settings.items())
    return obj(prefix+name,f"isa = XCBuildConfiguration; buildSettings = {{ {data} }}; name = {name};")

prj_configs = []
app_configs = []
for name in ("Debug","Release"):
    prj_configs.append(config("prj", name, {"IPHONEOS_DEPLOYMENT_TARGET":"17.0","SDKROOT":"iphoneos","CLANG_ENABLE_MODULES":"YES","GCC_C_LANGUAGE_STANDARD":"c11"}))
    app_configs.append(config("app", name, {
        "PRODUCT_NAME":"PrivateDocs","PRODUCT_BUNDLE_IDENTIFIER":"online.anwaning.privatedocs",
        "MARKETING_VERSION":"0.1.0","CURRENT_PROJECT_VERSION":"1","GENERATE_INFOPLIST_FILE":"YES",
        "ASSETCATALOG_COMPILER_APPICON_NAME":"AppIcon",
        "INFOPLIST_KEY_CFBundleDisplayName":"隐私文档","INFOPLIST_KEY_UILaunchScreen_Generation":"YES",
        "INFOPLIST_KEY_UIApplicationSceneManifest_Generation":"YES","INFOPLIST_KEY_UIFileSharingEnabled":"YES",
        "INFOPLIST_KEY_LSSupportsOpeningDocumentsInPlace":"YES","INFOPLIST_KEY_ITSAppUsesNonExemptEncryption":"NO",
        "TARGETED_DEVICE_FAMILY":"1","SWIFT_VERSION":"5.0","CODE_SIGN_STYLE":"Automatic",
        "SWIFT_OBJC_BRIDGING_HEADER":"PrivateDocs/Bridge.h",
        "HEADER_SEARCH_PATHS":"$(inherited) $(SRCROOT)/../../shared/bridge $(SRCROOT)/../../third_party/privatedocs-core/bindings/c-abi/include",
        "LIBRARY_SEARCH_PATHS":"$(inherited) $(SRCROOT)/../../artifacts/ios/$(PLATFORM_NAME)",
        "OTHER_LDFLAGS":"$(inherited) -lwanning_privatedocs -lobjc -lm -framework Security -framework SystemConfiguration",
        "SWIFT_OPTIMIZATION_LEVEL":"-Onone" if name=="Debug" else "-O",
        "SUPPORTED_PLATFORMS":"iphoneos iphonesimulator",
    }))
prj_list=obj("prjlist",f"isa = XCConfigurationList; buildConfigurations = {arr(prj_configs)}; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")
app_list=obj("applist",f"isa = XCConfigurationList; buildConfigurations = {arr(app_configs)}; defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")
app=obj("app",f'isa = PBXNativeTarget; buildConfigurationList = {app_list}; buildPhases = ({sources},{frameworks},{resources},); buildRules = (); dependencies = (); name = PrivateDocs; productName = PrivateDocs; productReference = {product}; productType = "com.apple.product-type.application";')
root=obj("root",f'isa = PBXProject; attributes = {{ LastUpgradeCheck = 1600; }}; buildConfigurationList = {prj_list}; compatibilityVersion = "Xcode 14.0"; developmentRegion = "zh-Hans"; hasScannedForEncodings = 0; knownRegions = ("zh-Hans",en,Base,); mainGroup = {appgroup}; productRefGroup = {products}; projectDirPath = ""; projectRoot = ""; targets = ({app},);')
data="// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 56;\n\tobjects = {\n"+"\n".join(objects)+"\n\t};\n\trootObject = "+root+";\n}\n"
path=ROOT/"PrivateDocs.xcodeproj/project.pbxproj"
if args.check:
    assert path.read_text(encoding="utf-8")==data, path
else:
    path.parent.mkdir(parents=True,exist_ok=True)
    path.write_text(data,encoding="utf-8",newline="\n")
print("Xcode source manifest verified" if args.check else "Generated Xcode project")
