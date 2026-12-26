"""Check the universal app inspector using only synthetic ZIP metadata, never real releases."""
from io import BytesIO
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from zipfile import ZipFile


class DeviceChecks(unittest.TestCase):
    def inspect_pack(self, module, package, hap, permissions=()):
        name = 'online.anwaning.privatedocs.native'
        summary = dict(app=dict(bundleName=name, version=dict(name='0.1.4', code=5)),
                       modules=[dict(deviceType=module)])
        manifest = dict(app=dict(bundleName=name, versionName='0.1.4', versionCode=5,
                                 debug=False, buildMode='release'),
                        module=dict(deviceTypes=hap, requestPermissions=list(permissions)))
        inner = BytesIO()
        with ZipFile(inner, 'w') as z:
            z.writestr('module.json', json.dumps(manifest))
            z.writestr('ets/modules.abc', 'fixture')
            z.writestr('libs/arm64-v8a/libentry.so', 'fixture')
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / 'metadata-fixture.zip'
            with ZipFile(path, 'w') as z:
                z.writestr('entry-default.hap', inner.getvalue())
                info = dict(summary=summary, packages=[dict(deviceType=package)] if package else [])
                z.writestr('pack.info', json.dumps(info))
                z.writestr('pac.json', '{}')
            return subprocess.run([sys.executable, '-X', 'utf8',
                                   Path(__file__).with_name('check_harmony_release_app.py'), path,
                                   '--device', 'universal', '--version', '0.1.4', '--version-code', '5'],
                                  capture_output=True, encoding='utf8')

    def test_each_layer(self):
        both = ['phone', 'tablet']
        valid = self.inspect_pack(both, both[::-1], both)
        self.assertEqual(valid.returncode, 0, valid.stderr)
        for n in range(3):
            for invalid in (['phone'], ['tablet'], ['phone', 'tablet', 'tv'], ['phone'] * 2, []):
                with self.subTest(layer=n, devices=invalid):
                    inputs = [both, both, both]
                    inputs[n] = invalid
                    self.assertIn('设备', self.inspect_pack(*inputs).stderr)
        self.assertIn('requestPermissions', self.inspect_pack(both, both, both, ['test']).stderr)


if __name__ == '__main__':
    unittest.main()
