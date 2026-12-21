"""Fail closed if the compiled ARM64 app lacks the exact configured credentials."""
import json
import re
import struct
import sys
import zipfile
from pathlib import Path


def has_api_id(binary):
    # Dart AOT uses a tagged small integer. ARM64 MOVZ + MOVK load its halves.
    value = 26783560 << 1
    for opcode in (0x52800000, 0xD2800000):
        for register in range(31):
            low = opcode | ((value & 65535) << 5) | register
            high = opcode | 0x20200000 | ((value >> 16) << 5) | register
            if struct.pack('<II', low, high) in binary:
                return True
    return False


def verify(config, package):
    expected = json.loads(config.read_text())['TELEGRAM_API_HASH']
    if not re.fullmatch('[a-fA-F0-9]{32}', expected) or len(set(expected)) == 1:
        return False
    name = ('lib/arm64-v8a/libapp.so' if package.suffix == '.apk'
            else 'Payload/Runner.app/Frameworks/App.framework/App')
    with zipfile.ZipFile(package) as archive:
        binary = archive.read(name)
    return has_api_id(binary) and expected.encode('ascii') in binary


if __name__ == '__main__':
    try:
        ok = verify(Path(sys.argv[1]), Path(sys.argv[2]))
    except Exception:
        ok = False
    if not ok:
        sys.exit('Could not verify compiled Telegram registration')
    print('Compiled API ID and complete hash match the registration.')
