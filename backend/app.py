import json, os, ssl, urllib.request
from http.server import BaseHTTPRequestHandler, HTTPServer

# .env has only the Passport reference, {{vault:<uuid>}}, and the workspace id. Never the key
ENV = dict(l.strip().split("=", 1) for l in open(".env") if "=" in l)
REF = ENV["POSTMAN_KEY_REF"]
URL = "https://api.getpostman.com/collections?workspace=" + ENV["WORKSPACE_ID"]

# Trust the Passport CA (SSL_CERT_FILE). Python 3.13 needs strict mode off for it.
ctx = ssl.create_default_context()
ctx.verify_flags &= ~ssl.VERIFY_X509_STRICT
http = urllib.request.build_opener(urllib.request.HTTPSHandler(context=ctx))

class App(BaseHTTPRequestHandler):
    def do_GET(self):
        # Outbound traffic goes through the Passport daemon (HTTPS_PROXY).
        # The reference goes where the key would go; the proxy swaps it for the real key.
        try:
            r = http.open(urllib.request.Request(URL, headers={"x-api-key": REF}))
            out = {"upstream_status": r.status,
                   "collections": [c["name"] for c in json.load(r)["collections"]]}
        except Exception as e:
            out = {"error": str(e)}
        self.send_response(200); self.end_headers()
        self.wfile.write(json.dumps(out).encode())
    def log_message(self, *a): pass

HTTPServer(("127.0.0.1", 5055), App).serve_forever()
