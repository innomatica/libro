import 'package:logging/logging.dart' show Logger;
import 'package:material_ui/material_ui.dart';

import '../../data/repository/resource.dart';
import '../../model/webdav.dart' show WebDavServer, WebDavItem;

class DavBrowserViewModel extends ChangeNotifier {
  final ResourceRepository _resourceRepo;
  DavBrowserViewModel({required this._resourceRepo});

  final _logger = Logger('DavBrowserViewModel');
  WebDavServer? _server;
  final List<WebDavItem> _items = [];

  WebDavServer? get server => _server;
  List<WebDavItem> get items => _items;

  Future load(int? serverId) async {
    _logger.fine('dav_browser.load');
    if (serverId != null) {
      _server = await _resourceRepo.getServer(serverId);
      _logger.fine('load.server: ${_server.toString()}');
      _server?.validate();

      /*
      */
      if (_server != null) {
        _items.clear();
        _items.addAll(await _server!.getDavItems('/'));
      }
      notifyListeners();
    }
  }
}
