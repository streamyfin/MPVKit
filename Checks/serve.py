# Local HTTP/1.1 server for the checks: counts TCP connections and requests, can demand a header and speak TLS.
#   serve.py <folder> <port> [--require "Name: value"] [--tls <certificate and key, PEM>] [--redirect <address>]
# GET /__stats answers the counters as JSON, without the connection that asks for them.
import argparse, functools, http.server, json, ssl, threading

parser = argparse.ArgumentParser()
parser.add_argument("folder")
parser.add_argument("port", type=int)
parser.add_argument("--require")
parser.add_argument("--tls")
parser.add_argument("--redirect", help="answer every file with a redirect to it under this address")
args = parser.parse_args()
required = args.require.split(": ", 1) if args.require else None
stats = {"connections": 0, "requests": 0, "segments": 0, "refused": 0}
lock = threading.Lock()


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def setup(self):
        with lock:
            stats["connections"] += 1
        super().setup()

    def do_GET(self):
        if self.path == "/__stats":
            with lock:
                stats["connections"] -= 1
                body = json.dumps(stats).encode()
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        refused = required is not None and self.headers.get(required[0]) != required[1]
        with lock:
            stats["requests"] += 1
            stats["segments"] += self.path.endswith(".ts")
            stats["refused"] += refused
        if refused:
            self.send_response(401)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        if args.redirect:
            self.send_response(302)
            self.send_header("Location", args.redirect + self.path)
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        super().do_GET()

    def log_message(self, *args):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", args.port), functools.partial(Handler, directory=args.folder))
if args.tls:
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(args.tls)
    server.socket = context.wrap_socket(server.socket, server_side=True)
server.serve_forever()
