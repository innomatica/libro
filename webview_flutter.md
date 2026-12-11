## Implement OAuth2 login flow with WebViewFlutter

To implement an OAuth login flow with webview_flutter, intercept the redirect URI inside `NavigationDelegate.onNavigationRequest`, extract the authorization code, and return `NavigationDecision.prevent` so the WebView does not try to load your custom callback URL.
Unlike `url_launcher`, you do not need `app_links` or native deep-link intent filters in `AndroidManifest.xml` or `Info.plist`.

### Add the Dependency

Install webview_flutter in your project.
```bash
flutter pub add webview_flutter
```

### Build the OAuth WebView Screen

Create a dedicated login page that initializes `WebViewController`, enables JavaScript, and watches for your redirectUri.
```dart
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

class OAuthWebViewPage extends StatefulWidget {
  const OAuthWebViewPage({super.key});

  @override
  State<OAuthWebViewPage> createState() => _OAuthWebViewPageState();
}

class _OAuthWebViewPageState extends State<OAuthWebViewPage> {
  late final WebViewController _controller;

  final String _redirectUri = 'https://myapp.com';

  @override
  void initState() {
    super.initState();

    final authUrl = Uri.https('example.com', '/authorize', {
      'client_id': 'YOUR_CLIENT_ID',
      'redirect_uri': _redirectUri,
      'response_type': 'code',
      'scope': 'openid profile email',
    });

    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (NavigationRequest request) {
            if (request.url.startsWith(_redirectUri)) {
              final uri = Uri.parse(request.url);
              final code = uri.queryParameters['code'];
              final error = uri.queryParameters['error'];

              if (code != null) {
                Navigator.of(context).pop(code);
              } else if (error != null) {
                Navigator.of(context).pop(null);
              }

              // Stop the WebView from loading the redirect URL
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(authUrl);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign In')),
      body: WebViewWidget(controller: _controller),
    );
  }
}
```

### Launch the Screen and Get the Code

Push `OAuthWebViewPage` and await the returned authorization code.
```dart
Future<void> loginWithWebView(BuildContext context) async {
  final String? code = await Navigator.of(context).push<String>(
    MaterialPageRoute(builder: (_) => const OAuthWebViewPage()),
  );

  if (code != null) {
    // Exchange 'code' for an access token via your backend or OAuth provider
    debugPrint('Authorization code received: $code');
  }
}
```

### Important Caveats for WebView OAuth

**\* Google & Social Login Restrictions:** Major providers like Google block OAuth sign-in requests inside embedded WebViews (disallowed_useragent error). If you support Google Sign-In, use Custom Tabs (`url_launcher` or `flutter_appauth`) instead.
**\* Use an HTTPS Redirect URI:** Custom schemes like `myapp://callback` can occasionally fail or trigger security blocks in Android WebView. Using a standard HTTPS URL (such as `https://myapp.com`) works reliably because `onNavigationRequest` intercepts it before any network request is made.
**\* Clearing Sessions on Logout:** Because `WebView` keeps its own isolated cookie store, call `WebViewCookieManager().clearCookies()` when a user logs out so the next user is not automatically signed in.
