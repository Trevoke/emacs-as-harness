import http.server
import json
import sys

port_file, request_file = sys.argv[1:3]
echo = sys.argv[3:] == ["echo"]

class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length).decode("utf-8")
        with open(request_file, "w", encoding="utf-8") as output:
            json.dump({"path": self.path, "content_type": self.headers.get("Content-Type"), "body": body}, output)
        content = json.loads(body)["messages"][-1]["content"] if echo else "Inspection complete"
        response = json.dumps({"id": "chatcmpl-test", "choices": [{"message": {"role": "assistant", "content": content}}]}, ensure_ascii=False).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(response)))
        self.end_headers()
        self.wfile.write(response)

    def log_message(self, *args):
        pass

server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
with open(port_file, "w", encoding="utf-8") as output:
    output.write(str(server.server_port))
server.handle_request()
server.server_close()
