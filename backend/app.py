"""Tiny backend: GET /collections lists the Postman collections of the demo workspace.

It holds no API key. .env has only the Passport reference ({{vault:<uuid>}}); the call
goes out through the Passport daemon (HTTPS_PROXY) and the proxy adds the real key.
Standard library only, so there is nothing to install."""
import json, os, ssl, sys, urllib.request, urllib.error
from http.server import BaseHTTPRequestHandler, HTTPServer

HERE = os.path.dirname(os.path.abspath(__file__))
WORKSPACE = os.environ.get("WORKSPACE_ID", "b43984d2-2319-4792-9095-634778044fbe")

def load_env(path):
    for line in open(path):
        line = line.strip()
        if line and not line.startswith("#") and "=" in line:
            k, v = line.split("=", 1)
            os.environ.setdefault(k.strip(), v.strip())

load_env(os.path.join(HERE, ".env"))
REF = os.environ["POSTMAN_KEY_REF"]

# Trust the Passport CA (SSL_CERT_FILE). Python 3.13 verifies certificates strictly and rejects a CA
# without an Authority Key Identifier, which is the case for this CA, so strict mode is turned off.
CTX = ssl.create_default_context()
CTX.verify_flags &= ~ssl.VERIFY_X509_STRICT
OPENER = urllib.request.build_opener(urllib.request.HTTPSHandler(context=CTX))

class H(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/collections":
            self.send_response(404); self.end_headers(); return
        req = urllib.request.Request(
            f"https://api.getpostman.com/collections?workspace={WORKSPACE}",
            headers={"x-api-key": REF})
        try:
            with OPENER.open(req) as r:
                status, body = r.status, json.load(r)
        except urllib.error.HTTPError as e:
            raw = e.read()
            try: body = json.loads(raw)
            except ValueError: body = {"message": raw.decode(errors="replace")[:200]}
            status = e.code
        except Exception as e:
            status, body = 0, {"message": str(e)}
        out = {"upstream_status": status}
        out.update({"collections": [c["name"] for c in body["collections"]]} if "collections" in body else {"error": body})
        data = json.dumps(out).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers()
        self.wfile.write(data)
    def log_message(self, *a): pass

if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 5055
    HTTPServer(("127.0.0.1", port), H).serve_forever()
