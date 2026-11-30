#!/usr/bin/env python3
"""Stream joystick events from /dev/input/js* as text lines for services/GamepadService.qml.

Output: "button <n> <0|1>" and "axis <n> <value>" (value -32767..32767).

Uses the kernel joystick API and only reads the devices (no grab), so games still
receive the controller. Devices are opened as they appear and dropped when they go
away, so the helper runs until it is killed. Optional device paths (for tests) are
read to EOF and then the helper exits.
"""
import glob
import os
import select
import struct
import sys
import time

EVENT = struct.Struct("<IhBB")  # time, value, type, number
JS_EVENT_BUTTON = 0x01
JS_EVENT_AXIS = 0x02
JS_EVENT_INIT = 0x80  # state snapshot sent on open; not a real change


def main():
    explicit = sys.argv[1:]
    fds = {}  # path -> fd
    done = set()  # explicit paths already read to EOF
    while True:
        if explicit:
            paths = explicit
        else:
            paths = sorted(glob.glob("/dev/input/js*"))
        for path in paths:
            if path in fds or path in done:
                continue
            try:
                fds[path] = os.open(path, os.O_RDONLY)
            except OSError:
                pass
        if not fds:
            if explicit:
                return
            time.sleep(1)
            continue

        ready, _, _ = select.select(list(fds.values()), [], [], 1.0)
        for path, fd in list(fds.items()):
            if fd not in ready:
                continue
            try:
                data = os.read(fd, EVENT.size * 32)
            except OSError:
                data = b""
            if not data:  # unplugged, or end of a test file
                os.close(fd)
                del fds[path]
                if explicit:
                    done.add(path)
                continue
            for off in range(0, len(data) - EVENT.size + 1, EVENT.size):
                _, value, kind, number = EVENT.unpack_from(data, off)
                if kind & JS_EVENT_INIT:
                    continue
                if kind == JS_EVENT_BUTTON:
                    sys.stdout.write(f"button {number} {1 if value else 0}\n")
                elif kind == JS_EVENT_AXIS:
                    sys.stdout.write(f"axis {number} {value}\n")
            sys.stdout.flush()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
