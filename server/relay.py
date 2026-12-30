#!/usr/bin/env python3
"""Lobby and packet relay for Badimcan online rooms.

    pip install websockets
    PORT=8765 REGION=eu python server/relay.py

Clients talk JSON for lobby actions and binary frames for game packets:
int32 peer id | uint8 transfer mode | uint8 channel | payload.
The room creator is peer 1 and simulates the game; the relay only lets other peers talk to it,
and stamps the real sender id on every frame.
"""
import asyncio, hmac, json, logging, os, secrets, struct, time

from websockets.asyncio.server import serve
from websockets.exceptions import ConnectionClosed

ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
SIZES = (4, 8, 12, 16)
MAX_FRAME = 256 * 1024
MAX_ROOMS = int(os.environ.get("MAX_ROOMS", "200"))
REGION = os.environ.get("REGION", "local")

rooms: dict = {}      # code -> Room
online: dict = {}     # player id -> Client


class Room:
    def __init__(self, code, host, name, size, private, password, mode):
        self.code, self.name, self.size, self.private = code, name, size, private
        self.password, self.mode = password, mode
        self.peers = {1: host}
        self.next_id = 2

    def card(self):
        return {"code": self.code, "name": self.name, "count": len(self.peers), "max": self.size,
                "locked": bool(self.password), "mode": self.mode, "region": REGION}


class Client:
    def __init__(self, ws):
        self.ws, self.pid, self.name, self.room, self.peer = ws, "", "?", None, 0
        self.window, self.count = 0.0, 0

    async def send(self, msg):
        try:
            await self.ws.send(json.dumps(msg) if isinstance(msg, dict) else msg)
        except ConnectionClosed:
            pass


def clean(value, limit):
    return "".join(c for c in str(value) if ord(c) >= 32).strip()[:limit]


async def leave(client):
    room = client.room
    if room is None:
        return
    client.room = None
    room.peers.pop(client.peer, None)
    if client.peer == 1:      # host gone: the match is over
        rooms.pop(room.code, None)
        for other in list(room.peers.values()):
            other.room = None
            await other.send({"t": "closed"})
    elif 1 in room.peers:
        await room.peers[1].send({"t": "peer_out", "peer": client.peer})


async def control(client, m):
    t = m.get("t")
    if t == "hello":
        client.pid, client.name = clean(m.get("id"), 32), clean(m.get("name"), 20)
        if client.pid:
            online[client.pid] = client
        await client.send({"t": "welcome", "region": REGION})
    elif not client.pid:
        await client.send({"t": "error", "reason": "Yararsız oyunçu"})
    elif t == "ping":
        await client.send({"t": "pong", "ms": m.get("ms", 0)})
    elif t == "list":
        public = [r.card() for r in rooms.values() if not r.private]
        await client.send({"t": "rooms", "rooms": public[:100]})
    elif t == "create":
        await leave(client)
        if len(rooms) >= MAX_ROOMS:
            return await client.send({"t": "error", "reason": "Server doludur"})
        code = "".join(secrets.choice(ALPHABET) for _ in range(5))
        while code in rooms:
            code = "".join(secrets.choice(ALPHABET) for _ in range(5))
        size = m.get("max") if m.get("max") in SIZES else 8
        rooms[code] = Room(code, client, clean(m.get("name"), 32) or code, size,
                           bool(m.get("private")), str(m.get("password", ""))[:32], int(m.get("mode", 0)) % 3)
        client.room, client.peer = rooms[code], 1
        await client.send({"t": "created", "peer": 1, "code": code})
    elif t == "join":
        await leave(client)
        room = rooms.get(clean(m.get("code"), 8).upper())
        if room is None:
            return await client.send({"t": "error", "reason": "Otaq tapılmadı"})
        if room.password and not hmac.compare_digest(room.password.encode(), str(m.get("password", "")).encode()):
            return await client.send({"t": "error", "reason": "Şifrə səhvdir"})
        if len(room.peers) >= room.size:
            return await client.send({"t": "error", "reason": "Otaq doludur"})
        client.room, client.peer = room, room.next_id
        room.peers[room.next_id] = client
        room.next_id += 1
        await client.send({"t": "joined", "peer": client.peer, "code": room.code})
        await room.peers[1].send({"t": "peer_in", "peer": client.peer})
    elif t == "leave":
        await leave(client)
    elif t == "drop" and client.room and client.peer == 1:
        other = client.room.peers.get(m.get("peer"))
        if other and other is not client:
            await other.send({"t": "closed"})
            await leave(other)
    elif t == "presence":
        found = {}
        for pid in list(m.get("ids", []))[:50]:
            other = online.get(str(pid))
            if other:
                room = other.room
                found[str(pid)] = {"name": other.name, "code": room.code if room and not room.private else ""}
        await client.send({"t": "presence", "online": found})
    elif t == "invite" and client.room:
        other = online.get(str(m.get("to")))
        if other:
            await other.send({"t": "invite", "name": client.name, "code": client.room.code})


async def forward(client, frame):
    room = client.room
    if room is None or len(frame) < 6:
        return
    target = struct.unpack_from("<i", frame)[0]
    stamped = struct.pack("<i", client.peer) + frame[4:]
    if client.peer != 1:
        if 1 in room.peers:
            await room.peers[1].send(stamped)
        return
    for peer_id, other in list(room.peers.items()):
        if peer_id != 1 and (target == 0 or target == peer_id or (target < 0 and peer_id != -target)):
            await other.send(stamped)


async def handle(ws):
    client = Client(ws)
    try:
        async for message in ws:
            now = time.monotonic()
            if now - client.window >= 1.0:
                client.window, client.count = now, 0
            client.count += 1
            if client.count > (2000 if client.peer == 1 else 300):
                await ws.close(1008, "too many messages")
                break
            if isinstance(message, str):
                if len(message) > 4096:
                    continue
                try:
                    m = json.loads(message)
                    if isinstance(m, dict):
                        await control(client, m)
                except (ValueError, TypeError):
                    continue
            else:
                await forward(client, message)
    except ConnectionClosed:
        pass
    finally:
        await leave(client)
        if online.get(client.pid) is client:
            del online[client.pid]


def health(connection, request):
    if request.path == "/health":
        return connection.respond(200, "ok\n")


async def main():
    port = int(os.environ.get("PORT", "8765"))
    async with serve(handle, "0.0.0.0", port, max_size=MAX_FRAME, process_request=health):
        logging.info("relay listening on %d, region %s", port, REGION)
        await asyncio.Future()


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO)
    asyncio.run(main())
