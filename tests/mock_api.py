import json
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = 8791

class H(BaseHTTPRequestHandler):
    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        body = json.loads(self.rfile.read(length))
        model = body.get("model", "")
        parts = body["messages"][0]["content"]
        has_image = any(c.get("type") == "image_url" for c in parts)
        texts = "|".join(c.get("text", "") for c in parts if c.get("type") == "text")
        out = json.dumps({
            "choices": [{"message": {
                "content": f"MOCK_VISION_RESULT model={model} has_image={has_image} q={texts}"
            }}]
        }).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(out)))
        self.end_headers()
        self.wfile.write(out)
    def log_message(self, *a):
        pass

HTTPServer(("127.0.0.1", PORT), H).serve_forever()
