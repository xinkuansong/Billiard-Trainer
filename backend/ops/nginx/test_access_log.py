"""Exercise the two fragments with a private, foreground, loopback-only nginx."""
import http.client
import json
from pathlib import Path
import socket
import subprocess
import sys
import tempfile
import time

HERE = Path(__file__).resolve().parent
CASES = [
    ("GET", "/health", "health"),
    ("POST", "/auth/login-apple", "auth"),
    ("GET", "/user/avatar?v=PRIVATE", "avatar"),
    ("PUT", "/user/profile", "account"),
    ("DELETE", "/training-sessions/by-client/PRIVATE?token=PRIVATE", "training"),
    ("GET", "/angle-tests?after=PRIVATE", "angles"),
    ("GET", "/custom-formations/PRIVATE", "formations"),
    ("GET", "/drills?name=PRIVATE", "drills"),
    ("PRIVATE", "/unlisted/PRIVATE", "other"),
]


def verify(binary):
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        (root / "logs").mkdir()
        log = root / "events.log"
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        server = (HERE / "api-privacy-server.conf").read_text().replace(
            "/var/log/nginx/cuephys-api-access.log", "events.log")
        config = root / "nginx.conf"
        config.write_text(f"""
daemon off;
master_process off;
events {{}}
http {{
    include "{HERE}/api-privacy-http.conf";
    server {{
        listen 127.0.0.1:{port};
        {server}
        location / {{ return 204; }}
    }}
}}
""")
        args = [binary, "-p", tmp + "/", "-c", str(config)]
        subprocess.run(args + ["-t"], check=True)
        process = subprocess.Popen(args)
        try:
            for method, path, _ in CASES:
                for attempt in range(100):
                    conn = http.client.HTTPConnection("127.0.0.1", port, timeout=2)
                    try:
                        conn.request(method, path, body=b"PRIVATE", headers={
                            "User-Agent": "PRIVATE", "Referer": "https://example.invalid/PRIVATE",
                            "Authorization": "Bearer PRIVATE", "Cookie": "id=PRIVATE"})
                        response = conn.getresponse()
                        if response.status != 204:
                            raise RuntimeError(response.status)
                        response.read()
                        break
                    except ConnectionRefusedError:
                        if process.poll() is not None or attempt == 99:
                            raise
                        time.sleep(0.02)
                    finally:
                        conn.close()
        finally:
            process.terminate()
            process.wait(timeout=5)
        raw = log.read_text()
        if "PRIVATE" in raw or "127.0.0.1" in raw or len(raw.splitlines()) != len(CASES):
            raise RuntimeError("Sensitive fields or wrong record count")
        for line, (method, _, route) in zip(raw.splitlines(), CASES):
            item = json.loads(line)
            if (set(item) != {"time", "method", "route", "status", "seconds"}
                    or item["status"] != 204 or item["route"] != route
                    or item["method"] != ("OTHER" if method == "PRIVATE" else method)):
                raise RuntimeError("Log format or label mismatch")
        print(f"PASS {len(CASES)} requests, five allowlisted fields and constant labels")


if __name__ == "__main__":
    verify(sys.argv[1] if len(sys.argv) > 1 else "nginx")
