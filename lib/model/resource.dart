import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart' show ImageProvider, AssetImage;
import 'package:flutter/widgets.dart' show NetworkImage, FileImage;
import 'package:just_audio/just_audio.dart'
    show IndexedAudioSource, AudioSource;
import 'package:just_audio_background/just_audio_background.dart'
    show MediaItem;
import 'package:logging/logging.dart' show Logger;

import '../data/service/local/sqlite.dart' show DatabaseService;
import '../data/service/local/storage.dart' show StorageService;
import '../util/constants.dart' show bookImage;
import './webdav.dart' show WebDavAuth, WebDavServer;

class ResourceItem {
  int index;
  String title;
  String uri;
  int? size;
  int? duration;
  String? language;
  ContentType? type;

  ResourceItem({
    required this.index,
    required this.title,
    required this.uri,
    this.size,
    this.duration,
    this.language,
    this.type,
  });

  factory ResourceItem.fromMap(Map<String, dynamic> map) => ResourceItem(
    index: map['index'],
    title: map['title'],
    uri: map['uri'],
    size: map['size'],
    duration: map['duration'],
    language: map['language'],
    type: ContentType.parse(map['type']),
  );

  Map<String, Object?> toMap() => {
    'index': index,
    'title': title,
    'uri': uri,
    'size': size,
    'duration': duration,
    'language': language,
    'type': type.toString(),
  };

  @override
  String toString() => toMap().toString();
}

class Bookmark {
  int index;
  int position;

  Bookmark({required this.index, required this.position});

  factory Bookmark.fromMap(Map<String, dynamic> data) =>
      Bookmark(index: data['index'], position: data['position']);

  Map<String, Object?> toMap() {
    return {'index': index, 'position': position};
  }

  @override
  String toString() => toMap().toString();
}

class Thumbnail {
  String? url;
  String? path;

  Thumbnail({this.url, this.path});

  factory Thumbnail.fromMap(Map<String, dynamic> data) =>
      Thumbnail(url: data['url'], path: data['path']);

  Map<String, Object?> toMap() {
    return {'url': url, 'path': path};
  }
}

class Resource {
  String resourceId;
  String category;
  String genre;
  String title;
  String author;
  String? description;
  Thumbnail? thumbnail;
  String? keywords;
  List<ContentType> mediaTypes;
  List<ResourceItem> items;
  Bookmark? bookmark;
  int? serverId;
  Map<String, dynamic>? extra;
  // Map<String, String>? headers; // populated during SQL query
  WebDavAuth? auth;

  Resource({
    required this.resourceId,
    required this.category,
    required this.genre,
    required this.title,
    required this.author,
    this.description,
    this.thumbnail,
    this.keywords,
    required this.mediaTypes,
    required this.items,
    this.bookmark,
    this.serverId,
    this.extra,
    this.auth,
  });

  final _stSrv = StorageService();
  final _logger = Logger('Resource');

  factory Resource.fromSqlite(Map<String, Object?> row) {
    return Resource(
      resourceId: row['resource_id'] as String,
      category: row['category'] as String,
      genre: row['genre'] as String,
      title: row['title'] as String,
      author: row['author'] as String,
      description: row['description'] as String?,
      thumbnail: row['thumbnail'] != null
          ? Thumbnail.fromMap(jsonDecode(row['thumbnail'] as String))
          : null,
      keywords: row['keywords'] as String?,
      items: jsonDecode(row['items'] as String)
          .map<ResourceItem>((e) => ResourceItem.fromMap(e))
          .toList(),
      mediaTypes: jsonDecode(row['media_types'] as String)
          .map<ContentType>((e) => ContentType.parse(e))
          .toList(),
      bookmark: row['bookmark'] != null
          ? Bookmark.fromMap(jsonDecode(row['bookmark'] as String))
          : null,
      serverId: row['server_id'] as int?,
      extra: jsonDecode(row['extra'] as String? ?? "null"),
      auth: row['auth'] != null
          ? WebDavAuth.fromMap(jsonDecode(row['auth'] as String))
          : null,
    );
  }

  Map<String, Object?> toSqlite() => {
    'resource_id': resourceId,
    'category': category,
    'genre': genre,
    'title': title,
    'author': author,
    'description': description,
    'thumbnail': thumbnail != null ? jsonEncode(thumbnail!.toMap()) : null,
    'keywords': keywords,
    'media_types': jsonEncode(mediaTypes.map((e) => e.toString()).toList()),
    'bookmark': bookmark != null ? jsonEncode(bookmark!.toMap()) : null,
    'server_id': serverId,
    'extra': extra != null ? jsonEncode(extra) : null,
    'items': jsonEncode(items.map((e) => e.toMap()).toList()),
    // auth is a db field
  };

  @override
  String toString() {
    // description is too long to show
    return (toSqlite()
          ..remove('description')
          ..remove('items')
          ..remove('media_types'))
        .toString();
  }

  ImageProvider get image {
    if (thumbnail?.url != null) {
      // resource has thumnail url
      if (thumbnail?.path != null) {
        // thumbnail image has local copy
        final file = File(thumbnail!.path!);
        if (file.existsSync()) {
          return FileImage(file);
        }
      } else {
        // no local copy registered
        _downloadThumbnail();
        return NetworkImage(thumbnail!.url!);
      }
    }
    // return fallback image
    return AssetImage(bookImage);
  }

  Future<WebDavServer?> _getServer() async {
    if (serverId != null) {
      final db = await DatabaseService.instance;
      final rows = await db.query(
        'servers',
        where: 'id = ?',
        whereArgs: [serverId],
      );
      return rows.isNotEmpty ? WebDavServer.fromSqlite(rows.first) : null;
    }
    return null;
  }

  Future<List<IndexedAudioSource>> getAudioSource() async {
    final sources = <IndexedAudioSource>[];
    final stSrv = StorageService();
    // does the server require auth?
    final server = await _getServer();

    _logger.fine('resource: $this');
    for (final item in items) {
      _logger.fine('item:$item');
      // skip non audio files
      if (item.type?.primaryType != 'audio') continue;
      if (item.uri.startsWith('file')) {
        // file source
        _logger.fine('file resource: ${item.index} ${item.title} ${item.type}');
        sources.add(
          AudioSource.file(
            // file.path,
            Uri.decodeFull(item.uri).split('file://').last,
            tag: MediaItem(
              id: '$resourceId-${item.title}',
              album: title,
              title: item.title,
              // artUri: await stSrv.getUri(resourceId, "thumbnail"),
              artUri: Uri.tryParse(thumbnail?.path ?? ''),
              extras: {'resourceId': resourceId, 'index': item.index},
            ),
          ),
        );
      } else {
        // network source
        _logger.fine(
          'network resource: ${item.index} ${item.title} ${item.type}',
        );
        final headers = await server?.getAuthHeaders();
        sources.add(
          AudioSource.uri(
            Uri.parse(item.uri),
            tag: MediaItem(
              id: '$resourceId-${item.index}',
              album: title,
              title: item.title,
              // artUri: await stSrv.getUri(resourceId, "thumbnail"),
              artUri: Uri.tryParse(thumbnail?.url ?? ''),
              artHeaders: headers,
              extras: {'resourceId': resourceId, 'index': item.index},
            ),
            headers: headers,
          ),
        );
        // in case of network audio with limited token life span, play
        // only one item to avoid potential error from expired token
        // if (resource.auth?.method == AuthMethod.nubis) break;
      }
    }
    return sources;
  }

  Future<bool> _downloadThumbnail() async {
    if (thumbnail?.url == null) return false;
    try {
      final db = await DatabaseService.instance;
      // download thumbnail image
      final res = await http.get(Uri.parse(thumbnail!.url!));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        // create a file
        final file = await _stSrv.getFile(resourceId, "thumbnail");
        await file.create(recursive: true);
        // save image data
        await file.writeAsBytes(res.bodyBytes);
        // update database
        thumbnail!.path = file.path;
        await db.update(
          "resources",
          {"thumbnail": jsonEncode(thumbnail!.toMap())},
          where: "resource_id = ?",
          whereArgs: ["resourceId"],
        );
        /*
        await _dbSrv.update(
          "UPDATE resources SET thumbnail = ? WHERE resource_id = ?",
          [jsonEncode(thumbnail!.toMap()), resourceId],
        );
        */
        true;
      }
      return false;
    } catch (e) {
      _logger.warning(e.toString());
      return false;
    }
  }

  Future downloadMedia() async {
    final db = await DatabaseService.instance;
    final server = await _getServer();
    for (final item in items) {
      final uri = Uri.tryParse(item.uri);
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        // _logger.fine('fetch:${uri.path}');
        final res = await http.get(
          uri,
          headers: await server?.getAuthHeaders(),
        );
        if (res.statusCode >= 200 && res.statusCode < 300) {
          final file = await _stSrv.getFile(
            resourceId,
            uri.path.split('/').last,
          );
          // _logger.fine('save to: ${file.path}');
          await file.create(recursive: true);
          await file.writeAsBytes(res.bodyBytes);
          item.uri = Uri.file(file.path).toString();
        }
      }
    }
    /*
    await _dbSrv.update(
      'UPDATE resources SET items = ? WHERE resource_id = ?',
      [jsonEncode(items.map((e) => e.toMap()).toList()), resourceId],
    );
    */
    await db.update(
      "resources",
      {"items": jsonEncode(items.map((e) => e.toMap()).toList())},
      where: "resource_id = ?",
      whereArgs: [resourceId],
    );
  }

  Future deleteDirectory() async {
    await _stSrv.deleteDirectory(resourceId);
  }

  Future<void> _updateBookmark(int index, int position) async {
    final bookmark = Bookmark(index: index, position: position);
    final db = await DatabaseService.instance;
    // final bmdata = {'bookmark': jsonEncode(bookmark.toMap())};
    await db.update(
      'resources',
      {'bookmark': jsonEncode(bookmark.toMap())},
      where: 'resource_id = ?',
      whereArgs: [resourceId],
    );
  }

  Future<void> _clearBookmark() async {
    await _updateBookmark(0, 0);
  }
}
