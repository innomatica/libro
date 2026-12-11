import 'dart:async';

import 'package:logging/logging.dart';

import '../../model/resource.dart';
import '../../model/webdav.dart';
import '../service/api/scraper.dart';
import '../service/local/sqlite.dart';

enum ResourceRepoExCause { params }

class ResourceRepoException implements Exception {
  ResourceRepoExCause cause;
  String? details;
  ResourceRepoException(this.cause, {this.details});

  @override
  String toString() => '${cause.name}:$details';
}

class ResourceRepository {
  final WebScraper _scraper = WebScraper();

  // ignore: unused_field
  final _logger = Logger('ResourceRepository');

  //
  // resource
  //
  Future<List<Resource>> getResources() async {
    try {
      /*
      final res = await _dbSrv.queryAll("SELECT * from resources");
      */
      final db = await DatabaseService.instance;
      final res = await db.query('resources');
      return res.map((e) => Resource.fromSqlite(e)).toList();
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<int> createResource(Resource resource) async {
    try {
      final db = await DatabaseService.instance;
      return await db.insert('resources', resource.toSqlite());
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<Resource?> getResource(String resourceId) async {
    try {
      final db = await DatabaseService.instance;
      final res = await db.rawQuery(
        "SELECT resources.*, servers.auth from resources LEFT JOIN servers ON resources.server_id = servers.id WHERE resource_id = ?",
        [resourceId],
      );
      return res.isNotEmpty ? Resource.fromSqlite(res.elementAt(0)) : null;
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<int> updateResource(
    String resourceId,
    Map<String, Object?> data,
  ) async {
    try {
      // TODO: do anything related to storage
      final db = await DatabaseService.instance;
      return await db.update(
        "resources",
        data,
        where: 'resource_id = ?',
        whereArgs: [resourceId],
      );
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<int> deleteResource(String resourceId) async {
    try {
      // TODO: is this done somewhere else?
      // await _stSrv.deleteDirectory(resourceId);
      final db = await DatabaseService.instance;
      return await db.delete(
        "resource",
        where: "resource_id = ?",
        whereArgs: [resourceId],
      );
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<void> scrapWebPage(String url) async {
    try {
      final result = await _scraper.scrap(url);
      await createResource(result);
    } on Exception catch (e) {
      _logger.severe('scrapWebpage: $e');
      rethrow;
    }
  }

  // TODO: do this at the model
  /*
  Future<void> _updateBookmark() async {
    if (currentResourceId != null && currentItemIndex != null) {
      _logger.fine(
        '_updateBookmark: $currentItemIndex, ${_player.position.inSeconds}',
      );
      // update bookmark
      final bookmark = Bookmark(
        index: currentItemIndex!,
        position: _player.position.inSeconds,
      );
      final bmdata = {'bookmark': jsonEncode(bookmark.toMap())};
      await updateResource(currentResourceId!, bmdata);
    }
  }
  */

  // TODO: do this at the model
  /*
  Future<void> _clearBookmark(String resourceId) async {
    _logger.fine('clearBookmark:$resourceId');
    final bookmark = Bookmark(index: 0, position: 0);
    final bmdata = {'bookmark': jsonEncode(bookmark.toMap())};
    await updateResource(resourceId, bmdata);
  }
  */

  // TODO: do this at the model
  /*
  // NOTE: index is NOT the index of sequence but index of item
  Future<void> playAudio(String resourceId, {int? index}) async {
    _logger.fine(
      'requestedResourceId: $resourceId\n'
      ' - requestedItemIndex: $index\n'
      ' - currentResourceId: $currentResourceId\n'
      ' - currentItemIndex: $currentItemIndex\n'
      ' - sequenceLength: $sequenceLength',
    );
    // get resource
    final resource = await readResource(resourceId);
    if (resource == null) {
      await _player.stop();
      return;
    }

    if (resourceId == currentResourceId) {
      // current resource
      if (index == null || index == currentItemIndex) {
        // current item -> toggle pause and play
        if (_player.playing) {
          _logger.fine('pause');
          await _player.pause();
        } else {
          _logger.fine('resume');
          await _player.play();
        }
      } else {
        // new item selected by item index
        final seqIdx = getSequenceIndex(index);
        if (seqIdx >= 0) {
          // found the item in the sequence
          _logger.fine('seek to  $seqIdx');
          await _player.seek(Duration(seconds: 0), index: seqIdx);
        } else {
          throw Exception('item not found');
        }
        await _player.play();
      }
      return;
    } else {
      // new resource
      _logger.fine('new source');
      // clear existing sequence
      await _player.stop();
      try {
        // read the new resource
        final resource = await readResource(resourceId);
        _logger.fine(
          'resource.items:${resource?.items} ${resource?.items.length}',
        );
        if (resource == null) throw Exception('Resource not found');
        final sources = await _getAudioSource(resource);
        _logger.fine('sources:${sources[0]} length:${sources.length}');
        await _player.setAudioSources(sources);
        if (index != null) {
          final seqIdx = getSequenceIndex(index);
          if (seqIdx >= 0) {
            // found the item in the sequence
            _logger.fine('seek to  $seqIdx');
            await _player.seek(Duration.zero, index: seqIdx);
          }
        } else if (resource.bookmark != null) {
          final seqIdx = getSequenceIndex(resource.bookmark!.index);
          if (seqIdx >= 0) {
            await _player.seek(
              Duration(seconds: resource.bookmark!.position),
              index: seqIdx,
            );
          } else {
            await _clearBookmark(resource.resourceId);
          }
        }
        await _player.play();
        return;
      } on Exception catch (e) {
        _logger.severe('playAudio: $e');
        rethrow;
      }
    }
  }
  */

  /*
  Future<List<IndexedAudioSource>> _getAudioSource(Resource resource) async {
    final sources = <IndexedAudioSource>[];
    // get auth header first
    Map<String, String>? authHeader;

    for (final item in resource.items) {
      _logger.fine('item:$item');
      // skip non audio files
      if (item.type?.primaryType != 'audio') continue;
      if (item.uri.startsWith('file')) {
        // file source
        _logger.fine(
          'adding file source: ${item.index} ${item.title} ${item.type}',
        );
        sources.add(
          AudioSource.file(
            // file.path,
            Uri.decodeFull(item.uri).split('file://').last,
            tag: MediaItem(
              id: '${resource.resourceId}-${item.title}',
              album: resource.title,
              title: item.title,
              artUri: await _stSrv.getUri(
                resource.resourceId,
                resource.thumbnail!.url!.split('/').last,
              ),
              extras: {'resourceId': resource.resourceId, 'index': item.index},
            ),
          ),
        );
      } else {
        // network source
        _logger.fine(
          'adding network source: ${item.index} ${item.title} ${item.type}',
        );
        authHeader =
            authHeader ??
            await _getAuthHeaders(
              resource.auth,
              resource.serverId,
              forceRefresh: true,
            );
        sources.add(
          AudioSource.uri(
            Uri.parse(item.uri),
            tag: MediaItem(
              id: '${resource.resourceId}-${item.index}',
              album: resource.title,
              title: item.title,
              artUri: await _stSrv.getUri(
                resource.resourceId,
                resource.thumbnail!.url!.split('/').last,
              ),
              extras: {'resourceId': resource.resourceId, 'index': item.index},
            ),
            headers: authHeader,
          ),
        );
        // in case of network audio with limited token life span, play
        // only one item to avoid potential error from expired token
        // if (resource.auth?.method == AuthMethod.nubis) break;
      }
    }
    return sources;
  }
  */

  //
  // server
  //

  Future<List<WebDavServer>> getServers() async {
    try {
      /*
      final rows = await _dbSrv.queryAll("SELECT * FROM servers");
      */
      final db = await DatabaseService.instance;
      final rows = await db.query("servers");
      return rows.map((e) => WebDavServer.fromSqlite(e)).toList();
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<WebDavServer?> getServer(int serverId) async {
    try {
      final db = await DatabaseService.instance;
      final rows = await db.query(
        "servers",
        where: 'id = ?',
        whereArgs: [serverId],
      );
      return rows.isNotEmpty
          ? WebDavServer.fromSqlite(rows.elementAt(0))
          : null;
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<int> createServer(WebDavServer server) async {
    try {
      final db = await DatabaseService.instance;
      return await db.insert("servers", server.toSqlite());
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<int> updateServer(WebDavServer server) async {
    try {
      final db = await DatabaseService.instance;
      return server.id == null
          ? await db.insert("servers", server.toSqlite())
          : await db.update(
              "servers",
              server.toSqlite(),
              where: "id = ?",
              whereArgs: [server.id],
            );
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<int> deleteServer(int serverId) async {
    try {
      final db = await DatabaseService.instance;
      return await db.delete("servers", where: "id = ?", whereArgs: [serverId]);
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }
}
