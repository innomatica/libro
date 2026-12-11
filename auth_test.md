# Authentication Test Server

## Basic Auth

Spin up a server on the port 8000
```python
import base64
from http.server import HTTPServer, SimpleHTTPRequestHandler
import secrets

USERNAME = "admin"
PASSWORD = "secret"

# Pre-encode the expected "username:password" string
EXPECTED_AUTH = "Basic " + base64.b64encode(
    f"{USERNAME}:{PASSWORD}".encode("utf-8")
).decode("ascii")


class BasicAuthHandler(SimpleHTTPRequestHandler):

    def do_AUTHHEAD(self):
        self.send_response(401)
        self.send_header("WWW-Authenticate", 'Basic realm="Test Server"')
        self.send_header("Content-type", "text/html")
        self.end_headers()

    def do_GET(self):
        auth_header = self.headers.get("Authorization")

        # Use compare_digest to prevent timing attacks
        if auth_header is None or not secrets.compare_digest(
            auth_header, EXPECTED_AUTH
        ):
            self.do_AUTHHEAD()
            self.wfile.write(b"401 Unauthorized")
        else:
            # Serves files from the current directory upon success
            super().do_GET()


if __name__ == "__main__":
    server_address = ("127.0.0.1", 8000)
    httpd = HTTPServer(server_address, BasicAuthHandler)
    print(f"Serving on http://{server_address[0]}:{server_address[1]}...")
    httpd.serve_forever()
```

Test it
```bash
# this should return 401 error
curl -i http://localhost:8000

# this should return 200
curl -i -u admin:secret http://localhost:800
```


## OIDC

### [oidc-provider-mock](https://github.com/geigerzaehler/oidc-provider-mock)

* default settings: accept any client ID/secrets
```bash
# run `oidc-provider-mock` module with default settings
pipx run oidc-provider-mock

# alternatively use docker container
docker run -p 9400:9400 ghcr.io/geigerzaehler/oidc-provider-mock
```

* with client registration
```bash
pixp run oidc-provider-mock --require-registration

# register client as per RFC7591
curl -X POST localhost:9400/oauth2/clients --json '{
  "redirect_uris":["http://localhost:8000"],
  "token_endpoint_auth_method":"none"}'
```

* [RFC7591 OAuth 2.0 Dynamic Client Registration Protocol](https://datatracker.ietf.org/doc/html/rfc7591)