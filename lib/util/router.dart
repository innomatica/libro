import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:logging/logging.dart' show Logger;
import 'package:provider/provider.dart';

import '../page/auth/view.dart';
import '../page/dav_browser/model.dart';
import '../page/dav_browser/view.dart';
import '../page/dav_settings/model.dart';
import '../page/dav_settings/view.dart';
import '../page/home/model.dart';
import '../page/home/view.dart';
// import '../page/auth/model.dart.appauth';
// import '../page/auth/view.dart.appauth';
import '../page/web_browser/model.dart';
import '../page/web_browser/view.dart';

// ignore: unused_element
final _logger = Logger('router');

final appRouter = GoRouter(
  initialLocation: "/",
  routes: <RouteBase>[
    GoRoute(
      path: "/",
      builder: (context, state) {
        // _logger.fine('home builder');
        final model = context.read<HomeViewModel>();
        SchedulerBinding.instance.addPostFrameCallback((_) => model.load());
        return HomeView(model: model);
        // return HomeView();
      },
      routes: <RouteBase>[
        GoRoute(
          path: "oauth",
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return OAuthView(
              url: params['url'] ?? '',
              redirectUrl: params['redirectUrl'] ?? '',
            );
          },
        ),
        GoRoute(
          path: "dav_browser",
          builder: (context, state) {
            final params = state.uri.queryParameters;
            final model = context.read<DavBrowserViewModel>();
            SchedulerBinding.instance.addPostFrameCallback(
              (_) => model.load(int.tryParse(params["serverId"] ?? '')),
            );
            return DavBrowserView(model: model);
          },
        ),
        GoRoute(
          path: "dav_settings",
          builder: (context, state) {
            final model = context.read<DavSettingsViewModel>();
            final params = state.uri.queryParameters;
            return DavSettingsView(
              model: model,
              serverId: int.tryParse(params["serverId"] ?? ''),
            );
          },
        ),
        GoRoute(
          path: "web_browser",
          builder: (context, state) {
            final model = context.read<WebBrowserViewModel>();
            final params = state.uri.queryParameters;
            return WebBrowserView(model: model, url: params['url']);
          },
        ),
      ],
    ),
  ],
);
