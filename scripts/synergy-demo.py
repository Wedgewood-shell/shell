#!/usr/bin/env python3
"""A stand-in browser for Synergy's address.v1 (see services/SynergyConnection.qml).

Connects to the shell's Synergy socket, reports one focused window, answers
completions from a small list and prints what the shell asks for. Use it to try the
protocol, or as a starting point for an app's own client:

    scripts/synergy-demo.py [--seconds N] [--app-id ID]

With --app-id, the shell only believes the focus claim while niri focuses that app.
"""
import argparse
import json
import os
import socket
import sys
import time

PAGES = ["example.org", "example.org/docs", "example.com/synergy", "wikipedia.org"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seconds", type=float, default=0, help="exit after this long (0 = run until killed)")
    ap.add_argument("--app-id", default="")
    ap.add_argument("--socket", default=os.environ.get("QS_SYNERGY_SOCKET") or os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/run/user/%d" % os.getuid()), "quickshell-synergy.sock"))
    args = ap.parse_args()

    s = socket.socket(socket.AF_UNIX)
    s.connect(args.socket)
    f = s.makefile("rw", encoding="utf-8")

    def send(**msg):
        f.write(json.dumps(msg) + "\n")
        f.flush()

    window = {"id": 1, "url": "https://example.org/", "title": "Synergy demo", "loading": False, "progress": 0, "tab": 1, "focused": True}
    hello = {"protocol": 1, "app": "Synergy demo", "capabilities": ["address.v1"]}
    if args.app_id:
        hello["app_id"] = args.app_id
    send(type="hello", **hello)
    send(type="windows", windows=[window])

    deadline = time.monotonic() + args.seconds if args.seconds else None
    while True:
        if deadline is not None:
            left = deadline - time.monotonic()
            if left <= 0:
                break
            s.settimeout(left)
        try:
            line = f.readline()
        except (socket.timeout, TimeoutError):
            break
        if not line:
            break
        msg = json.loads(line)
        print("shell:", json.dumps(msg), flush=True)
        kind = msg.get("type")
        if kind == "complete":
            text = msg["text"].lower()
            items = [{"contents": p, "description": "Demo page", "fill": "https://" + p + "/", "type": "history-url",
                      "url": "https://" + p + "/", "default": True} for p in PAGES if p.startswith(text)]
            items.append({"contents": msg["text"], "description": "Search", "fill": msg["text"], "type": "search-what-you-typed",
                          "url": "", "default": not items})
            send(type="suggestions", request=msg["request"], items=items)
        elif kind == "navigate":
            target = msg["text"]
            url = target if "://" in target else "https://" + target if "." in target and " " not in target else "https://search.example/?q=" + target
            window.update(url=url, title=target, tab=window["tab"])
            send(type="window", window=window)
    s.close()


if __name__ == "__main__":
    try:
        main()
    except (ConnectionRefusedError, FileNotFoundError) as e:
        sys.exit("synergy-demo: no Synergy socket (%s)" % e)
