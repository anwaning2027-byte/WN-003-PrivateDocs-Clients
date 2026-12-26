#!/usr/bin/env python3
"""Read back an unsigned or signed HarmonyOS App Pack without changing it."""

import argparse
import json
from pathlib import Path
from zipfile import ZipFile


def read_json(package: ZipFile, member: str):
    return json.loads(package.read(member).decode("utf-8"))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("app", type=Path)
    parser.add_argument("--device", choices=("phone", "tablet", "universal"), required=True)
    parser.add_argument("--version", default="0.1.2")
    parser.add_argument("--version-code", type=int, default=3)
    args = parser.parse_args()

    devices = ["phone", "tablet"] if args.device == "universal" else [args.device]

    def matches(value):
        return isinstance(value, list) and sorted(value) == devices

    with ZipFile(args.app) as app:
        names = app.namelist()
        if len(names) != len(set(names)) or app.testzip() is not None:
            raise ValueError("App Pack ZIP/CRC 校验失败或含重复条目")
        if "pack.info" not in names or "pac.json" not in names:
            raise ValueError("App Pack 缺少 pack.info 或 pac.json")
        pack = read_json(app, "pack.info")["summary"]
        if pack["app"]["bundleName"] != "online.anwaning.privatedocs.native":
            raise ValueError("Bundle Name 不符合 WN-003 基线")
        if pack["app"]["version"]["name"] != args.version or pack["app"]["version"]["code"] != args.version_code:
            raise ValueError("App Pack 版本名或构建号不符")
        modules = pack["modules"]
        if len(modules) != 1 or not matches(modules[0]["deviceType"]):
            raise ValueError("App Pack 设备类型与指定目标不符")
        if len(packages := pack.get("packages", [])) == 0:
            # Some CLI builds expose package entries at the App Pack root.
            packages = read_json(app, "pack.info").get("packages", [])
        if args.device == "universal" and not packages:
            raise ValueError("缺少 package 设备声明")
        if packages and any(not matches(item.get("deviceType")) for item in packages):
            raise ValueError("App Pack 内部 package 设备类型不一致")

        hap_names = [name for name in names if name.endswith(".hap")]
        if hap_names != ["entry-default.hap"]:
            raise ValueError(f"预期单个 entry-default.hap，实际为 {hap_names}")
        with app.open(hap_names[0]) as hap_stream:
            from io import BytesIO

            with ZipFile(BytesIO(hap_stream.read())) as hap:
                hap_members = hap.namelist()
                if len(hap_members) != len(set(hap_members)) or hap.testzip() is not None:
                    raise ValueError("HAP ZIP/CRC 校验失败或含重复条目")
                manifest = read_json(hap, "module.json")
                app_manifest = manifest["app"]
                module = manifest["module"]
                if app_manifest["bundleName"] != "online.anwaning.privatedocs.native":
                    raise ValueError("HAP Bundle Name 不符合 WN-003 基线")
                if app_manifest["versionName"] != args.version or app_manifest["versionCode"] != args.version_code:
                    raise ValueError("HAP 版本名或构建号不符")
                if app_manifest.get("debug", True) is not False or app_manifest.get("buildMode") != "release":
                    raise ValueError("HAP 不是 Release／debuggable=false")
                if not matches(module.get("deviceTypes")):
                    raise ValueError("HAP module 设备类型不符")
                if module.get("requestPermissions", []):
                    raise ValueError("发现未批准的应用 requestPermissions")
                if "ets/modules.abc" not in hap_members:
                    raise ValueError("未找到编译后的 ArkTS 字节码")
                libs = [name for name in hap_members if name.startswith("libs/") and name.endswith(".so")]
                if "libs/arm64-v8a/libentry.so" not in libs or any(
                    not name.startswith("libs/arm64-v8a/") for name in libs
                ):
                    raise ValueError("原生库 ABI 不是预期的 arm64-v8a")

    print(f"通过：{args.app}")
    print(f"Bundle Name=online.anwaning.privatedocs.native；版本={args.version}（{args.version_code}）；设备={args.device}")
    print("Release、零项应用权限、ArkTS 字节码、arm64-v8a 原生库、App Pack 与 HAP CRC 均通过读回检查。")


if __name__ == "__main__":
    main()
