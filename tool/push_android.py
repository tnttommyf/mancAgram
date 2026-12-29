"""Generate the Firebase Android client descriptor. No provider credentials."""
from hashlib import sha256
import json
from pathlib import Path
from urllib.request import urlopen

path = Path(__file__).resolve().parents[1] / "android/app/google-services.json"
with urlopen("https://mancagram-backend.tommyf.prod.page/v1/push/android", timeout=20) as res:
    config = json.load(res)
if (config["project"] != "mancagram" or config["sender"] != "519688777931" or
        config["app"] != "1:519688777931:android:5a7bb836689ab3b006ab4e" or
        sha256(config["api"].encode()).hexdigest() != "1a1fca5a5d7505296ff1a4e04fcc8c1686d76d4162198a8e66817d56e2760ceb"):
    raise SystemExit("Firebase Android client mismatch")
data = {"project_info": {"project_number": config["sender"], "project_id": config["project"],
                         "storage_bucket": "mancagram.firebasestorage.app"},
        "client": [{"client_info": {"mobilesdk_app_id": config["app"],
                                    "android_client_info": {"package_name": "com.mancagram.app"}},
                    "oauth_client": [], "api_key": [{"current_key": config["api"]}],
                    "services": {"appinvite_service": {"other_platform_oauth_client": []}}}],
        "configuration_version": "1"}
path.write_text(json.dumps(data, indent=2) + "\n")
