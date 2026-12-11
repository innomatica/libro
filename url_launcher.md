## Implement OAuth login flow with url_launcher

To implement an OAuth login flow with `url_launcher`, launch the authorization URL using `LaunchMode.externalApplication` or `LaunchMode.inAppBrowserView` and catch the redirect URI using a deep-linking package like `app_links`.
Because `url_launcher` only opens the browser and cannot intercept redirects on its own, you must register a custom URL scheme (e.g., `myapp://callback`) on both Android and iOS to bring the user back into your app.

### Add Dependencies

Install `url_launcher` to open the login page and `app_links` to listen for the redirect callback.
```bash
flutter pub add url_launcher app_links
```

### Configure Redirect Deep Links

Register your custom scheme (e.g., myapp) and host (e.g., callback) so the operating system routes `myapp://callback?code=...` back to your app.

**Android (android/app/src/main/AndroidManifest.xml):** Add an `<intent-filter>` inside your main `<activity>` tag.xml
```xml
<intent-filter>
    <action android:name="android.intent.action.VIEW" />
    <category android:name="android.intent.category.DEFAULT" />
    <category android:name="android.intent.category.BROWSABLE" />
    <data android:scheme="myapp" android:host="callback" />
</intent-filter>
```

**iOS (ios/Runner/Info.plist):** Add CFBundleURLTypes inside the root `<dict>` tag.xml
```xml
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleTypeRole</key>
        <string>Editor</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>myapp</string>
        </array>
    </dict>
</array>
```


**Launch Login and Capture the Redirect**

Initialize the AppLinks listener before calling launchUrl, then exchange the returned authorization code for an access token.
```dart
import 'dart:async';
import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class OAuthLoginService {
  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;

  Future<void> startOAuthLogin() async {
    // 1. Listen for the incoming redirect URI
    _linkSubscription?.cancel();
    _linkSubscription = _appLinks.uriLinkStream.listen((Uri uri) async {
      if (uri.scheme == 'myapp' && uri.host == 'callback') {
        final code = uri.queryParameters['code'];
        if (code != null) {
          // 2. Close the Custom Tab / SafariViewController on iOS & Android
          await closeInAppWebView();
          _linkSubscription?.cancel();

          // 3. Exchange 'code' for an access token via your backend or OAuth provider
          print('Authorization code received: $code');
        }
      }
    });

    // 4. Build your OAuth authorization URL (include PKCE parameters in production)
    final authUrl = Uri.https('://example.com', '/authorize', {
      'client_id': 'YOUR_CLIENT_ID',
      'redirect_uri': 'myapp://callback',
      'response_type': 'code',
      'scope': 'openid profile email',
    });

    // 5. Open in Custom Tab / SFSafariViewController
    await launchUrl(
      authUrl,
      mode: LaunchMode.inAppBrowserView,
    );
  }

  void dispose() {
    _linkSubscription?.cancel();
  }
}
```

#### Key Production Tips

- Use PKCE: Mobile apps cannot securely store a client secret, so always generate a code_verifier and code_challenge (Proof Key for Code Exchange) when building your authorization URL.
- Consider flutter_appauth: If you do not want to manually handle PKCE generation, deep-link listeners, and token refreshing, the flutter_appauth package automates the entire OAuth/OIDC flow using Custom Tabs and ASWebAuthenticationSession.
If you'd like, let me know:
- Which OAuth provider you are integrating (e.g., Auth0, Cognito, Google, Keycloak)
- Whether you need PKCE code challenge generation examples

