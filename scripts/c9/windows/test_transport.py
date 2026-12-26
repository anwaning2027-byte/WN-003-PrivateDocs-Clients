import base64
import hashlib
import unittest
import run


class Transport(unittest.TestCase):
    def test_scan(self):
        payload=b'test-only'
        fp='SHA256:'+base64.b64encode(hashlib.sha256(payload).digest()).decode().rstrip('=')
        row=b'example.invalid ssh-ed25519 '+base64.b64encode(payload)
        self.assertEqual(run.host_key([b'',b'# server comment',row],fp)[0],b'ssh-ed25519')
        for rows,pin in [([row],fp+'x'),([],fp),([row,row],fp),([b'x ssh-rsa AAAA'],fp)]:
            with self.assertRaises(ValueError):
                run.host_key(rows,pin)

    def test_source(self):
        link='https://developer.huawei.com/example/commandline-tools-linux-x64-26.0.1.450.zip?x=a%2Bb&y=z_1-2'
        self.assertEqual(run.sdk_url(link),link)
        for bad in [link.replace('https','http'),link.replace('.com','.com.invalid'),
                    link.replace('450','449'),link+'%zz',link+'#',link+'"',link+'\\',link+'\nx']:
            with self.assertRaises(ValueError):
                run.sdk_url(bad)


if __name__=='__main__':
    unittest.main()
