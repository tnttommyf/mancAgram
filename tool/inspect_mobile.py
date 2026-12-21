"""Verify a private mobile build without logging credentials or extracting app code."""
import argparse
import hashlib
import plistlib
from pathlib import Path
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
APP = "com.mancagram.app"


def require(condition, message):
    if not condition:
        raise ValueError(message)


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
            require(any("tdjson" in path.lower() for path in names), "No native TDLib")
            print("iOS", info["CFBundleShortVersionString"], "minimum", info["MinimumOSVersion"])
        elif package.suffix == ".apk":
            require("AndroidManifest.xml" in names, "Missing Android manifest")
            require("lib/arm64-v8a/libapp.so" in names, "Missing ARM64 Flutter app")
            require(any(path.startswith("lib/arm64-v8a/") and "tdjson" in path.lower() for path in names), "No ARM64 TDLib")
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
