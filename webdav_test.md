# WebDAV Test Tools

## Servers

### Python

* without auth
```bash
# install packages
pip install wsgidav cheroot
wsgidav --host=0.0.0.0 --port=8080 --root=/path/to/your/folder --auth=anonymous
```

* with basic auth
```python
from cheroot import wsgi
from wsgidav.wsgidav_app import WsgiDAVApp

config = {
    "host": "0.0.0.0",
    "port": 8080,
    "provider_mapping": {
        "/": "/path/to/your/folder",  # Maps the root URL to your local folder
    },
    "simple_dc": {
        "user_mapping": {
            "*": {  # Applies to all shares
                "admin": {
                    "password": "secret_password",
                    "description": "Admin user",
                    "roles": [],
                }
            }
        }
    },
    "http_authenticator": {
        "accept_basic": True,
        "accept_digest": True,
        "default_to_digest": True,
    },
}

app = WsgiDAVApp(config)

server = wsgi.Server(
    bind_addr=(config["host"], config["port"]),
    wsgi_app=app,
)

print(f"Serving WebDAV on http://{config['host']}:{config['port']}...")
try:
    server.start()
except KeyboardInterrupt:
    server.stop()
```

### Online Servers

* [.NET WebDAV Server (no auth)](https://webdavserver.net/)
* [DLP Test Site(basic auth)](https://www.dlp-test.com/webdav_pub/)


## Clients

### curl

```bash
# Some servers tend to reject the request if 'Depth:1' is absent
curl -u 'user:pass' -X PROPFIND -H 'Depth:1' https://example.com

# To download use GET
curl -u 'user:pass' -O 'https://example.com/filename'

# To upload use -T
curl -u 'user:pass' -T 'local/path/file' https://example.com/targetdir

# To creat a directory use MKCOL(make collection)
curl -u 'user:pass' -X MKCOL 'https://example.com/dav/directory'

# To copy item
cur -u 'user:pass' -X COPY -H 'Desitnation: https://example.com/cloned' https://example.com/orgitem

# To rename or move item use MODE
curl -u 'user:pass' -X MOVE -H 'Destination: https://example.com/newitem' https://example.com/olditem

# To delete item use DELETE
curl -u 'user:pass' -X DELETE 'https://example.com/dav/item'
```

### Online Tools

* [FTPIE WebDAV Connection Tester](https://ftpie.com/tools/webdav-connection-tester)

## Response

### PROPFIND
```xml
<?xml version="1.0" encoding="utf-8" ?>
<ns0:multistatus xmlns:ns0="DAV:">
    <ns0:response>
        <ns0:href>/</ns0:href>
        <ns0:propstat>
            <ns0:prop>
                <ns0:resourcetype>
                    <ns0:collection />
                </ns0:resourcetype>
                <ns0:creationdate>
                    2026-12-01T04:14:00Z
                </ns0:creationdate>
                <ns0:quota-used-bytes>
                    612215734272
                </ns0:quota-used-bytes>
                <ns0:quota-available-bytes>
                    383340789760
                </ns0:quota-available-bytes>
                <ns0:getlastmodified>
                    Tue, 01 Dec 2026 04:14:00 GMT
                </ns0:getlastmodified>
                <ns0:displayname>
                    dav
                </ns0:displayname>
                <ns0:lockdiscovery />
                <ns0:supportedlock>
                    <ns0:lockentry>
                        <ns0:lockscope>
                            <ns0:exclusive />
                        </ns0:lockscope>
                        <ns0:locktype>
                            <ns0:write />
                        </ns0:locktype>
                    </ns0:lockentry>
                    <ns0:lockentry>
                        <ns0:lockscope>
                            <ns0:shared />
                        </ns0:lockscope>
                        <ns0:locktype>
                            <ns0:write />
                        </ns0:locktype>
                    </ns0:lockentry>
                </ns0:supportedlock>
            </ns0:prop>
            <ns0:status>
                HTTP/1.1 200 OK
            </ns0:status>
        </ns0:propstat>
    </ns0:response>
    <ns0:response>
        <ns0:href>
            /file
        </ns0:href>
        <ns0:propstat>
            <ns0:prop>
                <ns0:resourcetype />
                <ns0:creationdate>
                    2026-12-01T04:13:52Z
                </ns0:creationdate>
                <ns0:getcontentlength>
                    0
                </ns0:getcontentlength>
                <ns0:getcontenttype>
                    application/octet-stream
                </ns0:getcontenttype>
                <ns0:getlastmodified>
                    Tue, 01 Dec 2026 04:13:52 GMT
                </ns0:getlastmodified>
                <ns0:displayname>
                    file
                </ns0:displayname>
                <ns0:getetag>
                    24741191-1796098432-0
                </ns0:getetag>
                <ns0:lockdiscovery />
                <ns0:supportedlock>
                    <ns0:lockentry>
                        <ns0:lockscope>
                            <ns0:exclusive />
                        </ns0:lockscope>
                        <ns0:locktype>
                            <ns0:write />
                        </ns0:locktype>
                    </ns0:lockentry>
                    <ns0:lockentry>
                        <ns0:lockscope>
                            <ns0:shared />
                        </ns0:lockscope>
                        <ns0:locktype>
                            <ns0:write />
                        </ns0:locktype>
                    </ns0:lockentry>
                </ns0:supportedlock>
            </ns0:prop>
            <ns0:status>
                HTTP/1.1 200 OK
            </ns0:status>
        </ns0:propstat>
    </ns0:response>
    <ns0:response>
        <ns0:href>
            /dir/
        </ns0:href>
        <ns0:propstat>
            <ns0:prop>
                <ns0:resourcetype>
                    <ns0:collection />
                </ns0:resourcetype>
                <ns0:creationdate>
                    2026-12-01T04:14:05Z
                </ns0:creationdate>
                <ns0:quota-used-bytes>
                    612215734272
                </ns0:quota-used-bytes>
                <ns0:quota-available-bytes>
                    383340789760
                </ns0:quota-available-bytes>
                <ns0:getlastmodified>
                    Tue, 01 Dec 2026 04:14:05 GMT
                </ns0:getlastmodified>
                <ns0:displayname>
                    dir
                </ns0:displayname>
                <ns0:lockdiscovery />
                <ns0:supportedlock>
                    <ns0:lockentry>
                        <ns0:lockscope>
                            <ns0:exclusive />
                        </ns0:lockscope>
                        <ns0:locktype>
                            <ns0:write />
                        </ns0:locktype>
                    </ns0:lockentry>
                    <ns0:lockentry>
                        <ns0:lockscope>
                            <ns0:shared />
                        </ns0:lockscope>
                        <ns0:locktype>
                            <ns0:write />
                        </ns0:locktype>
                    </ns0:lockentry>
                </ns0:supportedlock>
            </ns0:prop>
            <ns0:status>
                HTTP/1.1 200 OK
            </ns0:status>
        </ns0:propstat>
    </ns0:response>
    <ns0:response>
        <ns0:href>
            /dir/file
        </ns0:href>
        <ns0:propstat>
            <ns0:prop>
                <ns0:resourcetype />
                <ns0:creationdate>
                    2026-12-01T04:14:05Z
                </ns0:creationdate>
                <ns0:getcontentlength>
                    0
                </ns0:getcontentlength>
                <ns0:getcontenttype>
                    application/octet-stream
                </ns0:getcontenttype>
                <ns0:getlastmodified>
                    Tue, 01 Dec 2026 04:14:05 GMT
                </ns0:getlastmodified>
                <ns0:displayname>
                    file
                </ns0:displayname>
                <ns0:getetag>
                    24741196-1796098445-0
                </ns0:getetag>
                    <ns0:lockdiscovery />
                <ns0:supportedlock>
                    <ns0:lockentry>
                        <ns0:lockscope>
                            <ns0:exclusive />
                        </ns0:lockscope>
                        <ns0:locktype>
                            <ns0:write />
                        </ns0:locktype>
                    </ns0:lockentry>
                    <ns0:lockentry>
                        <ns0:lockscope>
                            <ns0:shared />
                        </ns0:lockscope>
                        <ns0:locktype>
                            <ns0:write />
                        </ns0:locktype>
                    </ns0:lockentry>
                </ns0:supportedlock>
            </ns0:prop>
            <ns0:status>
                HTTP/1.1 200 OK
            </ns0:status>
        </ns0:propstat>
    </ns0:response>
</ns0:multistatus>
```