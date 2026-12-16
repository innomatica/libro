import 'dart:io' show ContentType;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:libro/util/helpers.dart';
import 'package:logging/logging.dart' show Logger;
import 'package:uuid/uuid.dart' show Uuid, Namespace;

import '../../data/repository/resource.dart';
import '../../model/resource.dart';
import '../../model/webdav.dart' show WebDavServer, WebDavItem, WebDavItemType;

enum DirectoryItemType { root, parent, directory, file }

class DirectoryItem {
  DirectoryItemType type;
  String title;
  String path;
  ContentType? contentType;

  DirectoryItem({
    required this.type,
    required this.title,
    required this.path,
    this.contentType,
  });

  @override
  String toString() {
    return {
      'type': type,
      'title': title,
      'path': path,
      'contentType': contentType,
    }.toString();
  }
}

class DavBrowserViewModel extends ChangeNotifier {
  final ResourceRepository _resourceRepo;
  DavBrowserViewModel({required this._resourceRepo});

  final _logger = Logger('DavBrowserViewModel');
  final _uuid = Uuid();

  WebDavServer? _server;
  final List<WebDavItem> _items = [];
  String _root = '';
  String _currentPath = '';
  String _message = '';
  bool _loading = false;

  WebDavServer? get server => _server;
  List<DirectoryItem> get items =>
      _items.map((e) => _toDirectoryItem(e)).toList();
  String get message => _message;
  bool get resourceReady =>
      _items.any((e) => e.resourceType != WebDavItemType.collection);
  bool get loading => _loading;

  Future load(int? serverId) async {
    _loading = true;
    clearMessage();
    if (serverId != null) {
      try {
        _server = await _resourceRepo.getServer(serverId);
        _logger.fine('load.server: ${_server.toString()}');
        // this will handle token refresh
        await _server?.validate();

        if (_server != null) {
          // set root path first
          _root = Uri.parse(server!.url).path;
          // then fetch root items
          _items.clear();
          _items.addAll(await _fetchItems('/'));
        }
      } catch (e) {
        setMessage(e.toString());
      }
    } else {
      setMessage('invalid server id: $serverId');
    }
    _loading = false;
    notifyListeners();
  }

  void clearMessage() {
    _message = '';
  }

  void setMessage(String message) {
    _message = message;
  }

  IconData getIcon(DirectoryItem item) {
    switch (item.type) {
      case DirectoryItemType.directory:
        return CupertinoIcons.folder;
      case DirectoryItemType.file:
        return getMimeIcon(item.contentType);
      default:
        return CupertinoIcons.folder;
    }
  }

  Future<void> onTapItem(DirectoryItem item) async {
    clearMessage();
    if (item.type == DirectoryItemType.directory) {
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
        setMessage(e.toString());
      }
      notifyListeners();
    }
  }

  Future addResource() async {
    clearMessage();
    final resource = _toResource();
    if (resource != null) {
      _logger.fine('resource:${resource.toString()}');
      await _resourceRepo.createResource(resource);
    }
    setMessage(resource != null ? 'resource added' : 'failed to add resource');
    notifyListeners();
  }

  Future<List<WebDavItem>> _fetchItems(String path) async {
    _currentPath = path;
    return await _server?.getDavItems(path) ?? [];
  }

  DirectoryItem _toDirectoryItem(WebDavItem item) {
    final relpath = item.href.replaceFirst(_root, '');
    if (item.resourceType == WebDavItemType.collection) {
      // directory item
      return relpath.isEmpty
          // root directory
          ? DirectoryItem(
              type: DirectoryItemType.root,
              title: '(root)',
              path: relpath,
              contentType: item.contentType,
            )
          // non-root directory
          : DirectoryItem(
              type: DirectoryItemType.directory,
              title: relpath == _currentPath ? '..' : relpath.split('/').last,
              path: relpath,
              contentType: item.contentType,
            );
    } else {
      // file item
      return DirectoryItem(
        type: DirectoryItemType.file,
        title: item.href.split('/').last,
        path: relpath,
        contentType: item.contentType,
      );
    }
  }

  Resource? _toResource() {
    final davUrl = '${_server?.url}$_currentPath';
    _logger.fine('davUrl: $davUrl');

    List<ResourceItem> resourceItems = [];

    int index = 0;
    List<ContentType> mediaTypes = [];
    for (final item in _items) {
      final fname = item.href.split('/').last;
      if (supportedContentTypes.contains(item.contentType?.primaryType)) {
        // add resource item
        resourceItems.add(
          ResourceItem(
            index: index,
            title: fname.split('.').first,
            uri: Uri.encodeFull('$davUrl/$fname'),
            size: item.contentLength,
            type: item.contentType,
          ),
        );
        // update media types
        if (item.contentType != null &&
            !mediaTypes.contains(item.contentType)) {
          mediaTypes.add(item.contentType!);
        }
        index++;
      }
    }
    final thumbnailItem = resourceItems.firstWhere(
      (e) => e.title.toLowerCase() == 'cover',
      orElse: () {
        return resourceItems.firstWhere((e) => e.type?.primaryType == 'image');
      },
    );
    final pathSegs = _currentPath.split('/');
    // _currentPath starts with /, yielding trival segment
    pathSegs.removeWhere((e) => e == '');
    // resource must have non trivial items
    return resourceItems.isNotEmpty
        ? Resource(
            resourceId: _uuid.v5(Namespace.url.value, davUrl),
            category: pathSegs.elementAt(0),
            genre: pathSegs.elementAt(1),
            title: pathSegs.last,
            author: pathSegs.sublist(2).firstWhere((e) => e.contains(' ')),
            keywords: pathSegs.join(','),
            items: resourceItems,
            mediaTypes: mediaTypes,
            serverId: _server?.id,
            thumbnail: Thumbnail(url: thumbnailItem.uri),
            extra: {'source': _server?.title, 'url': Uri.encodeFull(davUrl)},
          )
        : null;
  }
}
