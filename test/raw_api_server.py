import http.server
import json
import os
import ssl
import sys
import threading
import time

port_file, request_file = sys.argv[1:3]
mode, *arguments = sys.argv[3:] or ["answer"]
# what a GET of the list of models gets, as the test sets it
models = json.loads(os.environ.get("RAW_API_MODELS", "{}"))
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

    def send_pieces(self, texts, pause):
        for text in texts:
            self.wfile.write(text.encode("utf-8"))
            time.sleep(pause)
        self.close_connection = True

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
            if count == 1:
                write(request_file + ".first", str(self.server.serials[self.client_address]))
            write(request_file, json.dumps({"path": self.path, "host": self.headers.get("Host"), "connection": self.headers.get("Connection"), "content_type": self.headers.get("Content-Type"), "authorization": self.headers.get("Authorization"), "requests": count, "connections": connections, "authorizations": authorizations, "body": body}))
        time.sleep(models.get("turn_delay", 0))
        status, header, response = 200, None, answer("Inspection complete")
        if mode == "echo":
            response = answer(json.loads(body)["messages"][-1]["content"])
        elif mode in ("turns", "tls-turns"):
            write(request_file + "." + str(count), body)
            responses = arguments[1:] if mode == "tls-turns" else arguments
            response = responses[min(count, len(responses)) - 1].encode("utf-8")
        elif mode == "steps":
            # each text once the test has made the file of its step; "end" ends
            # the response, and the next request goes on from there
            write(request_file + "." + str(count), body)
            ends = [step for step, text in enumerate(arguments) if text == "end"]
            step = ends[count - 2] + 1 if count > 1 else 0
            while step < len(arguments):
                deadline = time.time() + 20
                while not os.path.exists(request_file + ".go" + str(step)) and time.time() < deadline:
                    time.sleep(0.005)
                if arguments[step] == "end":
                    break
                self.wfile.write(arguments[step].encode("utf-8"))
                step += 1
            self.close_connection = True
            return
        elif mode == "breaks":
            write(request_file + "." + str(count), body)
            pair = 2 * min(count, len(arguments) // 2) - 2
            self.wfile.write(arguments[pair].encode("utf-8"))
            if arguments[pair + 1] == "hold":
                while self.connection.recv(65536):
                    pass
            self.close_connection = True
            return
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
        elif mode == "pieces":
            # the pause after each, then the texts
            self.send_pieces(arguments[1:], float(arguments[0]))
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

    def do_GET(self):
        if not self.path.endswith("/models"):
            return self.do_POST()
        with lock:
            with open(request_file + ".models", "a", encoding="utf-8") as output:
                output.write(json.dumps({"path": self.path, "headers": [name for name, _ in self.headers.items()], "authorization": self.headers.get("Authorization"), "connection": self.server.serials[self.client_address]}) + "\n")
        time.sleep(models.get("delay", 0))
        self.close_connection = True
        if "pieces" in models:
            self.send_pieces(models["pieces"], models["pause"])
            return
        if "raw" in models:
            self.wfile.write(models["raw"].encode("utf-8"))
            time.sleep(models.get("hold", 0))
            return
        if models.get("close"):
            return
        if "endless" in models:
            self.wfile.write(models["endless"].encode("utf-8"))
            while True:
                self.wfile.write(b"x" * 1024)
                time.sleep(0.001)
        response = models.get("body", json.dumps({"object": "list", "data": [{"id": "test-model", "object": "model", "context_length": 524288}]})).encode("utf-8")
        self.send_response(models.get("status", 200))
        if "header" in models:
            self.send_header(*models["header"])
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(response)))
        self.end_headers()
        self.wfile.write(response)

    def log_message(self, *args):
        pass


class Server(http.server.ThreadingHTTPServer):
    # which connection is which, in the order they were accepted
    serials = {}

    def verify_request(self, request, client_address):
        self.serials[client_address] = len(self.serials) + 1
        return True

    def handle_error(self, *args):
        pass


server = Server(("127.0.0.1", 0), Handler)
if mode in ("tls", "tls-turns"):
    context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    context.load_cert_chain(arguments[0])
write(port_file, str(server.server_port))
server.serve_forever()
