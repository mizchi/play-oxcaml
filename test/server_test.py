import select
import socket
import subprocess
import sys
from contextlib import contextmanager
from http.client import HTTPConnection
from pathlib import Path


QUOTE = "/quote?quantity=2&unit_price_cents=125"


@contextmanager
def running_server(executable):
    with subprocess.Popen(
        [executable, "--port", "0"], stdout=subprocess.PIPE, text=True
    ) as process:
        try:
            ready, _, _ = select.select([process.stdout], [], [], 5)
            assert ready, "Server start timed out"
            address = process.stdout.readline().rstrip("\n")
            prefix = "Listening on http://127.0.0.1:"
            assert address.startswith(prefix), address
            yield process, int(address.removeprefix(prefix))
        finally:
            if process.poll() is None:
                process.terminate()
                try:
                    process.wait(timeout=3)
                except subprocess.TimeoutExpired:
                    process.kill()
                    process.wait()


def request(port, path, method="GET", body=None):
    conn = HTTPConnection("127.0.0.1", port, timeout=2)
    try:
        conn.request(method, path, body=body)
        response = conn.getresponse()
        return response.status, response.read(), response.headers
    finally:
        conn.close()


def check_routes(port):
    for path, status, body in [
        (QUOTE, 200, b"250\n"),
        (
            "/quote?quantity=9223372036854775807&unit_price_cents=1",
            200,
            b"9223372036854775807\n",
        ),
        (
            "/quote?quantity=9223372036854775808&unit_price_cents=1",
            400,
            b"Expected quantity and unit_price_cents.\n",
        ),
        (
            "/quote?quantity=2&unit_price_cents=9223372036854775807",
            400,
            b"Invalid order.\n",
        ),
        ("/quote?quantity=2", 400, b"Expected quantity and unit_price_cents.\n"),
        ("/quote?quantity=0&unit_price_cents=125", 400, b"Invalid order.\n"),
        (
            "/quote?quantity=2&quantity=3&unit_price_cents=125",
            400,
            b"Expected quantity and unit_price_cents.\n",
        ),
        ("/missing", 404, b"Not found.\n"),
    ]:
        actual_status, actual_body, headers = request(port, path)
        assert (actual_status, actual_body) == (status, body), path
        assert headers["Content-Type"] == "text/plain; charset=utf-8"
        assert headers["Connection"] == "close"
    status, _, headers = request(port, QUOTE, method="POST")
    assert (status, headers["Allow"]) == (405, "GET")
    assert request(port, QUOTE, method="HEAD")[:2] == (405, b"")
    assert request(port, QUOTE, body=b"unexpected")[:2] == (
        400,
        b"Expected a request without a body.\n",
    )
    with socket.create_connection(("127.0.0.1", port), timeout=2) as client:
        get = f"GET {QUOTE} HTTP/1.1\r\nHost: localhost\r\n\r\n".encode()
        client.sendall(get + get)
        with client.makefile("rb") as response:
            response_bytes = response.read()
        assert response_bytes.count(b"HTTP/1.1 200") == 1, response_bytes
        assert response_bytes.endswith(b"250\n"), response_bytes


def check_slow_connection(process, port):
    with socket.create_connection(("127.0.0.1", port), timeout=7) as partial:
        partial.sendall(b"GET /quote HTTP/1.1\r\nHost: localhost\r\n")
        assert request(port, QUOTE)[:2] == (200, b"250\n")
        assert partial.recv(1) == b"", "Connection deadline did not close the client"
    assert process.poll() is None
    assert request(port, QUOTE)[:2] == (200, b"250\n")


def check_shutdown(process, port):
    with socket.create_connection(("127.0.0.1", port), timeout=3) as partial:
        partial.sendall(b"GET /quote HTTP/1.1\r\nHost: localhost\r\n")
        assert request(port, QUOTE)[:2] == (200, b"250\n")
        process.terminate()
        assert process.wait(timeout=3) == 0, "Server did not shut down cleanly"
        assert partial.recv(1) == b"", "Shutdown left the client connection open"


def main():
    executable = Path(sys.argv[1]).resolve()
    with running_server(executable) as (process, port):
        check_routes(port)
        check_slow_connection(process, port)
        check_shutdown(process, port)
    print("Server passed HTTP, connection deadline and shutdown tests.")


if __name__ == "__main__":
    main()
