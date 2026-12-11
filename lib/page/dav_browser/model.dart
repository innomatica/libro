import 'dart:io' show ContentType;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:libro/util/helpers.dart';
import 'package:logging/logging.dart' show Logger;

import '../../data/repository/resource.dart';
import '../../model/webdav.dart' show WebDavServer, WebDavItem, WebDavItemType;

enum DavBrowserItemType { root, parent, directory, file }

class DavBrowserItem {
  DavBrowserItemType type;
  String title;
  String path;
  ContentType? contentType;

  DavBrowserItem({
    required this.type,
    required this.title,
    required this.path,
    this.contentType,
  });

  @override
  String toString() {
    return {'type': type, 'title': title, 'path': path}.toString();
  }
}

class DavBrowserViewModel extends ChangeNotifier {
  final ResourceRepository _resourceRepo;
  DavBrowserViewModel({required this._resourceRepo});

  final _logger = Logger('DavBrowserViewModel');
  WebDavServer? _server;
  final List<DavBrowserItem> _items = [];
  String _root = '';
  String _error = '';
  bool _canDownload = false;
  int _downloading = 0;

  WebDavServer? get server => _server;
  List<DavBrowserItem> get items => _items;
  String get error => _error;
  bool get canDownload => _canDownload;
  int get downloading => _downloading;

  Future load(int? serverId) async {
    _logger.fine('dav_browser.load');
    clearError();
    if (serverId != null) {
      try {
        _server = await _resourceRepo.getServer(serverId);
        _logger.fine('load.server: ${_server.toString()}');
        // this will handle token refresh
        await _server?.validate();

        if (_server != null) {
          // compute root path first
          _root = Uri.parse(server!.url).path;
          // then fetch root items
          _items.clear();
          _items.addAll(await _fetchItems('/'));
        }
      } catch (e) {
        _error = e.toString();
      }
    } else {
      _error = 'invalid server id: $serverId';
    }
    notifyListeners();
  }

  void clearError() {
    _error = '';
  }

  IconData getIcon(DavBrowserItem item) {
    switch (item.type) {
      case DavBrowserItemType.directory:
        return CupertinoIcons.folder;
      case DavBrowserItemType.file:
        return getMimeIcon(item.contentType);
      default:
        return CupertinoIcons.folder;
    }
  }

  Future onTapItem(DavBrowserItem item) async {
    clearError();
    if (item.type == DavBrowserItemType.directory) {
      try {
        _items.clear();
        item.title == '..' && item.path.isNotEmpty
            // fetch parent path items
            ? _items.addAll(
                await _fetchItems(
                  item.path.substring(0, item.path.lastIndexOf('/')),
                ),
              )
            // fetch selected path items
            : _items.addAll(await _fetchItems(item.path));
      } catch (e) {
        _error = e.toString();
      }
      notifyListeners();
    }
  }

  Future downloadMedia() async {
    // TODO download media including cover image as thumbnail
    // get metadata from path (category/genre/author/volume/title)
    // find thumbnail image
    _downloading = 10;
    notifyListeners();
    // download
    _downloading = 0;
    notifyListeners();
  }

  Future<List<DavBrowserItem>> _fetchItems(String path) async {
    if (_server != null && path != _root) {
      try {
        final dItems = await _server!.getDavItems(path);
        final bItems = dItems.map((e) => _toDavBrowerItem(e, path)).toList();
        _canDownload = bItems.any((e) => e.type == DavBrowserItemType.file);
        return bItems;
      } catch (_) {
        rethrow;
      }
    }
    return [];
  }

  DavBrowserItem _toDavBrowerItem(WebDavItem item, String path) {
    if (item.resourceType == WebDavItemType.collection) {
      // directory item
      final relpath = item.href.replaceFirst(_root, '');
      return relpath.isEmpty
          // root directory
          ? DavBrowserItem(
              type: DavBrowserItemType.root,
              title: '(root)',
              path: relpath,
            )
          // non-root directory
          : DavBrowserItem(
              type: DavBrowserItemType.directory,
              title: relpath == path ? '..' : relpath.split('/').last,
              path: relpath,
            );
    } else {
      // file item
      return DavBrowserItem(
        type: DavBrowserItemType.file,
        title: item.href.split('/').last,
        path: item.href.split('/').last,
        contentType: item.contentType,
      );
    }
  }
}
