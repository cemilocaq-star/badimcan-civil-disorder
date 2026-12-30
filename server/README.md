# Online relay

Online rooms need this small server; LAN and direct-IP play do not.

    pip install -r server/requirements.txt
    PORT=8765 REGION=eu python server/relay.py

Then set the address in the game: Ayarlar → Şəbəkə → `ws://<host>:8765` (or `wss://` behind TLS),
or bake it into builds with `badimcan/relay_url` in `project.godot`.
`GET /health` answers `ok`, so it can run on any web host that supports WebSockets.
Nothing is deployed for you.
