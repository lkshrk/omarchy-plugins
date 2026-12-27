"""Usage: python3 tests/doorbell.py; runs the doorbell against a stand-in Home Assistant, with fake desktop commands."""
import asyncio, base64, hashlib, json, os, signal, struct, sys, tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCRIPT = ROOT / "plugins/doorbell/doorbell"


class Hass:
    def __init__(self):
        self.posts, self.subs, self.clients, self.tokens = [], [], [], []

    async def handle(self, r, w):
        head = (await r.readuntil(b"\r\n\r\n")).decode()
        lines = head.split("\r\n")
        headers = {k.lower(): v for k, v in (l.split(": ", 1) for l in lines[1:] if ": " in l)}
        if lines[0].startswith("POST"):
            body = json.loads(await r.readexactly(int(headers["content-length"])))
            self.posts.append((lines[0].split()[1], body, headers["authorization"]))
            w.write(b"HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\n[]")
            await w.drain(); w.close(); return
        accept = base64.b64encode(hashlib.sha1((headers["sec-websocket-key"] + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").encode()).digest()).decode()
        w.write(f"HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {accept}\r\n\r\n".encode())
        self.send(w, {"type": "auth_required"})
        try:
            self.tokens.append((await self.recv(r))["access_token"])
            if self.tokens[-1] != "secret":
                self.send(w, {"type": "auth_invalid", "message": "bad token"}); return
            self.send(w, {"type": "auth_ok"})
            self.subs.append(await self.recv(r))
            self.send(w, {"id": 1, "type": "result", "success": True})
            self.clients.append(w)
            await r.read()
        except asyncio.IncompleteReadError:
            pass

    def send(self, w, msg):
        data = json.dumps(msg).encode()
        w.write((bytes([0x81, len(data)]) if len(data) < 126 else b"\x81\x7e" + struct.pack(">H", len(data))) + data)

    async def recv(self, r):
        n = (await r.readexactly(2))[1] & 127
        if n == 126:
            n = struct.unpack(">H", await r.readexactly(2))[0]
        mask = await r.readexactly(4)
        return json.loads(bytes(b ^ mask[i % 4] for i, b in enumerate(await r.readexactly(n))))

    def ring(self, old="off", new="on"):
        state = lambda s: None if s is None else {"state": s}
        self.send(self.clients[-1], {"id": 1, "type": "event", "event": {"variables": {"trigger": {"from_state": state(old), "to_state": state(new)}}}})


async def until(what, check, seconds=10):
    for _ in range(int(seconds * 20)):
        if check():
            return
        await asyncio.sleep(0.05)
    raise AssertionError(what)


async def scenario(config, *, click="", confirm=None, env=None, args=()):
    """Returns (process, hass, calls, close) for a doorbell with this config."""
    tmp = tempfile.TemporaryDirectory()
    t = Path(tmp.name)
    hass = Hass()
    server = await asyncio.start_server(hass.handle, "127.0.0.1", 0)
    port = server.sockets[0].getsockname()[1]
    (t / "bin").mkdir()
    fakes = {"notify-send": f'case "$*" in *--print-id*) echo 7; echo "{click}" ;; *--action=open*) echo open ;; esac', "pw-play": ""}
    if confirm is not None:
        fakes["omarchy-confirm"] = f"exit {confirm}"
    for name, body in fakes.items():
        (t / "bin" / name).write_text(f'#!/bin/sh\nprintf "%s|" "{name}" "$@" >> "{t}/calls"; echo >> "{t}/calls"\n{body}\n')
        (t / "bin" / name).chmod(0o755)
    if config is not None:
        (t / "config.json").write_text(json.dumps({"server": f"http://127.0.0.1:{port}/", **config}))
    e = {k: v for k, v in os.environ.items() if not k.startswith(("HASS_", "DOORBELL_"))}
    e |= {"PATH": f"{t}/bin:/usr/bin:/bin:" + e.get("PATH", ""), "DOORBELL_CONFIG": str(t / "config.json"), "XDG_CONFIG_HOME": str(t), **(env or {})}
    proc = await asyncio.create_subprocess_exec(str(SCRIPT), *args, env=e, stderr=asyncio.subprocess.PIPE)
    calls = lambda: (t / "calls").read_text().splitlines() if (t / "calls").exists() else []

    async def close():
        if proc.returncode is None:
            proc.terminate()
        err = (await proc.communicate())[1].decode()
        server.close(); tmp.cleanup()
        return err

    return proc, hass, calls, close


TOKEN = {"token_command": ["echo", "secret"]}
BELL = {"doorbell": "binary_sensor.ring", **TOKEN}
OPEN = {"open": {"action": "lock.open", "entity": "lock.front"}}


async def test_ring_and_open():
    _, hass, calls, close = await scenario({**BELL, **OPEN, "name": "A & B", "output": "music", "texts": {"open": "Öffnen"}}, click="default", confirm=0)
    try:
        await until("connects", lambda: hass.clients)
        assert hass.subs[0]["trigger"] == {"trigger": "state", "entity_id": "binary_sensor.ring", "from": "off", "to": "on"}
        hass.ring()
        await until("opens the door", lambda: hass.posts)
        assert hass.posts == [("/api/services/lock/open", {"entity_id": "lock.front"}, "Bearer secret")], hass.posts
        await until("says so", lambda: any("Opening the door" in c for c in calls()))
        assert any("A &amp; B · " in c and "--action=default=Öffnen" in c for c in calls()), calls()
        assert any(c.startswith("pw-play|--target|music|") and "chime.wav" in c for c in calls()), calls()
        hass.ring()
        await until("counts rings", lambda: any("Rang 2 times" in c and "--replace-id=7" in c for c in calls()))
    finally:
        await close()


async def test_declined():
    _, hass, calls, close = await scenario({**BELL, **OPEN}, click="default", confirm=1)
    try:
        await until("connects", lambda: hass.clients)
        hass.ring()
        await until("asks", lambda: any(c.startswith("omarchy-confirm") for c in calls()))
        await asyncio.sleep(0.5)
        assert not hass.posts, "opens the door although the question was declined"
    finally:
        await close()


async def test_dialog_not_shown():
    _, hass, calls, close = await scenario({**BELL, **OPEN}, click="default", confirm=3)
    try:
        await until("connects", lambda: hass.clients)
        hass.ring()
        await until("asks in a notification and opens", lambda: hass.posts)
        assert any("--action=cancel=" in c for c in calls()), calls()
    finally:
        await close()


async def test_ends_with_uv():
    """Quickshell kills only uv, the parent of the doorbell, and does so without warning."""
    with tempfile.TemporaryDirectory() as tmp:
        config = Path(tmp) / "config.json"
        config.write_text(json.dumps({"server": "http://127.0.0.1:9", **BELL}))
        env = {**os.environ, "DOORBELL_CONFIG": str(config), "XDG_CONFIG_HOME": tmp}
        uv = await asyncio.create_subprocess_exec(str(SCRIPT), env=env, stderr=asyncio.subprocess.DEVNULL)
        children = lambda: [int(p) for t in Path(f"/proc/{uv.pid}/task").glob("*/children") for p in t.read_text().split()]
        await until("starts below uv", children)
        await asyncio.sleep(2)
        child = children()[0]
        uv.kill()
        await uv.wait()
        try:
            await until("ends with uv", lambda: not Path(f"/proc/{child}").exists())
        except AssertionError:
            os.kill(child, signal.SIGTERM)
            raise


async def test_without_opener():
    _, hass, calls, close = await scenario(BELL, click="default", confirm=0)
    try:
        await until("connects", lambda: hass.clients)
        hass.ring()
        await until("notifies", lambda: any(c.startswith("notify-send") for c in calls()))
        await asyncio.sleep(0.5)
        assert not hass.posts and not any("--action" in c or c.startswith("omarchy-confirm") for c in calls()), calls()
    finally:
        await close()


async def test_event_entity():
    _, hass, calls, close = await scenario({**BELL, "doorbell": "event.ring"}, env={"HASS_TOKEN": "secret"})
    try:
        await until("connects", lambda: hass.clients)
        assert "from" not in hass.subs[0]["trigger"]
        for old, new in (("unavailable", "t1"), ("t1", "unavailable"), ("t1", "t1"), (None, "t1")):
            hass.ring(old, new)
        await asyncio.sleep(0.5)
        assert not calls(), "a reconnecting doorbell counts as a ring"
        hass.ring("t1", "t2")
        await until("rings", calls)
    finally:
        await close()


async def test_settings():
    for config, want in (
        (None, 'set "server" and "doorbell"'), ({"doorbell": "binary_sensor.ring"}, "token_command"),
        ({**BELL, "dorbell": 1}, "unknown settings"), ({**BELL, "texts": {"opne": ""}}, "texts.opne"), ({**BELL, "open": {"action": "lock"}}, '"open" needs'),
    ):
        proc, _, _, close = await scenario(config)
        await asyncio.wait_for(proc.wait(), 10)
        err = await close()
        assert proc.returncode == 2 and want in err, (config, proc.returncode, err)
    _, hass, _, close = await scenario({**BELL, "token_command": ["echo", "old-token"]})
    await until("tries to log in", lambda: hass.tokens)
    await asyncio.sleep(0.3)
    err = await close()
    assert "auth failed: bad token" in err and "old-token" not in err, err


async def main():
    await asyncio.gather(test_ring_and_open(), test_declined(), test_dialog_not_shown(), test_ends_with_uv(), test_without_opener(), test_event_entity(), test_settings())
    print("doorbell works")

asyncio.run(main())
