import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart';
import 'package:webview_flutter/webview_flutter.dart';

class OAuthView extends StatefulWidget {
  const OAuthView({super.key, required this.url, required this.redirectUrl});
  final String url;
  final String redirectUrl;

  @override
  State<OAuthView> createState() => _OAuthViewState();
}

class _OAuthViewState extends State<OAuthView> {
  late final WebViewController controller;
  // ignore: unused_field
  final _logger = Logger("OAuthView");

  @override
  void initState() {
    super.initState();
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) async {
            // _logger.fine('onNavigationRequest.url:${request.url}');
            if (request.url.contains(widget.redirectUrl)) {
              final params = Uri.parse(request.url).queryParameters;
              _logger.fine('auth response: $params');
              Navigator.of(context).pop(params);
              // return NavigationDecision.navigate;
            }
            return NavigationDecision.navigate;
            // return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios),
          onPressed: () => context.pop(),
        ),
        title: Text('User Consent'),
      ),
      body: WebViewWidget(controller: controller),
    );
  }
}
