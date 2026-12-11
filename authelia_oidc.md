# Background

## Two Common Architectures in Authelia

1. **App handles OIDC directly (Standard Access / ID Token):**
   * The client authenticates with Authelia via standard OIDC (`openid`, `profile`, etc.) and receives an **ID Token** and **Access Token**.
   * The client sends that token directly to the target app (or the app completes the OIDC login itself). Authelia's forward-auth is either bypassed for that app's OIDC endpoints or not sitting in front of its API routes.
   * **PAR is not mandatory** unless you explicitly enable it on that OIDC client.
   * **Typical use case:** Single Sign-On login into OIDC-aware apps (Gitea, Portainer, Grafana)

2. **Reverse proxy enforces Authelia forward-auth (Authelia Bearer Token):**
   * A reverse proxy (such as Caddy) intercepts incoming requests to a protected backend (such as a read-only WebDAV server or internal service that has no OIDC support of its own) and asks Authelia's `authz` endpoint whether the request is allowed.
   * Because an API or mobile client does not send a browser session cookie, it sends `Authorization: Bearer <access_token>` where the token was issued with `authelia.bearer.authz` and the matching target `audience`.
   * Authelia validates that token and tells the reverse proxy to allow the request through.
   * **Typical use case:** Non-browser / programmatic / mobile clients hitting reverse-proxy-protected endpoints that rely on Authelia forward-auth


## Authelia Bearer Token and Pushed Authorization Request

**To obtain an Authelia Bearer Token with the `authelia.bearer.authz` scope To  an OAuth 2.0 Authorization Code flow, PAR is mandatory.**

Authelia's OAuth 2.0 Bearer Token authorization scheme (`authelia.bearer.authz`) enforces strict security policies on clients using that scope, including requiring **both PAR and PKCE (`S256`)**.

### Why PAR Is Mandatory Here (and When It Isn't)

* **Using `authelia.bearer.authz` with `authorization_code`:** Authelia strictly requires PAR (along with PKCE `S256`, explicit consent, restricted scopes/audiences, and `form_post` / `form_post.jwt` response modes) for clients granted `authelia.bearer.authz`. Without PAR, Authelia rejects the request or won't allow the `authelia.bearer.authz` scope to be granted for authorization flow bearer tokens.
* **Using `client_credentials` flow with `authelia.bearer.authz`:** Because `client_credentials` does not go through a browser authorization request, PAR is not part of that flow—though the client still must satisfy Authelia's `authelia.bearer.authz` policy requirements (such as `authelia.bearer.authz` scope, allowed audiences, and permitted grant type).
* **Standard OIDC / OAuth tokens *without* `authelia.bearer.authz`:** If you are only obtaining standard OIDC/OAuth tokens (not using Authelia's forwarded-auth Bearer Token scheme with `authelia.bearer.authz`), PAR is optional unless you explicitly enable `require_pushed_authorization_requests` on the client or `pushed_authorizations` enforcement globally in Authelia.

### Implecations to the Libro

If you want a Flutter app (`flutter_appauth`) to obtain a Bearer Token carrying `authelia.bearer.authz` for Authelia's authorization endpoint  `flutter_appauth` alone won't perform the PAR `POST` step out of the box, so a browser-based `authorization_code` flow requiring PAR needs either a custom PAR `POST` + browser flow or a backend/BFF helper.


**Not directly as a built-in PAR step.** `flutter_appauth` wraps the native `AppAuth` libraries (`AppAuth-Android` and `AppAuth-iOS`) for the standard browser-based authorization flow (`authorize` / `authorizeAndExchangeCode`) and token endpoint calls (`token`), and does **not** expose a built-in method to `POST` to the server's `pushed_authorization_request_endpoint` (`<Expansion term="RFC 9126">OAuth 2.0 Pushed Authorization Requests specification that exchanges authorization parameters for a short-lived request_uri.</Expansion>`).

### Why PAR Doesn't Fit Out-of-the-Box in `flutter_appauth`

1. **No PAR client call:** A PAR flow requires sending an authenticated `POST` request to the authorization server's PAR endpoint containing `client_id`, `response_type`, `redirect_uri`, `scope`, `code_challenge`, `code_challenge_method`, etc., and receiving a `request_uri` (`urn:ietf:params:oauth:request_uri:...`). `flutter_appauth` does not make that `POST` call for you.
2. **Browser request parameters vs. `request_uri`:** Once you obtain `request_uri`, the browser authorization request only needs `client_id` and `request_uri`, whereas `flutter_appauth` constructs its own authorization request parameters (including PKCE `code_verifier` / `code_challenge` and `state`) internally on the native side.
3. **PKCE verifier alignment:** If your server enforces PKCE on the code exchange, the `code_challenge` pushed in PAR must match the `code_verifier` used when exchanging the authorization code at the token endpoint—which is awkward to keep in sync if the native `AppAuth` layer generates PKCE on its own.


## Practical Workarounds in Flutter

### Perform the PAR `POST` Yourself, Then Drive Browser/Token Exchange Explicitly
If your authorization server **requires** PAR:
* Send the `POST` request to `pushed_authorization_request_endpoint` (using Dart's `http` or `dio`) with your client credentials/auth method and authorization parameters to get `request_uri`.
* Open the authorization URL with `client_id` and `request_uri` in the system browser/custom tab (for example via `flutter_web_auth_2` or `url_launcher` + custom scheme callback), capture the returned `code` from the redirect URI, and exchange the `code` + `code_verifier` at the token endpoint.



# Implementation

## Setting up Authelia as OIDC provider for mobile apps (public client)

To authenticate a mobile app against cloud resources protected by **Authelia**, use **OpenID Connect (OIDC)** with **Authorization Code Flow + PKCE** (`Proof Key for Code Exchange`). Mobile apps are *public clients* (they cannot safely store a client secret), so PKCE replaces the client secret, and the login flow runs inside a secure system browser (`ASWebAuthenticationSession` on iOS or Chrome Custom Tabs on Android) rather than an embedded WebView.

---

### Architecture Overview

1. **Mobile App** generates a random `code_verifier` and its SHA-256 hash (`code_challenge`), then opens the system browser to Authelia's `/api/oidc/authorization` endpoint.
2. **Authelia** authenticates the user (password + 2FA/Passkey) and prompts for consent if required.
3. **Authelia** redirects back to your app's custom URI scheme or Universal Link (`com.example.myapp://oauth/callback?code=...&state=...`).
4. **Mobile App** exchanges the `code` + `code_verifier` directly at Authelia's `/api/oidc/token` endpoint for an `access_token`, `id_token`, and `refresh_token`.
5. **Mobile App** stores tokens in the OS Keychain/Keystore and sends `Authorization: Bearer <access_token>` to your cloud APIs/resources (which validate the JWT against Authelia's JWKS endpoint or via reverse proxy forward-auth/introspection).

---

### Part 1: Configure Authelia as an OIDC Provider

In Authelia's `configuration.yml` (v4.38+ / v4.39+), enable the OIDC identity provider and register your mobile app as a `public` client.

#### 1. Generate Cryptographic Keys & Secrets

Generate a 64+ character HMAC secret and an RSA/ECDSA private key for signing JWTs:

```bash
# Generate HMAC secret
authelia crypto rand --length 64 --charset alphanumeric

# Generate RSA 2048 private key for OIDC token signing
authelia crypto pair rsa generate --bits 2048 --directory /config/oidc/

```

#### 2. Configure `identity_providers.oidc` in `configuration.yml`

```yaml
identity_providers:
  oidc:
    hmac_secret: 'YOUR_64_CHAR_RANDOM_HMAC_SECRET'
    jwks:
      - key_id: 'main-rsa-key'
        algorithm: 'RS256'
        use: 'sig'
        key: |
          -----BEGIN RSA PRIVATE KEY-----
          ... (contents of private.pem) ...
          -----END RSA PRIVATE KEY-----

    # Recommended: allow refresh tokens for mobile sessions
    lifespans:
      access_token: '1h'
      id_token: '1h'
      refresh_token: '30d'

    clients:
      - client_id: 'mobile-cloud-app'
        client_name: 'My Cloud Mobile App'
        public: true                          # Critical for mobile apps (no client_secret)
        require_pkce: true                    # Enforce PKCE
        pkce_challenge_method: 'S256'
        authorization_policy: 'two_factor'    # Or 'one_factor'
        consent_mode: 'implicit'              # Skip consent screen for first-party app
        redirect_uris:
          - 'com.example.cloudapp://oauth/callback'
        scopes:
          - 'openid'
          - 'profile'
          - 'email'
          - 'groups'
          - 'offline_access'                  # Required to issue refresh_token
        grant_types:
          - 'authorization_code'
          - 'refresh_token'
        response_types:
          - 'code'
        token_endpoint_auth_method: 'none'    # Public client uses PKCE instead of secret

```

#### 3. Verify Authelia OIDC Discovery

Restart Authelia and confirm the discovery document resolves publicly over HTTPS:

```bash
curl -s https://auth.innomatic.ca/.well-known/openid-configuration | jq .

```

Check that `authorization_endpoint`, `token_endpoint`, `jwks_uri`, and `code_challenge_methods_supported: ["S256"]` are present.
```json
{
  "issuer": "https://auth.innomatic.ca",
  "jwks_uri": "https://auth.innomatic.ca/jwks.json",
  "authorization_endpoint": "https://auth.innomatic.ca/api/oidc/authorization",
  "token_endpoint": "https://auth.innomatic.ca/api/oidc/token",
  "subject_types_supported": [
    "public",
    "pairwise"
  ],
  "response_types_supported": [
    "code",
    "id_token",
    "token",
    "id_token token",
    "code id_token",
    "code token",
    "code id_token token"
  ],
  "grant_types_supported": [
    "authorization_code",
    "implicit",
    "client_credentials",
    "refresh_token",
    "urn:ietf:params:oauth:grant-type:device_code"
  ],
  "response_modes_supported": [
    "form_post",
    "query",
    "fragment",
    "jwt",
    "form_post.jwt",
    "query.jwt",
    "fragment.jwt"
  ],
  "scopes_supported": [...],
  "token_endpoint_auth_methods_supported": [
    "client_secret_basic",
    "client_secret_post",
    "client_secret_jwt",
    "private_key_jwt",
    "none"
  ],
  "token_endpoint_auth_signing_alg_values_supported": [...],
  "introspection_endpoint": "https://auth.innomatic.ca/api/oidc/introspection",
  "revocation_endpoint": "https://auth.innomatic.ca/api/oidc/revocation",
  "introspection_endpoint_auth_methods_supported": [
    "client_secret_basic",
    "client_secret_post",
    "client_secret_jwt",
    "private_key_jwt"
  ],
  "revocation_endpoint_auth_methods_supported": [
    "client_secret_basic",
    "client_secret_post",
    "client_secret_jwt",
    "private_key_jwt",
    "none"
  ],
  "revocation_endpoint_auth_signing_alg_values_supported": [...],
  "code_challenge_methods_supported": ["S256"],
  "device_authorization_endpoint": "https://auth.innomatic.ca/api/oidc/device-authorization",
  "authorization_response_iss_parameter_supported": true,
  "introspection_signing_alg_values_supported": [...],
  "introspection_encryption_alg_values_supported": [...],
  "introspection_encryption_enc_values_supported": [...],
  "pushed_authorization_request_endpoint": "https://auth.innomatic.ca/api/oidc/pushed-authorization-request",
  "require_pushed_authorization_requests": false,
  "id_token_signing_alg_values_supported": [...],
  "id_token_encryption_alg_values_supported": [...],
  "id_token_encryption_enc_values_supported": [...],
  "userinfo_endpoint": "https://auth.innomatic.ca/api/oidc/userinfo",
  "userinfo_signing_alg_values_supported": [...],
  "userinfo_encryption_alg_values_supported": [...],
  "userinfo_encryption_enc_values_supported": [...],
  "request_object_signing_alg_values_supported": [...],
  "request_object_encryption_alg_values_supported": [...],
  "request_object_encryption_enc_values_supported": [...],
  "claim_types_supported": ["normal"],
  "request_parameter_supported": true,
  "request_uri_parameter_supported": true,
  "require_request_uri_registration": true,
  "claims_parameter_supported": true,
  "prompt_values_supported": ["consent","login","none","select_account"],
  "authorization_signing_alg_values_supported": [...],
  "authorization_encryption_alg_values_supported": [...],
  "authorization_encryption_enc_values_supported": [...]
}
```

---

### Part 2: Protect Your Cloud Resources

Your cloud backend or reverse proxy must accept **Bearer JWTs** from the mobile app (browser cookies will not be sent by native mobile HTTP clients):

* **Option A — API Gateway / Backend JWT Validation (Recommended for REST/GraphQL APIs):** Configure your backend (FastAPI, Node, Go, Envoy, Traefik JWT plugin, etc.) to verify `Authorization: Bearer <access_token>` against `[https://auth.example.com/jwks.json](https://auth.example.com/jwks.json)`, checking `iss` (`[https://auth.example.com](https://auth.example.com)`), `aud` (`mobile-cloud-app`), `exp`, and `groups`/`scope` claims.
* **Option B — Reverse Proxy with Authelia ForwardAuth:** If using Traefik, Caddy, or Nginx with Authelia's `/api/authz/forward-auth` endpoint, ensure your proxy forwards the `Authorization` header and Authelia is configured to accept Bearer tokens or proxy-authorized OAuth tokens.

---

### Part 3: Mobile Client-Side Routines

Use a battle-tested AppAuth-compliant library rather than hand-rolling OAuth URLs (`AppAuth-iOS`, `AppAuth-Android`, `flutter_appauth`, or `expo-auth-session`). Below is the exact routine lifecycle your mobile app must implement:

#### 1. Register Redirect URI in Mobile OS

* **Android (`AndroidManifest.xml`):** Add an `intent-filter` on your redirect activity with `android:scheme="com.example.cloudapp"`, `android:host="oauth"`, and `android:path="/callback"`.
* **iOS (`Info.plist`):** Add `com.example.cloudapp` under `CFBundleURLTypes` → `CFBundleURLSchemes` (or configure an Associated Domain Universal Link `[https://app.example.com/oauth/callback](https://app.example.com/oauth/callback)` for stronger security against scheme hijacking).

#### 2. Discover Endpoints & Start PKCE Login Flow

On login tap:

1. Fetch `[https://auth.example.com/.well-known/openid-configuration](https://auth.example.com/.well-known/openid-configuration)` (can be cached).
2. Generate a cryptographically random `code_verifier` (43–128 chars) and compute `code_challenge = BASE64URL(SHA256(code_verifier))`, plus a random `state` nonce.
3. Launch the system browser (`ASWebAuthenticationSession` / Custom Tabs) to:
```text
https://auth.example.com/api/oidc/authorization
  ?client_id=mobile-cloud-app
  &response_type=code
  &scope=openid%20profile%20email%20groups%20offline_access
  &redirect_uri=com.example.cloudapp%3A%2F%2Foauth%2Fcallback
  &state=<RANDOM_STATE>
  &code_challenge=<CODE_CHALLENGE>
  &code_challenge_method=S256

```

#### 3. Handle Callback & Exchange Code for Tokens

When the OS routes `com.example.cloudapp://oauth/callback?code=...&state=...` back to your app:

1. Verify that the returned `state` matches the `state` generated in Step 2.
2. Send a `POST` request (`application/x-www-form-urlencoded`) to `[https://auth.example.com/api/oidc/token](https://auth.example.com/api/oidc/token)`:
```http
POST /api/oidc/token HTTP/1.1
Host: auth.example.com
Content-Type: application/x-www-form-urlencoded

grant_type=authorization_code
&client_id=mobile-cloud-app
&code=<AUTHORIZATION_CODE>
&redirect_uri=com.example.cloudapp%3A%2F%2Foauth%2Fcallback
&code_verifier=<ORIGINAL_CODE_VERIFIER>

```

3. Store `access_token`, `refresh_token`, `id_token`, and `expires_at` inside **iOS Keychain** or **Android Keystore / EncryptedSharedPreferences** (never plain `SharedPreferences` or `UserDefaults`).

#### 4. Authenticated API Interceptor & Silent Refresh Routine

Attach an HTTP client interceptor (e.g., `URLSession` wrapper, OkHttp `Authenticator`/`Interceptor`, or Dio/Axios interceptor) that executes before every cloud API request:

1. Check if `currentTime >= expires_at - 60s`.
2. If expired, lock concurrent requests and `POST` to `/api/oidc/token`:
```http
grant_type=refresh_token
&client_id=mobile-cloud-app
&refresh_token=<STORED_REFRESH_TOKEN>

```


3. Save the new `access_token` and rotated `refresh_token` to secure storage, then retry the original request with `Authorization: Bearer <access_token>`.
4. If the refresh call returns `400 invalid_grant` (refresh token expired or revoked), clear secure storage and route the user back to the login screen.

#### 5. Logout Routine

1. Call Authelia's revocation endpoint (`POST /api/oidc/revocation`) with `token=<refresh_token>` and `client_id=mobile-cloud-app`.
2. Delete all tokens from Keychain/Keystore.
3. Optionally open `/logout` in the system browser if you want to terminate the Authelia SSO browser session cookie as well.

---

## Pushed Authorization Request

**Pushed Authorization Request (PAR)** — defined in **RFC 9126** — is an OAuth 2.0 / OpenID Connect extension where the client sends all authorization parameters (`client_id`, `redirect_uri`, `scope`, `code_challenge`, `state`, etc.) directly to the Authorization Server over a secure back-channel HTTP `POST` (`pushed_authorization_request_endpoint`) **before** opening the browser. The server validates the parameters, stores them briefly, and returns a short-lived `request_uri` (e.g., `urn:ietf:params:oauth:request_uri:bwc4JK-ESC0w8acc191e-Y1LTC2`). The client then opens the browser with only `client_id` and `request_uri`.

### Is PAR Relevant to Your Mobile App + Authelia Setup?

**Yes, directly relevant—with one important caveat regarding public mobile clients:**

1. **Why it helps mobile apps:**
* **Prevents URL tampering & leakage:** In standard OAuth/OIDC, sensitive parameters (`scope`, `code_challenge`, custom claims, `redirect_uri`) travel through front-channel browser query strings, where malware, browser extensions, or system logs can inspect or alter them.
* **Eliminates URL length limits:** Complex authorization requests (rich authorization details, multiple scopes, or `claims` objects) never hit mobile browser URI truncation limits.
* **Fail-fast validation:** Authelia validates `redirect_uri`, `scope`, and `code_challenge` *before* launching the system browser UI, giving your mobile app a clean JSON error instead of a broken browser screen.


2. **Important caveat for public mobile apps:**
* Because a native mobile app is a **public client** (no `client_secret`), PAR alone does not authenticate the caller at `/api/oidc/pushed-authorization-request` unless paired with **DPoP (Demonstrating Proof-of-Possession)** or **client attestation**. However, it still protects request integrity once the `request_uri` is issued and ensures strict parameter validation before user interaction.


3. **Authelia support:**
* Authelia supports **RFC 9126 PAR** natively (introduced in Authelia v4.38+). It exposes `/api/oidc/pushed-authorization-request` and advertises `pushed_authorization_request_endpoint` and `require_pushed_authorization_requests` in `/.well-known/openid-configuration`.



---

### How to Implement PAR with Authelia and Your Mobile Client

#### Part 1: Enable and Enforce PAR in Authelia (`configuration.yml`)

Authelia enables the PAR endpoint automatically when OIDC is active. To **require** PAR so attackers cannot bypass it with standard query-string authorization requests, set `require_pushed_authorization_requests: true` on your client (or globally under `identity_providers.oidc`):

```yaml
identity_providers:
  oidc:
    # Optional: enforce PAR across all OIDC clients
    # require_pushed_authorization_requests: true

    clients:
      - client_id: 'mobile-cloud-app'
        client_name: 'My Cloud Mobile App'
        public: true
        require_pkce: true
        pkce_challenge_method: 'S256'
        require_pushed_authorization_requests: true   # Rejects non-PAR /authorization calls
        authorization_policy: 'two_factor'
        consent_mode: 'implicit'
        redirect_uris:
          - 'com.example.cloudapp://oauth/callback'
        scopes:
          - 'openid'
          - 'profile'
          - 'email'
          - 'groups'
          - 'offline_access'
        grant_types:
          - 'authorization_code'
          - 'refresh_token'
        response_types:
          - 'code'
        token_endpoint_auth_method: 'none'

```

Verify in `[https://auth.example.com/.well-known/openid-configuration](https://auth.example.com/.well-known/openid-configuration)` that you see:

* `"pushed_authorization_request_endpoint": "[https://auth.example.com/api/oidc/pushed-authorization-request](https://auth.example.com/api/oidc/pushed-authorization-request)"`
* `"require_pushed_authorization_requests": true`

---

#### Part 2: Mobile Client PAR + PKCE Routine

Your mobile login routine changes from a 1-step browser launch to a **2-step push-then-launch** flow:

1. **Generate PKCE & State Locally**
* Create `code_verifier` (random 43–128 character URL-safe string).
* Compute `code_challenge = BASE64URL(SHA256(code_verifier))`.
* Generate a random `state` string.


2. **Step A — Push Authorization Parameters (`POST` Back-Channel)**
Before opening `ASWebAuthenticationSession` or Chrome Custom Tabs, send an `application/x-www-form-urlencoded` `POST` request from your mobile HTTP client to `pushed_authorization_request_endpoint`:
```http
POST /api/oidc/pushed-authorization-request HTTP/1.1
Host: auth.example.com
Content-Type: application/x-www-form-urlencoded

client_id=mobile-cloud-app
&response_type=code
&redirect_uri=com.example.cloudapp%3A%2F%2Foauth%2Fcallback
&scope=openid%20profile%20email%20groups%20offline_access
&state=RANDOM_STATE_NONCE
&code_challenge=BASE64URL_SHA256_CHALLENGE
&code_challenge_method=S256

```


**Authelia Response (`201 Created`):**
```json
{
  "request_uri": "urn:ietf:params:oauth:request_uri:6dc5a8d1-...",
  "expires_in": 60
}

```


*(Note: `request_uri` is single-use and expires quickly—typically within 60–90 seconds—so launch the browser immediately.)*
3. **Step B — Launch System Browser with `request_uri` Only**
Open `ASWebAuthenticationSession` (iOS) or Chrome Custom Tabs (Android) using **only** `client_id` and the returned `request_uri`:
```text
https://auth.example.com/api/oidc/authorization
  ?client_id=mobile-cloud-app
  &request_uri=urn%3Aietf%3Aparams%3Aoauth%3Arequest_uri%3A6dc5a8d1-...

```


Notice that `scope`, `redirect_uri`, `state`, and `code_challenge` are completely absent from the browser URL.
4. **Step C — Handle Callback & Token Exchange (Unchanged)**
* Authelia authenticates the user and redirects to `com.example.cloudapp://oauth/callback?code=...&state=...`.
* Verify `state` matches Step 1.
* Exchange `code` + `code_verifier` at `POST /api/oidc/token` exactly as in standard PKCE.


## How to Handle PAR with PKCE in Dart

To implement Pushed Authorization Requests (`RFC 9126`) with PKCE (`RFC 7636`) in Dart and exchange the resulting authorization code for tokens, you break the flow into four explicit steps:

1. **Generate PKCE (`code_verifier` + `code_challenge` with `S256`) and `state`.**
2. **Send a `POST` request** (`application/x-www-form-urlencoded`) to `pushed_authorization_request_endpoint` to receive a `request_uri`.
3. **Open the browser** with `client_id` and `request_uri` on the authorization endpoint, capture the callback `code` and `state`, and verify `state` matches.
4. **Exchange the `code` + `code_verifier`** at the `token_endpoint` (using HTTP Basic auth if `token_endpoint_auth_method` is `client_secret_basic`, or public client params if `none`).

### Complete Dart Implementation (`package:http`)

Add `http` and `crypto` to `pubspec.yaml` (`dart pub add http crypto`).

```dart
import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

class PkcePair {
  const PkcePair({
    required this.codeVerifier,
    required this.codeChallenge,
    this.method = 'S256',
  });

  final String codeVerifier;
  final String codeChallenge;
  final String method;
}

class ParResponse {
  const ParResponse({
    required this.requestUri,
    required this.expiresIn,
  });

  final String requestUri;
  final int expiresIn;
}

class ParOidcClient {
  ParOidcClient({
    required this.parEndpoint,
    required this.authorizationEndpoint,
    required this.tokenEndpoint,
    required this.clientId,
    required this.redirectUri,
    this.clientSecret,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final Uri parEndpoint;
  final Uri authorizationEndpoint;
  final Uri tokenEndpoint;
  final String clientId;
  final String redirectUri;
  final String? clientSecret;
  final http.Client _http;

  static String _base64UrlNoPadding(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');

  static String generateRandomUrlSafeString([int length = 32]) {
    final random = Random.secure();
    final bytes = List<int>.generate(length, (_) => random.nextInt(256));
    return _base64UrlNoPadding(bytes);
  }

  static PkcePair generatePkcePair() {
    final verifier = generateRandomUrlSafeString(32);
    final digest = sha256.convert(utf8.encode(verifier));
    final challenge = _base64UrlNoPadding(digest.bytes);
    return PkcePair(codeVerifier: verifier, codeChallenge: challenge);
  }

  Map<String, String> _clientAuthHeaders() {
    if (clientSecret != null && clientSecret!.isNotEmpty) {
      final basicCreds = base64Encode(utf8.encode('$clientId:$clientSecret'));
      return {
        'Authorization': 'Basic $basicCreds',
        'Content-Type': 'application/x-www-form-urlencoded',
      };
    }
    return {
      'Content-Type': 'application/x-www-form-urlencoded',
    };
  }

  /// Step 1 & 2: Push authorization parameters + PKCE challenge to PAR endpoint.
  Future<ParResponse> pushAuthorizationRequest({
    required PkcePair pkce,
    required String state,
    List<String> scopes = const ['openid', 'profile', 'offline_access'],
    String? audience,
  }) async {
    final body = <String, String>{
      'response_type': 'code',
      'client_id': clientId,
      'redirect_uri': redirectUri,
      'scope': scopes.join(' '),
      'state': state,
      'code_challenge': pkce.codeChallenge,
      'code_challenge_method': pkce.method,
      if (clientSecret == null || clientSecret!.isEmpty) ...{},
      if (audience != null && audience.isNotEmpty) 'audience': audience,
    };

    // If not using Basic auth header, include client_id in body as standard.
    final response = await _http.post(
      parEndpoint,
      headers: _clientAuthHeaders(),
      body: body,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'PAR failed (${response.statusCode}): ${response.body}',
      );
    }

    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final requestUri = json['request_uri'] as String?;
    final expiresIn = (json['expires_in'] as num?)?.toInt() ?? 60;

    if (requestUri == null || requestUri.isEmpty) {
      throw StateError('PAR response missing request_uri: ${response.body}');
    }

    return ParResponse(requestUri: requestUri, expiresIn: expiresIn);
  }

  /// Builds the browser authorization URL after receiving request_uri.
  Uri buildAuthorizeUrl(String requestUri) {
    return authorizationEndpoint.replace(
      queryParameters: {
        'client_id': clientId,
        'request_uri': requestUri,
      },
    );
  }

  /// Step 4: Exchange authorization code + PKCE code_verifier for tokens.
  Future> exchangeCodeForTokens({
    required String authorizationCode,
    required String codeVerifier,
  }) async {
    final body = <String, String>{
      'grant_type': 'authorization_code',
      'code': authorizationCode,
      'redirect_uri': redirectUri,
      'code_verifier': codeVerifier,
      if (clientSecret == null || clientSecret!.isEmpty) 'client_id': clientId,
    };

    final response = await _http.post(
      tokenEndpoint,
      headers: _clientAuthHeaders(),
      body: body,
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'Token exchange failed (${response.statusCode}): ${response.body}',
      );
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}
```

### Connecting the Browser Step and Token Exchange

```dart
Future> runParLogin({
  required ParOidcClient client,
  required Future<Uri> Function(Uri authorizeUrl) launchAuthAndGetCallbackUri,
}) async {
  final pkce = ParOidcClient.generatePkcePair();
  final expectedState = ParOidcClient.generateRandomUrlSafeString(16);

  // 1. PAR POST
  final par = await client.pushAuthorizationRequest(
    pkce: pkce,
    state: expectedState,
    scopes: ['openid', 'profile', 'offline_access', 'authelia.bearer.authz'],
    audience: 'https://your-protected-service.example.com',
  );

  // 2. Open browser with only client_id + request_uri
  final authorizeUrl = client.buildAuthorizeUrl(par.requestUri);
  final callbackUri = await launchAuthAndGetCallbackUri(authorizeUrl);

  final error = callbackUri.queryParameters['error'];
  if (error != null) {
    throw StateError(
      'Authorization error: $error (${callbackUri.queryParameters['error_description'] ?? ''})',
    );
  }

  final returnedState = callbackUri.queryParameters['state'];
  if (returnedState != expectedState) {
    throw StateError('OAuth state mismatch');
  }

  final code = callbackUri.queryParameters['code'];
  if (code == null || code.isEmpty) {
    throw StateError('Missing authorization code in callback URI');
  }

  // 3. Exchange authorization code + code_verifier at token endpoint
  return client.exchangeCodeForTokens(
    authorizationCode: code,
    codeVerifier: pkce.codeVerifier,
  );
}
```

### Key Details to Watch

* **URL-safe base64 without `=` padding:** Both PKCE (`RFC 7636`) and `state` must use base64url characters (`-` and `_`) with trailing `=` stripped.
* **Keep `codeVerifier` in memory only for the active login:** Discard it immediately after `exchangeCodeForTokens` completes or fails.
* **Use `request_uri` promptly:** PAR `request_uri` values are short-lived (often `expires_in` ~60 seconds) and single-use.


## Overall Workflow

To launch the PAR authorization URL in Flutter, capture the redirect callback URI, and exchange the authorization code for tokens without `flutter_appauth`, **`flutter_web_auth_2`** is the most direct option. It opens the platform's authentication browser session (such as Chrome Custom Tabs / Auth Tabs on Android and `ASWebAuthenticationSession` on iOS), waits for your configured `callbackUrlScheme`, and returns the full redirect URI directly to Dart.

### 1. Launch the PAR URL, Capture the Callback, and Exchange Tokens

Using the `ParOidcClient` from earlier (`flutter pub add flutter_web_auth_2 http crypto`):

```dart
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';

Future> signInWithParAndBrowser({
  required ParOidcClient parClient,
  required String callbackUrlScheme, // e.g. 'ca.innomatic.libro'
  List<String> scopes = const [
    'openid',
    'profile',
    'offline_access',
    'authelia.bearer.authz',
  ],
  String? audience,
}) async {
  final pkce = ParOidcClient.generatePkcePair();
  final expectedState = ParOidcClient.generateRandomUrlSafeString(16);

  // Step 1: Push authorization parameters + PKCE S256 challenge to PAR endpoint
  final par = await parClient.pushAuthorizationRequest(
    pkce: pkce,
    state: expectedState,
    scopes: scopes,
    audience: audience,
  );

  // Step 2: Build authorize URL with client_id and request_uri
  final authorizeUrl = parClient.buildAuthorizeUrl(par.requestUri);

  // Step 3: Launch browser session and capture redirect callback URI
  final resultUrlString = await FlutterWebAuth2.authenticate(
    url: authorizeUrl.toString(),
    callbackUrlScheme: callbackUrlScheme,
  );

  final callbackUri = Uri.parse(resultUrlString);

  final error = callbackUri.queryParameters['error'];
  if (error != null) {
    throw StateError(
      'Authorization error: $error (${callbackUri.queryParameters['error_description'] ?? ''})',
    );
  }

  final returnedState = callbackUri.queryParameters['state'];
  if (returnedState != expectedState) {
    throw StateError('State mismatch: expected $expectedState, got $returnedState');
  }

  final code = callbackUri.queryParameters['code'];
  if (code == null || code.isEmpty) {
    throw StateError('Missing authorization code in callback URI: $callbackUri');
  }

  // Step 4: Exchange authorization code + PKCE code_verifier for tokens
  return parClient.exchangeCodeForTokens(
    authorizationCode: code,
    codeVerifier: pkce.codeVerifier,
  );
}
```

### 2. Register the Redirect Scheme on Android

If your `redirect_uri` is `ca.innomatic.libro://oauth/callback` (scheme `ca.innomatic.libro`), register the callback intent filter in `android/app/src/main/AndroidManifest.xml` so Android routes the redirect back to `flutter_web_auth_2`:

```xml
<activity
  android:name="com.linusu.flutter_web_auth_2.CallbackActivity"
  android:exported="true">
  <intent-filter android:label="flutter_web_auth_2">
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="ca.innomatic.libro" />
  </intent-filter>
</activity>
```

*(On iOS, `ASWebAuthenticationSession` handles the `callbackUrlScheme` callback without extra `Info.plist` URL scheme entries, provided `redirect_uri` uses that exact scheme and matches the redirect URI registered on your OIDC provider.)*

---

### Step-by-Step Verification

1. **Verify Redirect URI Registration on IdP and Manifest:** 2 min.
Ensure your `redirect_uri` (such as `ca.innomatic.libro://oauth/callback`) is allowed on the OIDC client and its scheme is registered in `AndroidManifest.xml`.
    *Verification:* Calling `FlutterWebAuth2.authenticate(...)` opens the browser login page without an immediate invalid redirect URI error from the provider.

2. **Confirm PAR Response and Browser Handoff:** 3 min.
Run `signInWithParAndBrowser(...)` and verify `pushAuthorizationRequest` returns a non-empty `request_uri` before `FlutterWebAuth2.authenticate` opens the browser.
    *Verification:* The browser opens `authorization_endpoint?client_id=...&request_uri=urn:...` and presents the login/consent screen.

3. **Verify Callback Capture, State Check, and Token Exchange:** 3 min.
Complete authentication in the browser and confirm `callbackUri` returns to the app with matching `state` and `code`, followed by a `200` response from `exchangeCodeForTokens`.
    *Verification:* The browser closes automatically and `signInWithParAndBrowser` returns the JSON token map containing `access_token` (and `refresh_token` / `id_token` as configured).
---

#### Library Support Note

* **AppAuth (`AppAuth-iOS` / `AppAuth-Android`):** Supports PAR if you perform the `POST` to `pushedAuthorizationRequestEndpoint` (exposed in `OIDServiceConfiguration.discoveryDocument.discoveryDictionary["pushed_authorization_request_endpoint"]`) and pass `["request_uri": requestUri]` as `additionalParameters` on `OIDAuthorizationRequest` (or construct the minimal authorization URL directly).
* **Custom HTTP + System Browser:** Because Step A is a single `POST` form request returning JSON, implementing PAR natively in Swift (`URLSession` + `ASWebAuthenticationSession`) or Kotlin (`OkHttp` + `CustomTabsIntent`) takes ~25 lines of code.