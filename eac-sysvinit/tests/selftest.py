#!/usr/bin/python3 -I
"""Test the EAC adapter's Epic-compatible 20-start / 10-second limit."""
import os
import signal
import socket
import subprocess
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
ADAPTER = os.path.join(ROOT, "eac-activate")
STUB = os.path.join(HERE, "stub-daemon")


def check(name, condition, detail=""):
    print(("PASS  " if condition else "FAIL  ") + name +
          (f" [{detail}]" if detail and not condition else ""), flush=True)
    if not condition:
        raise RuntimeError(name)


def wait_for_log(path, text, proc, timeout=5):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if proc.poll() is not None:
            raise RuntimeError(f"Adapter exited with status {proc.returncode}.")
        try:
            with open(path) as handle:
                if text in handle.read():
                    return
        except FileNotFoundError:
            pass
        time.sleep(0.05)
    raise RuntimeError(f"Timed out waiting for adapter log: {text}")


def connect(name):
    client = socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET)
    client.settimeout(3)
    client.connect("\0" + name)
    return client


def successful_activation(name):
    client = connect(name)
    try:
        client.send(b"ping")
        return client.recv(100) == b"ok"
    finally:
        client.close()


def rejected_activation(name):
    client = connect(name)
    try:
        return client.recv(100) == b""
    except (ConnectionResetError, BrokenPipeError):
        return True
    finally:
        client.close()


def main():
    if os.geteuid() == 0:
        raise SystemExit("Run this self-test as a normal user, not root.")

    with tempfile.TemporaryDirectory(prefix="eac-limit-test-") as work:
        name = f"eac_limit_test_{os.getpid()}"
        log_path = os.path.join(work, "adapter.log")

        with open(log_path, "w") as log:
            proc = subprocess.Popen(
                [ADAPTER, "--socket-name", name, "--daemon", STUB,
                 "--runtime-dir", work, "--unit-dir", os.path.join(work, "no-units")],
                stdout=log, stderr=subprocess.STDOUT
            )
            try:
                wait_for_log(log_path, f"listening on @{name}", proc)

                start = time.monotonic()
                successes = 0
                for _ in range(20):
                    if successful_activation(name):
                        successes += 1
                    else:
                        break

                check("20 daemon starts are permitted", successes == 20,
                      f"{successes}/20 succeeded")

                check("21st activation is rejected",
                      rejected_activation(name))
                check("subsequent activation remains rejected",
                      rejected_activation(name))

                remaining = 10.2 - (time.monotonic() - start)
                if remaining > 0:
                    time.sleep(remaining)

                check("activation is permitted after the rate-limit window",
                      successful_activation(name))

            finally:
                if proc.poll() is None:
                    proc.send_signal(signal.SIGTERM)
                    try:
                        proc.wait(timeout=10)
                    except subprocess.TimeoutExpired:
                        proc.kill()
                        proc.wait()

        with open(log_path) as handle:
            output = handle.read()
        check("adapter logged the start-limit rejection",
              "the service was started 20 times in 10s" in output)
        check("adapter remained available after the rate limit",
              "stopped" in output)

    print("EAC start-limit self-test completed.", flush=True)


if __name__ == "__main__":
    main()
