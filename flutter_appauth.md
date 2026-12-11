## Quick Start

### Set up Authelia

```yaml
# configuration.yml
identity_prviders:
    oidc:
        ...
        clients:
        - client_id: ca.innomatic.libro
          client_name: libro
          public: true
          require_pkce: true
          pkce_channenge_method: S256
          authorization_policy: one_factor
          consent_mode: implicit
          redirect_uris:
          - ca.innomatic.libro://oauth/callback
          scopes:
          - openid
          - email
          - offline_access
          grant_types:
          - authorization_code
          - refresh_token
          response_types:
          - code
          token_endpoint_auth_method: none
```

### Set up [`flutter_appauth`](https://pub.dev/packages/flutter_appauth/install)

Install package
```bash
flutter pub add flutter_appauth
```

Register `scheme`: no need to register `host/path` if you use default (`oauth/callback`)
```yaml
# android/app/build.gradle.kts
android {
    ...
    defaultConfig {
        applicationId = "ca.innomatic.libro"
        manifestPlaceholders.putAll(
            mapOf(
                "appAuthRedirectScheme" to "ca.innomatic.libro"
            )
        )
        ...
    }
}
```

Handle [issue with recent android versions](https://github.com/MaikuB/flutter_appauth/issues/503#issuecomment-2165906205)
```yaml
# android/app/src/main/AndroidManefest.xml

<application
    ...
    <activity
        ...
        android:taskAffinity="" <!-- delete this line -->
        ...
    >
    ...
>
```

### Test with [the example code](https://pub.dev/packages/flutter_appauth/example)

```dart
  ...
  final String _clientId = 'ca.innomatic.libro';
  final String _redirectUrl = 'ca.innomatic.libro://oauth/callback';
  final String _issuer = 'https://auth.innomatic.ca';
  final String _discoveryUrl =
      'https://auth.innomatic.ca/.well-known/openid-configuration';
  final String _postLogoutRedirectUrl = 'ca.innomatic.libro:/';
  final List<String> _scopes = <String>["openid", "email", "offline_access"];
  ...
```



## Notes

### How to Split Your Redirect URI

Take your full redirect URI:

```text
<scheme>://<host><path>

```

For example, if your redirect URI is **`com.example.cloudapp://oauth/callback`**:

| Component | Value | Where It Goes |
| --- | --- | --- |
| **Full `redirectUrl**` | `com.example.cloudapp://oauth/callback` | Dart code (`flutter_appauth`) AND Authelia `redirect_uris` |
| **`android:scheme`** | `com.example.cloudapp` | Everything **before** `://` (usually your reverse-domain app ID) |
| **`android:host`** | `oauth` | The segment immediately **after** `://` and **before** the first `/` |
| **`android:path`** *(optional)* | `/callback` | Everything from the first `/` onward (recommended to avoid intercepting unrelated links) |

---

### Where to Configure Them on Android

You can configure this either in **`android/app/build.gradle(.kts)`** (via `manifestPlaceholders`, which `flutter_appauth` uses out of the box) or directly in **`android/app/src/main/AndroidManifest.xml`**.

#### Option A: Using `manifestPlaceholders` in `build.gradle` (Recommended)

`flutter_appauth` merges its own `RedirectUriReceiverActivity` into your manifest automatically and reads `appAuthRedirectScheme`:

```kotlin
// android/app/build.gradle.kts (or Groovy build.gradle)
android {
    defaultConfig {
        applicationId = "com.example.cloudapp"
        // Must match the scheme part before "://"
        manifestPlaceholders.putAll(
            mapOf(
                "appAuthRedirectScheme" to "ca.innomatic.libro"
            )
        )
        // Alternatively
        manifestPlaceholders["appAuthRedirectScheme"] = "com.example.cloudapp"
    }
}

```

*(Note: `manifestPlaceholders["appAuthRedirectScheme"]` only sets `android:scheme` and matches any `host`/`path` under that scheme, which works out of the box for `com.example.cloudapp://oauth/callback`.)*

#### Option B: Explicit `<intent-filter>` in `AndroidManifest.xml`

If you want strict matching on `host` and `path` (or use an `https://` App Link), declare `RedirectUriReceiverActivity` explicitly inside `<application>` in `android/app/src/main/AndroidManifest.xml`:

```xml
<activity
    android:name="net.openid.appauth.RedirectUriReceiverActivity"
    android:exported="true">
    <intent-filter>
        <action android:name="android.intent.action.VIEW" />
        <category android:name="android.intent.category.DEFAULT" />
        <category android:name="android.intent.category.BROWSABLE" />
        <data
            android:scheme="com.example.cloudapp"
            android:host="oauth"
            android:path="/callback" />
    </intent-filter>
</activity>

```

---

### Critical Rules to Avoid Redirect Failures

* **All lowercase:** Keep `android:scheme` and `android:host` strictly lowercase—Android intent matching is case-sensitive on schemes and hosts.
* **No `://` or `/` inside `scheme` or `host`:** `android:scheme="com.example.cloudapp://"` or `android:host="oauth/callback"` will silently fail to match the browser redirect.
* **Exact byte-for-byte match in Authelia:** Your `redirect_uris` entry in Authelia's `configuration.yml` (`com.example.cloudapp://oauth/callback`) and the `redirectUrl` string in your Dart `flutter_appauth` call must match character-for-character.
* **Single-slash edge case:** If you use a single-slash URI like `com.example.cloudapp:/oauth/callback` (common in native apps per RFC 8252), there is **no `host**`—omit `android:host` and only specify `android:scheme` and `android:path`.