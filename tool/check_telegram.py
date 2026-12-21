"""Ask production TDLib for an ephemeral QR login token. Never expose the token."""
import ctypes as c
import json
import os
import re
import sys
import tempfile
import time


def check():
    secret = os.environ.pop('TELEGRAM_API_HASH', '')
    if not re.fullmatch('[a-fA-F0-9]{32}', secret) or len(set(secret)) == 1:
        return 2
    lib = c.CDLL(sys.argv[1])
    lib.td_execute.argtypes = [c.c_char_p]
    lib.td_execute.restype = c.c_char_p
    lib.td_execute(b'{"@type":"setLogVerbosityLevel","new_verbosity_level":0}')
    lib.td_send.argtypes = [c.c_int, c.c_char_p]
    lib.td_send.restype = None
    lib.td_receive.argtypes = [c.c_double]
    lib.td_receive.restype = c.c_char_p
    client = lib.td_create_client_id()

    def send(method, **params):
        lib.td_send(client, json.dumps({'@type': method, **params}).encode())

    with tempfile.TemporaryDirectory() as path:
        send('getOption', name='version')
        deadline = time.monotonic() + 55
        requested = False
        result = 5
        while time.monotonic() < deadline:
            event = json.loads(lib.td_receive(1) or '{}')
            if event.get('@type') == 'error':
                result = 3 if event.get('message') == 'API_ID_INVALID' else 4
                break
            state = event.get('authorization_state', {}).get('@type')
            if state == 'authorizationStateWaitTdlibParameters':
                send('setTdlibParameters', api_id=26783560, api_hash=secret,
                     database_directory=path, files_directory=path + '/files',
                     system_language_code='de', device_model='mancAgram',
                     application_version='0.1.1', system_version='Linux')
            if state == 'authorizationStateWaitPhoneNumber' and not requested:
                requested = True
                send('requestQrCodeAuthentication', other_user_ids=[])
            if requested and state == 'authorizationStateWaitOtherDeviceConfirmation':
                result = 0
                break
        send('close')
        deadline = time.monotonic() + 5
        while time.monotonic() < deadline:
            event = json.loads(lib.td_receive(1) or '{}')
            if event.get('authorization_state', {}).get('@type') == 'authorizationStateClosed':
                break
        return result


if __name__ == '__main__':
    sys.exit(check())
