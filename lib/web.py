#!/usr/bin/env python3
"""snitchd M5 local web dashboard server (Python 3 stdlib only)."""

import argparse
import csv
import hmac
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
import os
from pathlib import Path
import pwd
import secrets
import select
import signal
import subprocess
import sys
import threading
import time
from urllib.parse import parse_qs, urlparse
import webbrowser

LIB_DIR = Path(__file__).resolve().parent
DEFAULT_ROOT = Path(os.environ.get("SNITCHD_ROOT") or LIB_DIR.parent).resolve()

CONFIG_KEYS = [
    "SAMPLE_INTERVAL_MIN",
    "MEM_AVAIL_MIN_PCT",
    "SWAP_USED_MAX_PCT",
    "CPU_MAX_PCT",
    "PROC_RSS_MAX_MB",
    "ALERT_COOLDOWN_MIN",
    "DAILY_REPORT_HOUR",
    "TELEGRAM_ENABLED",
    "TELEGRAM_BOT_TOKEN",
    "TELEGRAM_CHAT_ID",
    "EMAIL_ENABLED",
    "EMAIL_TO",
]

# Settings metadata/defaults matching config/snitchd.conf.example
SETTING_DEFAULTS = {
    "SAMPLE_INTERVAL_MIN": "5",
    "MEM_AVAIL_MIN_PCT": "10",
    "SWAP_USED_MAX_PCT": "50",
    "CPU_MAX_PCT": "90",
    "PROC_RSS_MAX_MB": "2048",
    "ALERT_COOLDOWN_MIN": "60",
    "DAILY_REPORT_HOUR": "21",
    "TELEGRAM_ENABLED": "1",
    "TELEGRAM_BOT_TOKEN": "",
    "TELEGRAM_CHAT_ID": "",
    "EMAIL_ENABLED": "0",
    "EMAIL_TO": "",
}


def get_state_dir() -> Path:
    return Path(
        os.environ.get("SNITCHD_STATE")
        or os.path.join(os.path.expanduser("~"), ".local", "state", "snitchd")
    )


def get_snitchd_bin(root: Path) -> Path:
    env_bin = os.environ.get("SNITCHD_BIN")
    if env_bin:
        return Path(env_bin)
    return root / "bin" / "snitchd"


def resolve_uid_names() -> dict[str, str]:
    names: dict[str, str] = {}
    try:
        for entry in pwd.getpwall():
            names[str(entry.pw_uid)] = entry.pw_name
    except Exception:
        pass
    return names


def parse_kv(text: str) -> dict[str, str]:
    out: dict[str, str] = {}
    for line in text.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            out[k.strip()] = v.strip()
    return out


SNAPSHOT_SECTIONS = {
    "HOST", "UPTIME", "KERNEL", "MEM", "USAGE", "LOAD", "COUNTS",
    "MTOP", "CTOP", "ZOMBIES", "ORPHANS", "PLIST", "ALERT",
}


def parse_snapshot(raw: str) -> dict:
    sections: dict[str, list[str]] = {}
    cur = None
    for line in raw.splitlines():
        if line.startswith("__") and line.endswith("__") and line[2:-2] in SNAPSHOT_SECTIONS:
            cur = line[2:-2]
            sections.setdefault(cur, [])
        elif cur is not None:
            sections[cur].append(line)

    def sec_text(name: str) -> str:
        return "\n".join(sections.get(name, [])).strip()

    mem = parse_kv(sec_text("MEM"))
    usage = parse_kv(sec_text("USAGE"))
    load = parse_kv(sec_text("LOAD"))
    counts = parse_kv(sec_text("COUNTS"))
    uid_map = resolve_uid_names()

    plist_uid: dict[str, str] = {}
    procs = []
    for row in sections.get("PLIST", []):
        if not row:
            continue
        parts = row.split("\t", 5)
        if len(parts) < 6:
            continue
        pid, ppid, state, uid, tty_nr, comm = parts
        plist_uid[pid] = uid
        procs.append(
            {
                "pid": pid,
                "ppid": ppid,
                "state": state,
                "uid": uid,
                "user": uid_map.get(uid, uid),
                "tty_nr": tty_nr,
                "comm": comm,
            }
        )

    top_mem = []
    for row in sections.get("MTOP", []):
        if not row:
            continue
        parts = row.split("\t", 2)
        if len(parts) < 3:
            continue
        pid, rss_kb, comm = parts
        uid = plist_uid.get(pid, "-")
        top_mem.append(
            {
                "pid": pid,
                "rss_kb": int(rss_kb) if rss_kb.isdigit() else 0,
                "comm": comm,
                "user": uid_map.get(uid, uid),
            }
        )

    top_cpu = []
    for row in sections.get("CTOP", []):
        if not row:
            continue
        parts = row.split("\t", 2)
        if len(parts) < 3:
            continue
        pid, cpu_pct, comm = parts
        uid = plist_uid.get(pid, "-")
        top_cpu.append(
            {
                "pid": pid,
                "cpu_pct": cpu_pct,
                "comm": comm,
                "user": uid_map.get(uid, uid),
            }
        )

    zombies = []
    for row in sections.get("ZOMBIES", []):
        if not row:
            continue
        parts = row.split("\t", 3)
        if len(parts) < 4:
            continue
        zombies.append(
            {
                "pid": parts[0],
                "ppid": parts[1],
                "comm": parts[2],
                "parent_comm": parts[3],
            }
        )

    orphans = []
    for row in sections.get("ORPHANS", []):
        if not row:
            continue
        parts = row.split("\t", 2)
        if len(parts) < 3:
            continue
        orphans.append({"pid": parts[0], "ppid": parts[1], "comm": parts[2]})

    return {
        "host": sec_text("HOST") or "unknown",
        "uptime": sec_text("UPTIME") or "unknown",
        "kernel": sec_text("KERNEL") or "unknown",
        "mem": mem,
        "usage": usage,
        "load": load,
        "counts": counts,
        "top_mem": top_mem,
        "top_cpu": top_cpu,
        "zombies": zombies,
        "orphans": orphans,
        "procs": procs,
        "alert": sec_text("ALERT") or "none",
    }


def read_csv_tail(path: Path, limit: int, reverse: bool = False) -> list[dict[str, str]]:
    if not path.is_file():
        return []
    try:
        with path.open("r", encoding="utf-8", errors="replace", newline="") as fh:
            reader = csv.DictReader(fh)
            rows = [dict(r) for r in reader]
    except OSError:
        return []
    rows = rows[-limit:]
    if reverse:
        rows.reverse()
    return rows


def read_until_prompt(proc: subprocess.Popen, marker: bytes, timeout: float) -> tuple[str, bool]:
    """Read stdout from proc until marker appears or EOF or timeout."""
    fd = proc.stdout.fileno()
    buf = bytearray()
    deadline = time.monotonic() + timeout
    while True:
        if marker in buf:
            return buf.decode("utf-8", errors="replace"), True
        rem = deadline - time.monotonic()
        if rem <= 0:
            break
        rlist, _, _ = select.select([fd], [], [], rem)
        if not rlist:
            break
        chunk = os.read(fd, 4096)
        if not chunk:
            break
        buf.extend(chunk)
    return buf.decode("utf-8", errors="replace"), (marker in buf)


class DashboardState:
    def __init__(self, root: Path, key: str, sample_secs: float = 0.4) -> None:
        self.root = root
        self.lib_dir = LIB_DIR
        self.snitchd_bin = get_snitchd_bin(root)
        self.key = key
        self.sample_secs = sample_secs
        self.port = 0
        self.html_path = self.lib_dir / "web.html"
        self._kill_lock = threading.Lock()
        self._pending_kills: dict[str, tuple[subprocess.Popen, float]] = {}

    def cleanup_pending_kills(self, force_all: bool = False) -> None:
        now = time.monotonic()
        with self._kill_lock:
            expired = [
                kid
                for kid, (_, ts) in self._pending_kills.items()
                if force_all or (now - ts > 60.0)
            ]
            for kid in expired:
                proc, _ = self._pending_kills.pop(kid)
                try:
                    if proc.poll() is None:
                        if proc.stdin:
                            proc.stdin.write(b"n\n")
                            proc.stdin.flush()
                            proc.stdin.close()
                        proc.wait(timeout=2)
                except Exception:
                    try:
                        proc.terminate()
                    except Exception:
                        pass

    def run_cmd(self, args: list[str], stdin_text: str | None = None, timeout: float = 15.0) -> tuple[int, str]:
        try:
            res = subprocess.run(
                args,
                input=stdin_text,
                capture_output=True,
                text=True,
                timeout=timeout,
                check=False,
            )
            out = (res.stdout or "") + (res.stderr or "")
            return res.returncode, out.strip()
        except FileNotFoundError as exc:
            return 127, f"command not found: {exc.filename}"
        except subprocess.TimeoutExpired:
            return 124, "command timed out"

    def get_live(self) -> dict:
        rc, out = self.run_cmd(
            ["bash", str(self.lib_dir / "dash.sh"), "--snapshot", str(self.sample_secs)],
            timeout=10.0,
        )
        if rc != 0:
            return {"ok": False, "error": out or "snapshot failed"}
        data = parse_snapshot(out)
        data["ok"] = True
        data["cron_active"] = self.is_cron_active()
        return data

    def get_history(self) -> dict:
        sdir = get_state_dir()
        return {
            "ok": True,
            "state_dir": str(sdir),
            "memory": read_csv_tail(sdir / "memory.csv", 120),
            "cpu": read_csv_tail(sdir / "cpu.csv", 120),
            "procs": read_csv_tail(sdir / "procs.csv", 120),
            "events": read_csv_tail(sdir / "events.csv", 50, reverse=True),
        }

    def get_tree(self, pid: str = "") -> dict:
        args = [str(self.snitchd_bin), "tree"]
        if pid:
            if not pid.isdigit():
                return {"ok": False, "error": "PID must be a number"}
            args.append(pid)
        rc, out = self.run_cmd(args, timeout=10.0)
        return {"ok": rc == 0, "tree": out, "error": out if rc != 0 else ""}

    def get_settings(self) -> dict:
        rc, out = self.run_cmd([str(self.snitchd_bin), "config", "get"], timeout=5.0)
        settings: dict[str, str] = {}
        token_set = False
        supported = rc == 0

        if supported:
            parsed = parse_kv(out)
            for k in CONFIG_KEYS:
                if k == "TELEGRAM_BOT_TOKEN":
                    val = parsed.get(k, "")
                    # Never pass the token string to the browser.
                    token_set = val.lower() not in ("", "not set", "unset", "none", "0", "false")
                else:
                    settings[k] = parsed.get(k, SETTING_DEFAULTS[k])
        else:
            for k in CONFIG_KEYS:
                if k != "TELEGRAM_BOT_TOKEN":
                    settings[k] = SETTING_DEFAULTS[k]

        return {
            "ok": True,
            "supported": supported,
            "message": "" if supported else "snitchd config get/set is not available yet (pending M4 update).",
            "settings": settings,
            "token_set": token_set,
        }

    def set_setting(self, key: str, value: str) -> tuple[int, dict]:
        if key not in CONFIG_KEYS:
            return HTTPStatus.BAD_REQUEST, {"ok": False, "error": f"unknown setting key: {key}"}
        if "\n" in value or "\r" in value or "\x00" in value:
            return HTTPStatus.BAD_REQUEST, {"ok": False, "error": "setting value cannot contain newlines"}
        rc, out = self.run_cmd([str(self.snitchd_bin), "config", "set", key], stdin_text=value + "\n", timeout=5.0)
        if rc != 0:
            err = out or f"snitchd config set {key} failed"
            return HTTPStatus.BAD_REQUEST, {"ok": False, "error": err}
        return HTTPStatus.OK, {"ok": True, "message": out or f"{key} updated"}

    def is_cron_active(self) -> bool:
        rc, out = self.run_cmd(["crontab", "-l"], timeout=5.0)
        if rc != 0:
            return False
        return "# snitchd-sample" in out

    def start_kill(self, pid: str) -> tuple[int, dict]:
        if not pid.isdigit():
            return HTTPStatus.BAD_REQUEST, {"ok": False, "error": "PID must be a positive integer"}
        self.cleanup_pending_kills()
        try:
            proc = subprocess.Popen(
                [str(self.snitchd_bin), "kill", pid],
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                bufsize=0,
            )
        except OSError as exc:
            return HTTPStatus.INTERNAL_SERVER_ERROR, {"ok": False, "error": str(exc)}

        out1, got_term = read_until_prompt(proc, b"[y/N] ", 3.0)
        if not got_term:
            rc = proc.wait(timeout=2)
            return (HTTPStatus.BAD_REQUEST if rc != 0 else HTTPStatus.OK), {
                "ok": rc == 0,
                "status": "refused" if rc != 0 else "terminated",
                "message": out1.strip(),
            }

        try:
            assert proc.stdin is not None
            proc.stdin.write(b"y\n")
            proc.stdin.flush()
        except OSError as exc:
            proc.terminate()
            return HTTPStatus.INTERNAL_SERVER_ERROR, {"ok": False, "error": str(exc)}

        out2, got_sigkill = read_until_prompt(proc, b"Send SIGKILL? [y/N] ", 7.5)
        full_out = (out1 + out2).strip()
        if got_sigkill:
            kid = secrets.token_urlsafe(16)
            with self._kill_lock:
                self._pending_kills[kid] = (proc, time.monotonic())
            return HTTPStatus.OK, {
                "ok": True,
                "status": "needs_sigkill",
                "kill_id": kid,
                "message": full_out,
            }

        rc = proc.wait(timeout=2)
        return (HTTPStatus.OK if rc == 0 else HTTPStatus.BAD_REQUEST), {
            "ok": rc == 0,
            "status": "terminated" if rc == 0 else "error",
            "message": full_out,
        }

    def confirm_sigkill(self, kill_id: str, confirm: bool) -> tuple[int, dict]:
        with self._kill_lock:
            item = self._pending_kills.pop(kill_id, None)
        if item is None:
            return HTTPStatus.NOT_FOUND, {"ok": False, "error": "pending kill session not found or expired"}
        proc, _ = item
        try:
            assert proc.stdin is not None
            proc.stdin.write(b"y\n" if confirm else b"n\n")
            proc.stdin.flush()
            proc.stdin.close()
        except OSError:
            pass
        rest, _ = read_until_prompt(proc, b"__NEVER__", 5.0)
        rc = proc.wait(timeout=2)
        return HTTPStatus.OK, {
            "ok": rc == 0,
            "status": "killed" if (confirm and rc == 0) else "declined",
            "message": rest.strip(),
        }


def make_handler(state: DashboardState):
    class Handler(BaseHTTPRequestHandler):
        server_version = "snitchd-web/2.0"

        def log_message(self, format: str, *args) -> None:
            return

        def _send_json(self, status: int, payload: dict) -> None:
            body = json.dumps(payload).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.end_headers()
            self.wfile.write(body)

        def _send_html(self, status: int, content: bytes) -> None:
            self.send_response(status)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(content)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header(
                "Content-Security-Policy",
                "default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; img-src 'self' data:",
            )
            self.end_headers()
            self.wfile.write(content)

        def _authorize(self) -> tuple[bool, str, dict[str, list[str]]]:
            parsed = urlparse(self.path)
            qs = parse_qs(parsed.query)
            host_hdr = (self.headers.get("Host") or "").strip().lower()
            allowed_hosts = {f"127.0.0.1:{state.port}", f"localhost:{state.port}"}
            if host_hdr not in allowed_hosts:
                self._send_json(HTTPStatus.FORBIDDEN, {"ok": False, "error": "forbidden host"})
                return False, parsed.path, qs

            req_key = self.headers.get("X-Snitchd-Key") or (qs.get("key", [""])[0])
            if not req_key or not hmac.compare_digest(req_key, state.key):
                self._send_json(HTTPStatus.FORBIDDEN, {"ok": False, "error": "missing or invalid key"})
                return False, parsed.path, qs
            return True, parsed.path, qs

        def _read_json_body(self) -> dict | None:
            try:
                length = int(self.headers.get("Content-Length") or "0")
            except ValueError:
                return None
            if length <= 0 or length > 65536:
                return {}
            raw = self.rfile.read(length)
            try:
                data = json.loads(raw.decode("utf-8"))
                return data if isinstance(data, dict) else None
            except Exception:
                return None

        def do_GET(self) -> None:
            ok, path, qs = self._authorize()
            if not ok:
                return

            if path == "/" or path == "/index.html":
                try:
                    content = state.html_path.read_bytes()
                except OSError:
                    self._send_json(HTTPStatus.INTERNAL_SERVER_ERROR, {"ok": False, "error": "web.html missing"})
                    return
                self._send_html(HTTPStatus.OK, content)
            elif path == "/api/live":
                self._send_json(HTTPStatus.OK, state.get_live())
            elif path == "/api/history":
                self._send_json(HTTPStatus.OK, state.get_history())
            elif path == "/api/tree":
                pid = (qs.get("pid", [""])[0]).strip()
                self._send_json(HTTPStatus.OK, state.get_tree(pid))
            elif path == "/api/settings":
                self._send_json(HTTPStatus.OK, state.get_settings())
            elif path == "/api/control":
                self._send_json(HTTPStatus.OK, {"ok": True, "cron_active": state.is_cron_active()})
            else:
                self._send_json(HTTPStatus.NOT_FOUND, {"ok": False, "error": "not found"})

        def do_POST(self) -> None:
            ok, path, _ = self._authorize()
            if not ok:
                return
            body = self._read_json_body()
            if body is None:
                self._send_json(HTTPStatus.BAD_REQUEST, {"ok": False, "error": "invalid JSON body"})
                return

            if path == "/api/settings":
                key = str(body.get("key", "")).strip()
                value = str(body.get("value", ""))
                code, payload = state.set_setting(key, value)
                self._send_json(code, payload)
            elif path == "/api/kill":
                pid = str(body.get("pid", "")).strip()
                code, payload = state.start_kill(pid)
                self._send_json(code, payload)
            elif path == "/api/kill/confirm":
                kill_id = str(body.get("kill_id", "")).strip()
                confirm = bool(body.get("confirm", False))
                code, payload = state.confirm_sigkill(kill_id, confirm)
                self._send_json(code, payload)
            elif path == "/api/control/test-alert":
                rc, out = state.run_cmd([str(state.snitchd_bin), "test-alert"], timeout=15.0)
                self._send_json(HTTPStatus.OK if rc == 0 else HTTPStatus.BAD_REQUEST, {"ok": rc == 0, "message": out})
            elif path == "/api/control/report":
                dry = bool(body.get("dry_run", True))
                args = [str(state.snitchd_bin), "report"]
                if dry:
                    args.append("--dry-run")
                rc, out = state.run_cmd(args, timeout=15.0)
                self._send_json(HTTPStatus.OK if rc == 0 else HTTPStatus.BAD_REQUEST, {"ok": rc == 0, "message": out})
            elif path == "/api/control/cron":
                enable = bool(body.get("enable", True))
                cmd = "install" if enable else "uninstall"
                rc, out = state.run_cmd([str(state.snitchd_bin), cmd], timeout=10.0)
                self._send_json(
                    HTTPStatus.OK if rc == 0 else HTTPStatus.BAD_REQUEST,
                    {"ok": rc == 0, "message": out, "cron_active": state.is_cron_active()},
                )
            else:
                self._send_json(HTTPStatus.NOT_FOUND, {"ok": False, "error": "not found"})

    return Handler


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="snitchd local web dashboard")
    parser.add_argument("--port", type=int, default=int(os.environ.get("SNITCHD_WEB_PORT", "0")))
    parser.add_argument("--no-browser", action="store_true")
    parser.add_argument("--secs", type=float, default=float(os.environ.get("SNITCHD_WEB_SECS", "0.4")))
    args = parser.parse_args(argv)

    key = secrets.token_urlsafe(24)
    state = DashboardState(DEFAULT_ROOT, key=key, sample_secs=args.secs)
    httpd = ThreadingHTTPServer(("127.0.0.1", args.port), make_handler(state))
    state.port = httpd.server_address[1]
    url = f"http://127.0.0.1:{state.port}/?key={key}"

    stop_event = threading.Event()

    def _handle_sig(_signum, _frame) -> None:
        stop_event.set()
        threading.Thread(target=httpd.shutdown, daemon=True).start()

    signal.signal(signal.SIGINT, _handle_sig)
    signal.signal(signal.SIGTERM, _handle_sig)

    print(f"snitchd web dashboard: {url}", flush=True)
    if not args.no_browser and os.environ.get("SNITCHD_WEB_NO_BROWSER", "0") != "1":
        threading.Thread(target=webbrowser.open, args=(url,), daemon=True).start()

    try:
        httpd.serve_forever()
    finally:
        state.cleanup_pending_kills(force_all=True)
        httpd.server_close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
