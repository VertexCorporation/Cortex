"""Upload a signed Cortex IPA using the App Store Connect Build Uploads API."""
import hashlib
import json
import os
from pathlib import Path
import plistlib
import sys
import time
from urllib.error import HTTPError
from urllib.request import Request, urlopen
import zipfile

import jwt


def resource(kind, **fields):
    return {"data": {"type": kind, **fields}}


def request(path, method="GET", payload=None):
    now = int(time.time())
    claims = {"iat": now - 5, "exp": now + 600, "aud": "appstoreconnect-v1"}
    issuer = os.environ.get("APP_STORE_CONNECT_ISSUER_ID")
    claims.update({"iss": issuer} if issuer else {"sub": "user"})
    token = jwt.encode(claims, os.environ["APP_STORE_CONNECT_PRIVATE_KEY"], algorithm="ES256",
                       headers={"kid": os.environ["APP_STORE_CONNECT_KEY_ID"]})
    req = Request("https://api.appstoreconnect.apple.com/v1/" + path, method=method,
                  data=json.dumps(payload).encode() if payload else None,
                  headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"})
    try:
        with urlopen(req, timeout=60) as response:
            return json.load(response)["data"]
    except HTTPError as exc:
        raise SystemExit(f"App Store Connect {exc.code}: {exc.read().decode()}") from exc


def upload(ipa):
    with zipfile.ZipFile(ipa) as archive:
        infos = [p for p in archive.namelist()
                 if p.startswith("Payload/") and p.count("/") == 2 and p.endswith(".app/Info.plist")]
        if len(infos) != 1:
            raise SystemExit("Expected one app bundle in the IPA")
        info = plistlib.loads(archive.read(infos[0]))
    if info["CFBundleIdentifier"] != "com.vertex.cortex":
        raise SystemExit("Expected the Cortex bundle")
    build = request("buildUploads", "POST", resource("buildUploads", attributes={
        "platform": "IOS", "cfBundleShortVersionString": info["CFBundleShortVersionString"],
        "cfBundleVersion": info["CFBundleVersion"],
    }, relationships={"app": resource("apps", id="6755621587")}))
    print(f"Apple upload {build['id']}", flush=True)
    file = request("buildUploadFiles", "POST", resource("buildUploadFiles", attributes={
        "fileName": ipa.name, "fileSize": ipa.stat().st_size, "uti": "com.apple.ipa", "assetType": "ASSET",
    }, relationships={"buildUpload": resource("buildUploads", id=build["id"])}))
    with ipa.open("rb") as stream:
        sent = 0
        for op in sorted(file["attributes"]["uploadOperations"], key=lambda part: part["offset"]):
            stream.seek(op["offset"])
            chunk = stream.read(op["length"])
            if len(chunk) != op["length"] or op["offset"] != sent:
                raise SystemExit("Invalid upload byte range")
            headers = {h["name"]: h["value"] for h in op["requestHeaders"]}
            with urlopen(Request(op["url"], data=chunk, method=op["method"], headers=headers),
                         timeout=180) as response:
                response.read()
                etag = response.headers.get("ETag", "").strip('"')
                if etag and etag.lower() != hashlib.md5(chunk).hexdigest():
                    raise SystemExit("Apple storage returned an unexpected part checksum")
            sent += len(chunk)
        if sent != ipa.stat().st_size:
            raise SystemExit("Incomplete IPA transfer")
    request("buildUploadFiles/" + file["id"], "PATCH", resource(
        "buildUploadFiles", id=file["id"], attributes={"uploaded": True}))
    while True:
        state = request("buildUploads/" + build["id"])["attributes"]["state"]
        if state["state"] == "COMPLETE":
            print("Apple processed the uploaded build.")
            return
        if state["state"] == "FAILED":
            raise SystemExit(f"Apple rejected the upload: {state}")
        time.sleep(30)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Expected exactly one IPA to upload")
    upload(Path(sys.argv[1]))
