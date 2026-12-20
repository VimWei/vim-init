#!/usr/bin/env python3
"""A stand-in for `weavon preview` in the Vim plugin tests.

It prints the same startup line on standard error, serves `/cursor/events`
and `/sync`, and writes each request to the file that WEAVON_FAKE_LOG names.
It answers `/sync` in two parts, so a client that drops the connection early
shows up as a failed request. When the file WEAVON_FAKE_LOG.exit appears, the
process exits and a child keeps each event stream open, so a test can see
whether Vim closes it.
"""

import os
import signal
import socket
import sys
import threading
import time

LOG = os.environ["WEAVON_FAKE_LOG"]
LOCK = threading.Lock()
STREAMS = []


def log(text):
    with LOCK, open(LOG, "a", encoding="utf-8") as out:
        out.write(text + "\n")


def read_request(conn):
    data = b""
    while b"\r\n\r\n" not in data:
        chunk = conn.recv(4096)
        if not chunk:
            return None
        data += chunk
    head, _, body = data.partition(b"\r\n\r\n")
    lines = head.decode("latin-1").split("\r\n")
    length = 0
    for line in lines[1:]:
        name, _, value = line.partition(":")
        if name.strip().lower() == "content-length":
            length = int(value.strip())
    while len(body) < length:
        chunk = conn.recv(4096)
        if not chunk:
            break
        body += chunk
    method, target = lines[0].split(" ")[:2]
    return method, target, body.decode("utf-8")


def serve(conn):
    request = read_request(conn)
    if request is None:
        conn.close()
        return
    method, target, body = request
    if method == "GET" and target == "/cursor/events":
        conn.sendall(b"HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\n\r\n"
                     b"event: cursor\ndata: {\"line\": 2, \"jump\": true}\n\n")
        STREAMS.append(conn)
        log(f"{method} {target}")
        return
    try:
        time.sleep(0.1)
        conn.sendall(b"HTTP/1.1 200 OK\r\n")
        time.sleep(0.1)
        conn.sendall(b"Content-Length: 0\r\nConnection: close\r\n\r\n")
        log(f"{method} {target} {body}")
    except OSError as error:
        log(f"{method} {target} {body} failed with {type(error).__name__}")
    conn.close()


def stop(_signum, _frame):
    # Vim stops a job with SIGTERM to its process group and then to the process.
    # A second run of this handler inside the first would wait for LOCK forever.
    signal.signal(signal.SIGTERM, signal.SIG_IGN)
    log("stopped")
    os._exit(0)


def keep_streams_open(listener):
    listener.close()
    for conn in STREAMS:
        conn.settimeout(3)
        try:
            closed = conn.recv(1) == b""
        except OSError:
            closed = False
        log("stream closed by vim" if closed else "stream still open")
    os._exit(0)


def main():
    args = sys.argv[1:]
    port = int(args[args.index("--port") + 1]) if "--port" in args else 0
    log("argv " + " ".join(args))
    time.sleep(0.3)
    listener = socket.socket()
    try:
        listener.bind(("127.0.0.1", port))
    except OSError:
        sys.stderr.write("weavon preview: Address already in use (os error 48)\n")
        return 4
    listener.listen()
    listener.settimeout(0.05)
    signal.signal(signal.SIGTERM, stop)
    sys.stderr.write(f"weavon preview: {args[1]} at http://127.0.0.1:{listener.getsockname()[1]}/\n")
    sys.stderr.flush()
    while not os.path.exists(LOG + ".exit"):
        try:
            conn, _ = listener.accept()
        except socket.timeout:
            continue
        conn.settimeout(None)
        threading.Thread(target=serve, args=(conn,), daemon=True).start()
    if os.fork() == 0:
        keep_streams_open(listener)
    os._exit(0)


if __name__ == "__main__":
    sys.exit(main())
