"""Verify a private mobile build without logging credentials or extracting app code."""
import argparse
import hashlib
import plistlib
import struct
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
APP = "com.mancagram.app"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check_iphone_binary(stream):
    # Mach-O arm64, either standalone or a slice of a universal binary.
    header = stream.read(8)
    if header[:4] == bytes.fromhex("cafebabe"):
        count = struct.unpack(">I", header[4:])[0]
        require(0 < count <= 32, "Invalid slice count")
        for _ in range(count):
            cpu, _, offset, size, _ = struct.unpack(">5I", stream.read(20))
            if cpu == 0x0100000C:
                require(size >= 32 and offset >= 8 + count * 20, "Invalid arm64 slice")
                stream.seek(offset)
                header = stream.read(8)
                break
    require(header == bytes.fromhex("cffaedfe0c000001"), "Missing arm64 executable")
    stream.read(4)
    require(stream.read(4) in (struct.pack("<I", 2), struct.pack("<I", 6)), "Invalid executable type")


def verify_mobile(package: Path):
    with ZipFile(package) as archive:
        names = archive.namelist()
        require(len(names) == len(set(names)), "Duplicate paths")
        require(archive.testzip() is None, "Corrupt archive")
        for path in names:
            require(not (path.startswith("/") or ".." in path.split("/")), "Unexpected path")
            require(not path.lower().endswith((".agekey", ".p12", ".pem", ".key", ".keystore", ".jks", ".secrets.json", ".mobileprovision.bak")), "Private material in package")
        if package.suffix == ".ipa":
            root = "Payload/Runner.app/"
            info = plistlib.loads(archive.read(root + "Info.plist"))
            require(info["CFBundleIdentifier"] == APP, "Unexpected bundle identifier")
            require(info["CFBundleDisplayName"] == "mancAgram", "Unexpected name")
            require(not any("Location" in k and "UsageDescription" in k for k in info), "Location access")
            require(root + info["CFBundleExecutable"] in names, "No application binary")
            require(root + "Frameworks/App.framework/App" in names, "Missing compiled Flutter app")
            require(root + "Frameworks/tdjson.framework/tdjson" in names, "No native TDLib")
            for name in names:
                if name == root + "Info.plist" or name.endswith(".framework/Info.plist"):
                    metadata = plistlib.loads(archive.read(name))
                    path = name.removesuffix("Info.plist") + metadata["CFBundleExecutable"]
                    with archive.open(path) as stream:
                        check_iphone_binary(stream)
            print("iOS", info["CFBundleShortVersionString"], "minimum", info["MinimumOSVersion"])
        elif package.suffix == ".apk":
            require("AndroidManifest.xml" in names, "Missing Android manifest")
            require("lib/arm64-v8a/libapp.so" in names, "Missing ARM64 Flutter app")
            arm64 = [n for n in names if n.startswith("lib/arm64-v8a/") and n.endswith(".so")]
            require(any("tdjson" in path.lower() for path in arm64), "No ARM64 TDLib")
            for name in arm64:
                with archive.open(name) as stream:
                    header = stream.read(20)
                    require(header[:6] == b"\x7fELF\x02\x01" and header[16:] == struct.pack("<HH", 3, 183),
                            "Invalid ARM64 shared library")
        else:
            raise ValueError("Expected .apk or .ipa")
        originals = sorted((ROOT / "assets/originals").glob("*.png"))
        require(len(originals) == 7, "Missing artwork")
        for image in originals:
            matching = [n for n in names if n.endswith("flutter_assets/assets/originals/" + image.name)]
            require(len(matching) == 1, "Missing or duplicate " + image.name)
            require(archive.read(matching[0]) == image.read_bytes(), "Modified artwork")
        print("Verified native libraries, archive and 7 original images.")
    with package.open("rb") as stream:
        print("SHA-256", hashlib.file_digest(stream, "sha256").hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("package", type=Path)
    verify_mobile(parser.parse_args().package)
