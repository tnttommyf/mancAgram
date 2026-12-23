"""WSGI entry point. Run only behind TLS and rate limits on a private disk."""
import base64
import io
from PIL import Image
import hashlib
import hmac
import json
import os
import sqlite3
import time
from contextlib import closing
from urllib.parse import parse_qsl

COLORS = {None, 'Metallic Blue', 'Cherry Red', 'Bordeaux', 'Emerald Green',
          'Midnight Blue', 'Champagne Gold', 'Silver', 'Graphite', 'Black Gold', 'Deep Purple'}


def account(proof):
    fields = parse_qsl(proof, strict_parsing=True, keep_blank_values=True, max_num_fields=24)
    data = dict(fields)
    if len(fields) != len(data):
        raise ValueError()
    signature = data.pop('hash')
    message = '\n'.join(f'{k}={data[k]}' for k in sorted(data)).encode()
    secret = hmac.digest(b'WebAppData', os.environ['PROFILE_BOT_TOKEN'].encode(), hashlib.sha256)
    if not hmac.compare_digest(hmac.digest(secret, message, hashlib.sha256).hex(), signature):
        raise ValueError()
    if not -10 <= time.time() - int(data['auth_date']) <= 180:
        raise ValueError()
    uid = json.loads(data['user'])['id']
    if type(uid) is not int or uid <= 0:
        raise ValueError()
    return uid


def image(data):
    if data is None:
        return None
    raw = base64.b64decode(data, validate=True)
    if len(raw) > 800000:
        raise ValueError()
    with Image.open(io.BytesIO(raw), formats=['JPEG']) as pic:
        if pic.size != (1200, 400):
            raise ValueError()
        clean = io.BytesIO()
        clean_pic = pic.convert('RGB')
        clean_pic.info.clear()
        clean_pic.save(clean, format='JPEG', quality=92)
        return clean.getvalue()


def handle(body):
    viewer = account(body['init'])
    target = body['target']
    if type(target) is not int or not 0 < target < 2**53:
        raise ValueError()
    patch = body.get('patch')
    if patch is not None and (target != viewer or not isinstance(patch, dict)):
        raise ValueError()
    with closing(sqlite3.connect(os.environ['PROFILE_DB'])) as db, db:
        db.execute('CREATE TABLE IF NOT EXISTS profiles(uid INTEGER PRIMARY KEY, palette TEXT, banner BLOB)')
        if patch is not None:
            if set(patch) == {'palette'} and patch['palette'] in COLORS:
                db.execute('INSERT INTO profiles(uid,palette) VALUES(?,?) ON CONFLICT(uid) DO UPDATE SET palette=excluded.palette', (viewer,patch['palette']))
            elif set(patch) == {'banner'}:
                db.execute('INSERT INTO profiles(uid,banner) VALUES(?,?) ON CONFLICT(uid) DO UPDATE SET banner=excluded.banner', (viewer,image(patch['banner'])))
            else:
                raise ValueError()
            db.execute('DELETE FROM profiles WHERE uid=? AND palette IS NULL AND banner IS NULL', (viewer,))
        row = db.execute('SELECT palette,banner FROM profiles WHERE uid=?', (target,)).fetchone()
        return dict(viewer=viewer, target=target, palette=row[0] if row else None,
                    banner=base64.b64encode(row[1]).decode() if row and row[1] else None)


def application(env, respond):
    headers = [('Content-Type','application/json'),('Cache-Control','no-store'),('X-Content-Type-Options','nosniff')]
    try:
        if env['REQUEST_METHOD'] != 'POST' or env['PATH_INFO'] != '/v1/profile':
            raise ValueError()
        size = int(env.get('CONTENT_LENGTH') or 0)
        if not 0 < size <= 1150000 or env.get('CONTENT_TYPE','').split(';')[0] != 'application/json':
            raise ValueError()
        result = handle(json.loads(env['wsgi.input'].read(size)))
        payload = json.dumps(result).encode()
    except (ValueError, KeyError, TypeError, IndexError, OverflowError, OSError):
        respond('403 Forbidden',headers)
        return [b'{}']
    respond('200 OK',headers)
    return [payload]
