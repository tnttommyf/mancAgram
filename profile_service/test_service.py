import os, time, unittest, secrets, json, hmac, tempfile
from urllib.parse import urlencode
from unittest.mock import patch
from service import handle

def proof(uid, age=0):
    fields = dict(auth_date=int(time.time())-age, user=json.dumps(dict(id=uid)))
    message = '\n'.join(f'{k}={v}' for k,v in sorted(fields.items()))
    key = hmac.digest(b'WebAppData',os.environ['PROFILE_BOT_TOKEN'].encode(),'sha256')
    return urlencode(dict(fields,hash=hmac.digest(key,message.encode(),'sha256').hex()))

class Profiles(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        env = patch.dict(os.environ,PROFILE_DB=folder.name+'/db',PROFILE_BOT_TOKEN=secrets.token_hex())
        env.start()
        self.addCleanup(env.stop)

    def test_colors(self):
        a,b = proof(11),proof(22)
        handle(dict(init=a,target=11,patch=dict(palette='Deep Purple')))
        self.assertEqual(handle(dict(init=b,target=11))['palette'],'Deep Purple')
        self.assertIsNone(handle(dict(init=b,target=22))['palette'])
        for bad in (b,proof(11,300),a+'x',a+'&user=11'):
            with self.assertRaises(ValueError):
                handle(dict(init=bad,target=11,patch=dict(palette=None)))
        handle(dict(init=a,target=11,patch=dict(palette=None)))
        self.assertIsNone(handle(dict(init=b,target=11))['palette'])

    def test_banner(self):
        import base64, io
        from PIL import Image
        f = io.BytesIO()
        Image.new('RGB',(1200,400),'purple').save(f,'JPEG',comment=b'private')
        encoded = base64.b64encode(f.getvalue()).decode()
        a,b = proof(11),proof(22)
        handle(dict(init=a,target=11,patch=dict(palette='Bordeaux')))
        handle(dict(init=a,target=11,patch=dict(banner=encoded)))
        seen = handle(dict(init=b,target=11))
        self.assertNotIn(b'private',base64.b64decode(seen['banner']))
        self.assertEqual(seen['palette'],'Bordeaux')
        self.assertIsNone(handle(dict(init=b,target=22))['banner'])
        with self.assertRaises(ValueError):
            handle(dict(init=b,target=11,patch=dict(banner=None)))
        with self.assertRaises((ValueError,OSError)):
            handle(dict(init=a,target=11,patch=dict(banner='bad')))
        handle(dict(init=a,target=11,patch=dict(banner=None)))
        self.assertIsNone(handle(dict(init=b,target=11))['banner'])
        self.assertEqual(handle(dict(init=b,target=11))['palette'],'Bordeaux')
