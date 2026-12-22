from io import BytesIO
from pathlib import Path
import hashlib
import subprocess
import sys
from zipfile import ZipFile
from preflight import require


def verify(root, device, file, original=None):
    subprocess.run([sys.executable, '-I', '-B', root/'scripts/check_harmony_release_app.py',
                    file, '--device', device, '--version', '0.1.3', '--version-code', '4'], check=True)
    with ZipFile(file) as outer:
        outer.fp.seek(outer.start_dir-16)
        require((b' sign block>' in outer.fp.read(16)) == bool(original), '外层签名标记异常')
        if original:
            with ZipFile(original) as previous:
                require(sorted(previous.namelist()) == sorted(outer.namelist()) and
                        all(previous.read(n)==outer.read(n) for n in outer.namelist()), '签名前后内容不一致')
        with ZipFile(BytesIO(outer.read('entry-default.hap'))) as hap:
            require(hap.read('ets/modules.abc').startswith(b'PANDA\0\0\0'), 'ABC 标识错误')
            for name in hap.namelist():
                if name.endswith('.so'):
                    data = hap.read(name)
                    require(name.startswith('libs/arm64-v8a/') and data[:6]==b'\x7fELF\x02\x01'
                            and data[18:20]==b'\xb7\0', '非 ARM64 ELF')
                    print(name, hashlib.sha256(data).hexdigest())


if __name__=='__main__':
    verify(Path(sys.argv[1]), *sys.argv[2:])
