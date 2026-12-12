#!/usr/bin/env python3
"""Rekado RCM bridge.

The iPhone cannot talk to a Switch in RCM mode: iOS gives third-party apps no
host-side USB access. This tiny agent runs on a computer (or a Raspberry Pi)
that *is* wired to the console, exposes two HTTP endpoints and lets the phone
stay the payload library.

    GET  /ping    -> {"ok": true, "platform": "linux", "version": "...", "device": "..."}
    POST /inject  -> raw .bin body + X-Payload-Name header -> {"ok": bool, "log": [...]}

The actual fusée gelée handshake is delegated to a launcher you already trust,
by default `fusee-launcher.py`:

    pip install pyusb
    git clone https://github.com/nh-server/fusee-launcher   # or any fork
    python3 bridge.py --command "sudo python3 /path/to/fusee-launcher.py {file}"

Everything here is standard library only.
"""

from __future__ import annotations

import argparse
import json
import platform
import shlex
import socket
import subprocess
import sys
import tempfile
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

VERSION = "1.0.0"
MAX_PAYLOAD_BYTES = 4 * 1024 * 1024


def rcm_device() -> str | None:
    """Best effort detection of the Switch boot ROM USB device (0955:7321)."""
    try:
        result = subprocess.run(["lsusb"], capture_output=True, text=True, timeout=3)
    except (OSError, subprocess.SubprocessError):
        return None
    for line in result.stdout.splitlines():
        lowered = line.lower()
        if "0955:7321" in lowered or ("nvidia" in lowered and "rcm" in lowered):
            return line.strip()
    return None


def lan_address() -> str:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.connect(("8.8.8.8", 80))
        return sock.getsockname()[0]
    except OSError:
        return "127.0.0.1"
    finally:
        sock.close()


class BridgeHandler(BaseHTTPRequestHandler):
    server_version = f"RekadoBridge/{VERSION}"
    token: str = ""
    # NOTE: `command` is reserved by BaseHTTPRequestHandler (the request verb),
    # so the injector template must live under a different name.
    inject_command: str = "fusee-launcher.py {file}"

    # -- helpers ---------------------------------------------------------
    def log_message(self, fmt: str, *args) -> None:  # noqa: D401
        sys.stderr.write("[bridge] " + (fmt % args) + "\n")

    def _authorized(self) -> bool:
        if not self.token:
            return True
        header = self.headers.get("Authorization", "")
        return header == f"Bearer {self.token}"

    def _respond(self, status: int, payload: dict) -> None:
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    # -- routes ----------------------------------------------------------
    def do_GET(self) -> None:  # noqa: N802
        if not self._authorized():
            self._respond(401, {"ok": False, "message": "unauthorized"})
            return
        if self.path.rstrip("/") != "/ping":
            self._respond(404, {"ok": False, "message": "not found"})
            return
        self._respond(200, {
            "ok": True,
            "platform": platform.system().lower(),
            "version": VERSION,
            "device": rcm_device(),
        })

    def do_POST(self) -> None:  # noqa: N802
        if not self._authorized():
            self._respond(401, {"ok": False, "message": "unauthorized"})
            return
        if not self.path.startswith("/inject"):
            self._respond(404, {"ok": False, "message": "not found"})
            return

        length = int(self.headers.get("Content-Length") or 0)
        if length <= 0:
            self._respond(400, {"ok": False, "message": "empty payload", "log": []})
            return
        if length > MAX_PAYLOAD_BYTES:
            self._respond(413, {"ok": False, "message": "payload too large", "log": []})
            return

        payload = self.rfile.read(length)
        name = os.path.basename(self.headers.get("X-Payload-Name") or "payload.bin")
        if not name.lower().endswith(".bin"):
            name += ".bin"

        with tempfile.NamedTemporaryFile(prefix="rekado-", suffix=".bin", delete=False) as handle:
            handle.write(payload)
            path = handle.name

        log: list[str] = [f"Received {name} ({len(payload)} bytes)"]
        device = rcm_device()
        if device:
            log.append(f"RCM device: {device}")
        else:
            log.append("Warning: no RCM device detected (0955:7321).")

        command = self.inject_command.replace("{file}", shlex.quote(path))
        log.append("$ " + command)

        try:
            completed = subprocess.run(
                shlex.split(command),
                capture_output=True,
                text=True,
                timeout=120,
            )
            output = (completed.stdout or "") + (completed.stderr or "")
            log.extend(line for line in output.splitlines() if line.strip())
            ok = completed.returncode == 0
            message = "Exploit triggered!" if ok else f"launcher exited with {completed.returncode}"
        except subprocess.TimeoutExpired:
            ok = False
            message = "launcher timed out"
            log.append(message)
        except OSError as error:
            ok = False
            message = f"cannot run launcher: {error}"
            log.append(message)
        finally:
            try:
                os.unlink(path)
            except OSError:
                pass

        self._respond(200 if ok else 500, {"ok": ok, "message": message, "log": log})


def main() -> int:
    parser = argparse.ArgumentParser(description="Rekado RCM bridge")
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8420)
    parser.add_argument("--token", default=os.environ.get("REKADO_BRIDGE_TOKEN", ""))
    parser.add_argument(
        "--command",
        default=os.environ.get("REKADO_INJECT_COMMAND", "fusee-launcher.py {file}"),
        help="command that injects {file}; use {file} as the placeholder",
    )
    args = parser.parse_args()

    BridgeHandler.token = args.token
    BridgeHandler.inject_command = args.command

    server = ThreadingHTTPServer((args.host, args.port), BridgeHandler)
    address = lan_address()
    print(f"Rekado RCM bridge {VERSION} listening on http://{address}:{args.port}")
    print(f"  inject command: {args.command}")
    device = rcm_device()
    print(f"  RCM device: {device or 'not detected'}")
    print("  paste the address above into Rekado › Settings › RCM bridge")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nbye")
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
