"""Take the front page's pictures of an Artifact from the harness itself: site/pics/artifact-*.webp.

usage: python3 take.py HARNESS OUT          HARNESS: a folder with the harness, best an export of a commit:
                                            git archive HEAD | tar -x -C HARNESS
Needs emacs, git, Xvfb and cwebp, in PATH or named by the variables EMACS, XVFB and CWEBP.
Each picture has an Emacs, a screen and a home folder of its own, one after the other. The model is a
stand-in on this machine, whose answers are below; the bills are made up. Look at each picture before
it goes on the page, and give the page its width and height where they changed.
"""
import http.server, json, os, shutil, subprocess, sys, tempfile, threading, time

ASKED = "What do we spend each month? Show me a chart."
TYPED = "And how does that compare with last "
BILLS = [("Month", "Heating", "Electricity", "Food"), ("September", 40, 55, 310), ("October", 95, 60, 325),
         ("November", 160, 70, 315), ("December", 210, 85, 420)]
# The answers in turn: seconds to wait, text, and the Tool asked for with its arguments.
ANSWERS = [
    (0, "", ("read_file", {"target": "bills.txt"})),
    (5, "", ("show_artifact", {"title": "What we spent, September to December", "chart": "bars",
                               "table": "\n".join(" | ".join(map(str, row)) for row in BILLS)})),
    (0, "Food costs most, and December most of all. Heating grew fastest: from 40 in September to 210.", None)]
# Columns and lines of the frame. From 160 columns on Emacs opens the Artifact at the side, else below.
SIZES = {"wide": (160, 27), "narrow": (56, 50)}
here = os.path.dirname(os.path.abspath(__file__))


class Model(http.server.BaseHTTPRequestHandler):
    def log_message(self, *_): pass

    def do_GET(self):
        self.send_response(200); self.end_headers(); self.wfile.write(b'{"data":[]}')

    def do_POST(self):
        asked = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        wait, text, tool = ANSWERS[sum(m["role"] == "assistant" for m in asked["messages"])]
        time.sleep(wait)
        delta = {"content": text}
        if tool:
            delta["tool_calls"] = [{"index": 0, "id": "call_" + tool[0], "type": "function",
                                    "function": {"name": tool[0], "arguments": json.dumps(tool[1])}}]
        self.send_response(200); self.send_header("Content-Type", "text/event-stream"); self.end_headers()
        for d, end in ((delta, None), ({}, "tool_calls" if tool else "stop")):
            part = {"id": "x", "choices": [{"index": 0, "delta": d, "finish_reason": end}]}
            self.wfile.write(("data: %s\n\n" % json.dumps(part)).encode())
        self.wfile.write(b"data: [DONE]\n\n")


def take(harness, out, width, scheme, port):
    top = tempfile.mkdtemp(); home = top + "/home"; project = home + "/household"; screen = emacs = None
    try:
        os.makedirs(project)
        with open(project + "/bills.txt", "w") as f:
            f.writelines("%-10s %8s %12s %5s\n" % row for row in BILLS)
        with open(home + "/.gitconfig", "w") as f:
            f.write("[user]\n name = Reader\n email = reader@example.org\n")
        env = {k: v for k, v in os.environ.items()
               if k in ("PATH", "LANG", "GUIX_LOCPATH", "XDG_DATA_DIRS", "FONTCONFIG_FILE", "FONTCONFIG_PATH")}
        env.update(HOME=home, HARNESS=harness, PROJECT=project, SCHEME=scheme, PICTURE=top + "/picture.png",
                   ASKED=ASKED, TYPED=TYPED, COLUMNS_LINES="%d %d" % SIZES[width],
                   ENDPOINT="http://127.0.0.1:%d/v1" % port)
        for command in (["init", "-q"], ["add", "."], ["commit", "-qm", "Begin"]):
            subprocess.run(["git", "-C", project] + command, env=env, check=True)
        r, w = os.pipe()
        screen = subprocess.Popen([os.environ.get("XVFB", "Xvfb"), "-displayfd", str(w), "-screen", "0", "2600x2600x24"],
                                  pass_fds=[w], stderr=subprocess.DEVNULL)
        os.close(w); env["DISPLAY"] = ":" + os.read(r, 20).decode().strip(); os.close(r)
        emacs = subprocess.Popen([os.environ.get("EMACS", "emacs"), "-Q", "-l", here + "/take.el"], cwd=project, env=env)
        emacs.wait(90)
        if not os.path.exists(top + "/picture.png"): sys.exit("no picture: %s %s" % (width, scheme))
        name = "%s/artifact-%s-%s.webp" % (out, width, scheme)
        subprocess.run([os.environ.get("CWEBP", "cwebp"), "-quiet", "-lossless", "-z", "9", top + "/picture.png", "-o", name], check=True)
        print(name)
    finally:
        for p in (emacs, screen):
            if p and p.poll() is None: p.terminate(); p.wait()
        shutil.rmtree(top)


if len(sys.argv) != 3: sys.exit(__doc__)
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Model)
threading.Thread(target=server.serve_forever, daemon=True).start()
harness, out = map(os.path.abspath, sys.argv[1:]); os.makedirs(out, exist_ok=True)
for width in SIZES:
    for scheme in ("light", "dark"): take(harness, out, width, scheme, server.server_port)
