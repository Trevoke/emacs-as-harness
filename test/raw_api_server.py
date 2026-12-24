import http.server
import json
import os
import ssl
import sys
import threading
import time

port_file, request_file = sys.argv[1:3]
mode, *arguments = sys.argv[3:] or ["answer"]
requests = 0
connections = 0
authorizations = []
context = None
lock = threading.Lock()


def write(path, text):
    with open(path + ".new", "w", encoding="utf-8") as output:
        output.write(text)
    os.replace(path + ".new", path)


def answer(content):
    return json.dumps({"id": "chatcmpl-test", "choices": [{"message": {"role": "assistant", "content": content}}]}, ensure_ascii=False).encode("utf-8")


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def setup(self):
        global connections
        with lock:
            connections += 1
        if context:
            time.sleep(float(arguments[1]) if mode == "tls" and arguments[1:] else 0)
            self.request = context.wrap_socket(self.request, server_side=True)
        super().setup()

    def finish(self):
        super().finish()
        self.connection.close()

    def do_POST(self):
        global requests
        body = self.rfile.read(int(self.headers.get("Content-Length", "0"))).decode("utf-8")
        with lock:
            requests += 1
            count = requests
            authorizations.append(self.headers.get("Authorization"))
            write(request_file, json.dumps({"path": self.path, "host": self.headers.get("Host"), "connection": self.headers.get("Connection"), "content_type": self.headers.get("Content-Type"), "authorization": self.headers.get("Authorization"), "requests": count, "connections": connections, "authorizations": authorizations, "body": body}))
        status, header, response = 200, None, answer("Inspection complete")
        if mode == "echo":
            response = answer(json.loads(body)["messages"][-1]["content"])
        elif mode in ("turns", "tls-turns"):
            write(request_file + "." + str(count), body)
            responses = arguments[1:] if mode == "tls-turns" else arguments
            response = responses[min(count, len(responses)) - 1].encode("utf-8")
        elif mode == "body":
            response = arguments[0].encode("utf-8")
        elif mode == "status":
            status, header = int(arguments[0]), arguments[1:3]
        elif mode == "error":
            status, response = int(arguments[0]), arguments[1].encode("utf-8")
        elif mode == "repeat":
            message = "Incorrect API key provided: " + str(self.headers.get("Authorization"))
            status, response = 401, json.dumps({"error": {"message": message}}).encode("utf-8")
        elif mode == "hold":
            time.sleep(float(arguments[0]))
            write(request_file + ".replied", "")
        elif mode == "close" or (mode == "drop" and count > 1):
            self.close_connection = True
            return
        elif mode == "raw":
            self.wfile.write(arguments[0].encode("utf-8"))
            time.sleep(float(arguments[1]) if arguments[1:] else 0)
            self.close_connection = True
            return
        self.send_response(status)
        if header:
            self.send_header(*header)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(response)))
        self.end_headers()
        self.wfile.write(response[:20] if mode == "cut" else response)
        self.close_connection = mode == "cut"

    do_GET = do_POST

    def log_message(self, *args):
        pass


class Server(http.server.ThreadingHTTPServer):
    def handle_error(self, *args):
        pass


server = Server(("127.0.0.1", 0), Handler)
if mode in ("tls", "tls-turns"):
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(arguments[0])
write(port_file, str(server.server_port))
server.serve_forever()
