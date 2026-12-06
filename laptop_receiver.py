#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
体检 App 笔记本备份接收端。

用法：
    python3 laptop_receiver.py --port 8787 --out ./backup

App 医生端「配置 → 联网备份」里填：
    http://<笔记本局域网IP>:8787/sync

只接收元数据（配置、相册、会话、报告索引）与被主密钥包裹的相册密钥，
不接收任何影像明文。若以后需要连影像一起备份，可在此基础上加上传接口。
"""
import argparse
import base64
import json
import os
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Handler(BaseHTTPRequestHandler):
    out_dir = "./backup"

    def do_GET(self):
        if self.path.startswith("/health"):
            body = b'{"ok":true}'
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        else:
            self.send_response(404)
            self.end_headers()

    def do_POST(self):
        if not self.path.startswith("/sync"):
            self.send_response(404); self.end_headers(); return
        try:
            length = int(self.headers.get("Content-Length", 0))
            raw = self.rfile.read(length)
            packet = json.loads(raw.decode("utf-8"))

            device = packet.get("packet", {}).get("deviceID", "unknown")
            sent = packet.get("packet", {}).get("sentAt", "")
            stamp = datetime.now().strftime("%Y%m%d-%H%M%S")
            safe_device = "".join(c for c in device if c.isalnum() or c in "-_")[:40]

            folder = os.path.join(self.out_dir, safe_device)
            os.makedirs(folder, exist_ok=True)

            # Pretty-print the full packet.
            with open(os.path.join(folder, f"sync-{stamp}.json"), "w", encoding="utf-8") as f:
                json.dump(packet, f, ensure_ascii=False, indent=2)

            # Persist wrapped album keys separately (base64 -> binary).
            keys = packet.get("wrappedKeys", {})
            if keys:
                keydir = os.path.join(folder, "wrapped-keys")
                os.makedirs(keydir, exist_ok=True)
                with open(os.path.join(keydir, f"keys-{stamp}.json"), "w", encoding="utf-8") as f:
                    json.dump(keys, f, ensure_ascii=False, indent=2)
                for aid, b64 in keys.items():
                    try:
                        data = base64.b64decode(b64)
                        safe_aid = "".join(c for c in aid if c.isalnum() or c in "-_")[:60]
                        with open(os.path.join(keydir, safe_aid + ".key"), "wb") as kf:
                            kf.write(data)
                    except Exception:
                        pass

            # Append a human-readable change log.
            p = packet.get("packet", {})
            cfg = p.get("config") or {}
            albums = p.get("albums") or []
            reports = p.get("reports") or []
            with open(os.path.join(folder, "changes.log"), "a", encoding="utf-8") as log:
                log.write(
                    f"{stamp} device={device} sentAt={sent} "
                    f"configVersion={cfg.get('version')} items={len(cfg.get('items', []))} "
                    f"albums={len(albums)} reports={len(reports)} wrappedKeys={len(keys)}\n"
                )

            print(f"[OK] backup from {device}: {len(albums)} albums, {len(reports)} reports, {len(keys)} keys")
            body = b'{"ok":true,"saved":true}'
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except Exception as e:
            body = json.dumps({"ok": False, "error": str(e)}).encode()
            self.send_response(500)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    def log_message(self, fmt, *args):
        pass


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--port", type=int, default=8787)
    ap.add_argument("--out", default="./backup")
    args = ap.parse_args()
    Handler.out_dir = os.path.abspath(args.out)
    os.makedirs(Handler.out_dir, exist_ok=True)
    srv = ThreadingHTTPServer(("0.0.0.0", args.port), Handler)
    print(f"Backup receiver listening on 0.0.0.0:{args.port}/sync -> {Handler.out_dir}")
    srv.serve_forever()


if __name__ == "__main__":
    main()
