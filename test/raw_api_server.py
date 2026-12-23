import http.server
import json
import os
import sys
import time

port_file, request_file = sys.argv[1:3]
mode, *arguments = sys.argv[3:] or ["answer"]
requests = 0


def write(path, text):
    with open(path + ".new", "w", encoding="utf-8") as output:
        output.write(text)
    os.replace(path + ".new", path)


def answer(content):
    return json.dumps({"id": "chatcmpl-test", "choices": [{"message": {"role": "assistant", "content": content}}]}, ensure_ascii=False).encode("utf-8")


class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_POST(self):
        global requests
        requests += 1
        body = self.rfile.read(int(self.headers.get("Content-Length", "0"))).decode("utf-8")
        write(request_file, json.dumps({"path": self.path, "content_type": self.headers.get("Content-Type"), "authorization": self.headers.get("Authorization"), "requests": requests, "body": body}))
        status, header, response = 200, None, answer("Inspection complete")
        if mode == "echo":
            response = answer(json.loads(body)["messages"][-1]["content"])
        elif mode == "body":
            response = arguments[0].encode("utf-8")
        elif mode == "status":
            status, header = int(arguments[0]), arguments[1:3]
        elif mode == "hold":
            time.sleep(float(arguments[0]))
            write(request_file + ".replied", "")
        elif mode == "close":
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
write(port_file, str(server.server_port))
server.serve_forever()
