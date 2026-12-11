import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

// import '../page/auth/model.dart.appauth';
import '../data/repository/resource.dart';
import '../page/dav_browser/model.dart';
import '../page/dav_settings/model.dart';
import '../page/home/model.dart';
import '../page/web_browser/model.dart';

final providers = <SingleChildWidget>[
  Provider(create: (context) => ResourceRepository()),
  // home
  ChangeNotifierProvider(
    create: (context) =>
        HomeViewModel(resourceRepo: context.read<ResourceRepository>()),
  ),
  // dav browser
  ChangeNotifierProvider(
    create: (context) =>
        DavBrowserViewModel(resourceRepo: context.read<ResourceRepository>()),
  ),
  // dav settings
  Provider(
    create: (context) =>
        DavSettingsViewModel(resourceRepo: context.read<ResourceRepository>()),
  ),
  // web browser
  ChangeNotifierProvider(
    create: (context) =>
        WebBrowserViewModel(resourceRepo: context.read<ResourceRepository>()),
  ),
];
