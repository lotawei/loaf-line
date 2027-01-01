#!/usr/bin/env python3
"""App Store Connect 小工具（1.0.0 上架辅助，不代提交审核）。

用法：
  export ASC_ISSUER_ID="<App Store Connect API 发行商 ID>"
  python3 scripts/appstore_asc.py list-apps
  python3 scripts/appstore_asc.py upload-ipa /path/to/LoafLine.ipa

Key 文件默认 /Users/work/Downloads/AuthKey_6NGWZCHHFN.p8（可用 --key 覆盖），
Key ID 默认 6NGWZCHHFN（可用 --kid 覆盖）。脚本不会打印私钥/Token。
"""
from __future__ import annotations

import argparse
import base64
import json
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request

DEFAULT_KEY = os.path.expanduser("~/Downloads/AuthKey_6NGWZCHHFN.p8")
DEFAULT_KID = "6NGWZCHHFN"
API = "https://api.appstoreconnect.apple.com"


def b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode()


def der_to_raw(der: bytes) -> bytes:
    """ECDSA DER SEQUENCE{INTEGER r, INTEGER s} -> JWT ES256 需要的 64 字节 raw。"""
    if not der or der[0] != 0x30:
        raise ValueError("签名结果不是 DER SEQUENCE")
    i = 2
    if der[1] & 0x80:
        i = 2 + (der[1] & 0x7F)

    def read_int(pos: int) -> tuple[bytes, int]:
        if der[pos] != 0x02:
            raise ValueError("DER INTEGER 解析失败")
        length = der[pos + 1]
        value = der[pos + 2 : pos + 2 + length].lstrip(b"\x00")
        return value, pos + 2 + length

    r, i = read_int(i)
    s, _ = read_int(i)
    return r.rjust(32, b"\x00") + s.rjust(32, b"\x00")


def make_token(key_path: str, kid: str, issuer: str) -> str:
    header = b64url(json.dumps({"alg": "ES256", "kid": kid, "typ": "JWT"}, separators=(",", ":")).encode())
    payload = b64url(
        json.dumps(
            {
                "iss": issuer,
                "iat": int(time.time()) - 5,
                "exp": int(time.time()) + 900,
                "aud": "appstoreconnect-v1",
            },
            separators=(",", ":"),
        ).encode()
    )
    signing_input = f"{header}.{payload}".encode()
    der = subprocess.run(
        ["openssl", "dgst", "-sha256", "-sign", key_path],
        input=signing_input,
        capture_output=True,
        check=True,
    ).stdout
    return f"{header}.{payload}.{b64url(der_to_raw(der))}"


def api_get(token: str, path: str) -> dict:
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    req = urllib.request.Request(API + path, headers={"Authorization": f"Bearer {token}"})
    try:
        with opener.open(req, timeout=30) as resp:
            return json.loads(resp.read().decode())
    except urllib.error.HTTPError as exc:
        body = exc.read().decode(errors="replace")
        raise SystemExit(f"ASC API {exc.code}: {body[:600]}") from exc


def cmd_list_apps(args, token: str) -> int:
    query = "/v1/apps?limit=50&fields[apps]=name,bundleId,sku,primaryLocale"
    if args.bundle:
        from urllib.parse import quote

        query += "&filter[bundleId]=" + quote(args.bundle)
    data = api_get(token, query)
    apps = data.get("data", [])
    if not apps:
        print("没有查到 App（可能 App 记录还没在 App Store Connect 创建，或 Key 无权限）")
        return 1
    for app in apps:
        attr = app.get("attributes", {})
        print(
            f"{app.get('id')} | {attr.get('bundleId')} | {attr.get('sku')} | "
            f"{attr.get('name')} | {attr.get('primaryLocale')}"
        )
    return 0


def cmd_upload_ipa(args, token: str) -> int:
    del token  # altool 自己用 api key 认证
    if not os.path.isfile(args.ipa):
        print(f"IPA 不存在：{args.ipa}")
        return 2
    cmd = [
        "xcrun",
        "altool",
        "--upload-app",
        "-f",
        args.ipa,
        "-t",
        "ios",
        "--apiKey",
        args.kid,
        "--apiIssuer",
        args.issuer,
    ]
    print("运行:", " ".join(cmd[:6]), "... (key 文件需位于 ~/private_keys 或 ~/.appstoreconnect/private_keys)")
    return subprocess.call(cmd)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="App Store Connect 1.0.0 辅助工具")
    parser.add_argument("--key", default=DEFAULT_KEY)
    parser.add_argument("--kid", default=DEFAULT_KID)
    parser.add_argument("--issuer", default=os.environ.get("ASC_ISSUER_ID", ""))
    parser.add_argument("--bundle", default="")
    sub = parser.add_subparsers(dest="cmd", required=True)
    sub.add_parser("list-apps")
    up = sub.add_parser("upload-ipa")
    up.add_argument("ipa")
    args = parser.parse_args(argv)
    if not args.issuer:
        print("缺少 Issuer ID：请设置环境变量 ASC_ISSUER_ID 或传 --issuer。")
        print("位置：App Store Connect → 用户和访问 → 集成 → App Store Connect API → 发行商 ID。")
        return 2
    if not os.path.isfile(args.key):
        print(f"找不到 API Key：{args.key}")
        return 2
    if args.cmd == "upload-ipa":
        return cmd_upload_ipa(args, "")
    token = make_token(args.key, args.kid, args.issuer)
    if args.cmd == "list-apps":
        return cmd_list_apps(args, token)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
