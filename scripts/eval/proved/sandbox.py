#!/usr/bin/env python3
"""The two sandboxes of the proved-arm eval (README.md): one for a model's session, one for what a model wrote.

A session sees the opencode binary, one writable directory (/work, its home too) and the key in its environment. It has no
network of its own: 127.0.0.1:3128 inside goes through a socket file to a proxy out here that opens connections to HOSTS alone.
A program that a model wrote, and the compiler that reads it, see their directory and the toolchain, no network and no key.
"""
import os
import select
import socket
import subprocess
import threading
import urllib.parse
from pathlib import Path

HOSTS = {"opencode.ai", "models.dev"}
SYSTEM = [p for p in ("/usr", "/lib", "/lib64", "/bin", "/nix/store") if os.path.exists(p)]
INSIDE = """
import os,socket,subprocess,sys,threading
def pipe(a,b):
    try:
        while (d:=a.recv(65536)): b.sendall(d)
    except OSError: pass
    try: b.shutdown(socket.SHUT_WR)
    except OSError: pass
def serve(c):
    u=socket.socket(socket.AF_UNIX); u.connect("/proxy.sock")
    threading.Thread(target=pipe,args=(c,u),daemon=True).start(); pipe(u,c)
s=socket.socket(); s.setsockopt(socket.SOL_SOCKET,socket.SO_REUSEADDR,1); s.bind(("127.0.0.1",3128)); s.listen(64)
def loop():
    while True:
        c,_=s.accept(); threading.Thread(target=serve,args=(c,),daemon=True).start()
threading.Thread(target=loop,daemon=True).start()
sys.exit(subprocess.run(sys.argv[1:]).returncode)
"""


def _pipe(a, b):
    while True:
        ready, _, _ = select.select([a, b], [], [], 900)
        if not ready:
            return
        for s in ready:
            data = s.recv(65536)
            if not data:
                return
            (b if s is a else a).sendall(data)


def _serve(client):
    with client:
        head = b""
        while b"\r\n\r\n" not in head and len(head) < 65536:
            part = client.recv(4096)
            if not part:
                return
            head += part
        words = head.split(b"\r\n")[0].decode("latin1").split()
        host, _, port = (words[1] if len(words) > 1 else "").rpartition(":")
        if words[:1] != ["CONNECT"] or host not in HOSTS or port != "443":
            client.sendall(b"HTTP/1.1 403 Forbidden\r\nContent-Length: 0\r\n\r\n")
            return
        via = os.environ.get("https_proxy") or os.environ.get("HTTPS_PROXY")
        try:
            if via:  # the machine's own way out
                p = urllib.parse.urlsplit(via)
                up = socket.create_connection((p.hostname, p.port), 30)
                up.sendall(f"CONNECT {host}:443 HTTP/1.1\r\nHost: {host}:443\r\n\r\n".encode())
                answer = b""
                while b"\r\n\r\n" not in answer:
                    part = up.recv(1)
                    if not part:
                        return
                    answer += part
                if b" 200" not in answer.split(b"\r\n")[0]:
                    return
            else:
                up = socket.create_connection((host, 443), 30)
        except OSError:
            return
        with up:
            up.settimeout(None)
            client.sendall(b"HTTP/1.1 200 OK\r\n\r\n")
            try:
                _pipe(client, up)
            except OSError:
                pass


def start_proxy(path):
    Path(path).unlink(missing_ok=True)
    s = socket.socket(socket.AF_UNIX)
    s.bind(str(path))
    s.listen(64)

    def loop():
        while True:
            c, _ = s.accept()
            threading.Thread(target=_serve, args=(c,), daemon=True).start()
    threading.Thread(target=loop, daemon=True).start()


def _base(work, args):
    cmd = ["bwrap", "--unshare-all", "--die-with-parent", "--new-session", "--hostname", "box", "--proc", "/proc", "--dev", "/dev", "--tmpfs", "/tmp"]
    for p in SYSTEM:
        cmd += ["--ro-bind", p, p]
    for f in ("/etc/ssl", "/etc/static", "/etc/ld.so.cache"):
        if os.path.exists(f):
            cmd += ["--ro-bind", f, f]
    return cmd + ["--bind", str(work), "/work", "--chdir", "/work", *args]


def limited(cmd, memory_gb, cpu_s):
    return ["prlimit", f"--as={memory_gb << 30}", f"--cpu={cpu_s}", "--core=0", *cmd] if memory_gb else ["prlimit", f"--cpu={cpu_s}", "--core=0", *cmd]


def session(work, proxy, opencode, key, args, timeout):
    """opencode with `args` in a sandbox whose only writable place is `work`. The key is in the environment and on no command line."""
    env = {"PATH": "/usr/bin:/bin:" + os.path.dirname(os.path.realpath(_python())), "HOME": "/work", "OPENCODE_API_KEY": key, "LANG": "C.UTF-8", "TERM": "dumb",
           "HTTPS_PROXY": "http://127.0.0.1:3128", "HTTP_PROXY": "http://127.0.0.1:3128", "SSL_CERT_FILE": "/certs.pem"}
    cmd = _base(work, ["--ro-bind", str(proxy), "/proxy.sock", "--ro-bind", str(opencode), "/opencode", "--ro-bind", _certs(), "/certs.pem"])
    cmd += [os.path.realpath(_python()), "-I", "-c", INSIDE, "/opencode", *args]
    return subprocess.run(limited(cmd, 0, 900), env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=timeout)


def program(work, toolchain, args, timeout, memory_gb=12):
    """The compiler or a compiled program in a sandbox without a network. `toolchain` is the release's directory."""
    path = ":".join(dict.fromkeys(os.path.dirname(p) for p in map(_which, ("clang", "gcc", "ld", "sh")) if p))
    env = {"PATH": "/yo/bin:" + path + ":/usr/bin:/bin", "HOME": "/work", "LANG": "C.UTF-8"}
    env.update({k: v for k, v in os.environ.items() if k.startswith("NIX_")})  # where a nix shell keeps the linker's search paths
    return subprocess.run(limited(_base(work, ["--ro-bind", str(toolchain), "/yo"]) + args, memory_gb, timeout), env=env,
                          stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace", timeout=timeout)


def _which(name):
    import shutil
    return shutil.which(name)


def _python():
    import sys
    return sys.executable


def _certs():
    for p in (os.environ.get("SSL_CERT_FILE"), "/etc/ssl/certs/ca-certificates.crt", "/etc/ssl/certs/ca-bundle.crt"):
        if p and os.path.exists(p):
            return os.path.realpath(p)
    raise SystemExit("no certificate file")
