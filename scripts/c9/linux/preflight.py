"""C9 integrity checks shared by packaging, Windows and both Linux build roots."""
from pathlib import Path
import hashlib
import json
import re
import subprocess
import sys
import tarfile

PRODUCT = 'daad26b6a01a2f5708a226b67760e2d1c2d02247'
CORE = '7c182411c4e09fca2dc3f287ed9d4b3eb638828f'
SUB = 'third_party/privatedocs-core'
HEADER = SUB + '/bindings/c-abi/include/wanning_privatedocs.h'
LIB = 'artifacts/ohos/arm64-v8a/libwanning_privatedocs.a'
MODULE = 'apps/harmonyos/entry/src/main/module.json5'
PINS = {HEADER: '27eb4e71d57e78e8cf825dbe122a1f10c0437baa48403809feda4c0ede72d92c',
        LIB: '7d59608f66048e159c05f22e96521642f448c6b8ce8d2c46d538ed9e1455aeff'}
SDK = 'a884ba67162d1678a352fbe4eddb233042953429b5bd93802232e0feeb2022c3'
ARCHIVE = 'sources/source-with-core.tar.gz'


def require(ok, msg):
    if not ok:
        raise ValueError(msg)


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def inventory(root):
    return {f.relative_to(root).as_posix(): sha(f) for f in sorted(root.rglob('*')) if f.is_file()}


def write_list(path, items):
    path.write_text(''.join(f'{items[k]}  {k}\n' for k in sorted(items)), encoding='utf8', newline='\n')


def read_list(path):
    result = {}
    for line in path.read_text(encoding='utf8').splitlines():
        h, name = line.split('  ', 1)
        require(re.fullmatch('[0-9a-f]{64}', h) and name not in result and
                all(p not in ('', '.', '..') for p in name.split('/')) and
                not any(x in name for x in ('\\', ':', '\x00')), '清单路径或摘要无效')
        result[name] = h
    require(result, '清单为空')
    return result


def unpack(path, root):
    root.mkdir(parents=True, exist_ok=True)
    require(not any(root.iterdir()), '必须解压到空目录')
    with tarfile.open(path, 'r:gz') as tar:
        for item in tar:
            require(item.isfile() and not (root / item.name).exists(), '非普通文件或重复条目')
            tar.extract(item, root, filter='data')


def gate(root, manifest, device='phone', adapt=False):
    root = root.resolve()
    expected = read_list(manifest)
    actual = inventory(root)
    if device == 'tablet':
        p = root / MODULE
        if adapt:
            require(actual == expected, '切换平板前输入不一致')
            data = p.read_bytes()
            require(data.count(b'"deviceTypes": ["phone"]') == 1, '设备声明不是单一手机')
            p.write_bytes(data.replace(b'"deviceTypes": ["phone"]', b'"deviceTypes": ["tablet"]'))
        fixed = p.read_bytes().replace(b'"deviceTypes": ["tablet"]', b'"deviceTypes": ["phone"]')
        actual[MODULE] = hashlib.sha256(fixed).hexdigest()
    for name, h in PINS.items():
        require(actual.get(name) == h, '锁定文件缺失或不匹配 ' + name)
    for name in expected.keys() | actual.keys():
        require(expected.get(name) == actual.get(name), '输入不一致 ' + name)
    meta = dict(line.split('=', 1) for line in (root/'C9-BUILD-INPUT.txt').read_text().splitlines())
    require(meta == dict(source_commit=PRODUCT, core_commit=CORE, version_code='4', release_version='0.1.3'), '提交版本不匹配')
    app = json.loads((root/'apps/harmonyos/AppScope/app.json5').read_bytes())['app']
    mod = json.loads((root/MODULE).read_bytes())['module']
    require((app['bundleName'], app['versionName'], app['versionCode']) ==
            ('online.anwaning.privatedocs.native', '0.1.3', 4), '应用标识有误')
    require(mod['deviceTypes'] == [device] and not mod.get('requestPermissions'), '设备或权限不符')
    cpp = root/'apps/harmonyos/entry/src/main/cpp'
    cm = (cpp/'CMakeLists.txt').read_text(encoding='utf8')
    up = re.search(r'get_filename_component\(ROOT "\$\{CMAKE_CURRENT_SOURCE_DIR\}/([./]+)" ABSOLUTE\)', cm)
    require(up and (cpp/up[1]).resolve() == root, 'CMake 根路径错误')
    for key in ('set(CORE "$'+'{ROOT}/'+SUB+'")', 'target_include_directories(entry PRIVATE "$'+'{CORE}/bindings/c-abi/include" "$'+'{ROOT}/shared/bridge")',
                'artifacts/ohos/$'+'{OHOS_ARCH}/libwanning_privatedocs.a', 'transport.cpp', 'shared/bridge/client_bridge.c'):
        require(key in cm, 'CMake 缺少 ' + key)
    for rel in ('shared/bridge/client_bridge.h', 'shared/bridge/client_bridge.c',
                'apps/harmonyos/entry/src/main/cpp/transport.cpp', SUB+'/Cargo.lock', SUB+'/core/Cargo.toml',
                'apps/harmonyos/entry/src/main/resources/rawfile/runtime/samples/brand.png'):
        require((root/rel).stat().st_size > 0, '缺少 ' + rel)
    require('wnpd_abi_version' in (root/HEADER).read_text(encoding='utf8') and
            '1 << 16' in (root/SUB/'bindings/c-abi/src/lib.rs').read_text(encoding='utf8') and
            '#include "wanning_privatedocs.h"' in (root/'shared/bridge/client_bridge.h').read_text(encoding='utf8'), 'ABI 版本或引用异常')
    for script, args in [('sync_design.py', ['--check']), ('check_core_archives.py', ['ohos'])]:
        subprocess.run([sys.executable, '-I', '-B', root/'scripts'/script, *args], check=True, cwd=root)
    print('通过', device, len(actual), '项输入，CMake、C ABI 1.0、ARM64 及生成资源匹配', flush=True)


if __name__ == '__main__':
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument('root', type=Path)
    ap.add_argument('manifest', type=Path)
    ap.add_argument('device', choices=('phone', 'tablet'))
    ap.add_argument('--unpack', type=Path)
    ap.add_argument('--adapt', action='store_true')
    a = ap.parse_args()
    if a.unpack:
        unpack(a.unpack, a.root)
    gate(a.root, a.manifest, a.device, a.adapt)
