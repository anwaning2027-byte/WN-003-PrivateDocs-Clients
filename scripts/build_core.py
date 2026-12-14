"""Build pinned Rust static libraries outside the three source trees."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess

root=Path(__file__).resolve().parents[1]
core=root/"third_party/privatedocs-core"
pin="6f1a191e79718b296de23ffb90388ea5913dcf70"
parser=argparse.ArgumentParser()
parser.add_argument("platform", choices=["ios","android","ohos"])
parser.add_argument("--offline-config", type=Path)
parser.add_argument("--ios-simulator-arch", choices=["all","arm64","x86_64"], default="all")
args=parser.parse_args()
git=["git","-c","safe.directory="+core.as_posix(),"-C",str(core)]
assert subprocess.check_output([*git,"rev-parse","HEAD"]).decode().strip()==pin,"Wrong pinned core"
assert not subprocess.check_output([*git,"status","--porcelain","--untracked-files=no"]).strip(),"Modified core"
if args.platform=="ios":
    items=[("aarch64-apple-ios","iphoneos")]
    if args.ios_simulator_arch in ("all","arm64"):
        items.append(("aarch64-apple-ios-sim","iphonesimulator"))
    if args.ios_simulator_arch in ("all","x86_64"):
        items.append(("x86_64-apple-ios","iphonesimulator"))
else:
    items=[("aarch64-linux-android" if args.platform=="android" else "aarch64-unknown-linux-ohos","arm64-v8a")]
build=Path(os.environ.get("CARGO_TARGET_DIR",str(root/".local"/"rust-target"))).resolve()
build.mkdir(parents=True,exist_ok=True)
env=os.environ.copy()
env["CARGO_TARGET_DIR"]=str(build)
env.setdefault("CARGO_INCREMENTAL","0")
outputs={}
for target,dest in items:
    command=["cargo"]
    if args.offline_config:
        command+=["--config",str(args.offline_config.resolve())]
    command+=["build","--release","--locked","-p","privatedocs-c-abi","--target",target]
    if args.offline_config:
        command+=["--offline"]
    subprocess.run(command,cwd=core,env=env,check=True)
    outputs.setdefault(dest,[]).append(build/target/"release/libwanning_privatedocs.a")
for dest,archives in outputs.items():
    directory=root/"artifacts"/args.platform/dest
    directory.mkdir(parents=True,exist_ok=True)
    out=directory/"libwanning_privatedocs.a"
    if len(archives)>1:
        subprocess.run(["xcrun","lipo","-create",*archives,"-output",out],check=True)
    else:
        shutil.copyfile(archives[0],out)
    print(out)
