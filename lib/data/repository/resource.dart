import 'dart:async';
import 'dart:convert';
import 'dart:io';

// import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

import '../../model/resource.dart';
import '../../model/webdav.dart';
import '../service/api/scraper.dart';
import '../service/api/webdav.dart';
import '../service/local/sqlite.dart';
import '../service/local/storage.dart';

enum ResourceRepoExCause { params }

class ResourceRepoException implements Exception {
  ResourceRepoException(this.cause, {this.details});
  ResourceRepoExCause cause;
  String? details;

  @override
  String toString() => '${cause.name}:$details';
}

class ResourceRepository {
  final WebScraper _scraper = WebScraper();
  final StorageService _stSrv = StorageService();
  final WebDavService _wdSrv = WebDavService();

  // StreamSubscription? _subPlaying;
  static const refreshLimit = 600;
  // ignore: unused_field
  final _logger = Logger('ResourceRepository');

  /*
  AudioPlayer get player => _player;

  // Note currentItemIndex is the unique index of the resource item
  // which is different from the currentIndex of the player sequence.
  // currentItemIndex is stored in the extras field of the tag.
  int? get currentItemIndex => _player.currentIndex != null
      ? _player.sequence[_player.currentIndex!].tag.extras["index"]
      : null;
  String? get currentResourceId => _player.currentIndex != null
      ? _player.sequence[_player.currentIndex!].tag.extras["resourceId"]
      : null;
  int get sequenceLength => _player.sequence.length;

  int getSequenceIndex(int itemIndex) =>
      _player.sequence.indexWhere((e) => e.tag.extras["index"] == itemIndex);
  */

  /*
  Future _init() async {
    // update bookmark when playing == false i.e., when
    // the player was explicitly paused
    _subPlaying = _player.playingStream.listen((event) async {
      if (event == false) {
        // paused => update bookmark
        await _updateBookmark();
      }
    });
  }
  */

  void dispose() async {
    // _subPlaying?.cancel();
    // _dbSrv.close();
    final db = await DatabaseService.instance;
    db.close();
  }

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

  Future<File?> getItemFile(String resourceId, int index) async {
    try {
      final resource = await getResource(resourceId);
      _logger.fine('resourceId: $resourceId, index: $index');
      final uri = Uri.tryParse(resource?.items[index].uri ?? '');
      if (uri?.scheme == 'http' || uri?.scheme == 'https') {
        // download data
        // _logger.fine('downloading data: ${uri.toString()}');
        final res = await http.get(
          uri!,
          headers: await _getAuthHeaders(resource!.auth, resource.serverId),
        );
        if (res.statusCode == 200) {
          final file = await _stSrv.getFile(
            resourceId,
            uri.path.split('/').last,
          );
          await file.create(recursive: true);
          await file.writeAsBytes(res.bodyBytes);
          // _logger.fine('data downloaded');
          resource.items[index].uri = Uri.file(file.path).toString();
          // update resource
          await updateResource(resourceId, {
            "items": jsonEncode(resource.items.map((e) => e.toMap()).toList()),
          });
          return file;
        }
        // update resource
      } else if (uri?.scheme == 'file') {
        return File.fromUri(uri!);
      }
    } on Exception catch (e) {
      _logger.severe(e.toString());
    }
    return null;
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

  // FIXME: get rid of this
  Future<Map<String, String>?> _getAuthHeaders(
    WebDavAuth? auth,
    int? serverId,
    //   {
    //   bool forceRefresh = false,
    // }
  ) async {
    if (auth == null || auth.method == AuthMethod.none) {
      // no auth
      return null;
    } else if (auth.method == AuthMethod.basic) {
      // basic auth
      final credential = base64Encode(
        utf8.encode('${auth.username}:${auth.password}'),
      );
      return {'Authorization': 'Basic $credential'};
    } else if (auth.method == AuthMethod.arkiv && serverId != null) {
      // oauth => refresh token
      try {
        // TODO: replace it with AppAuth
        // final newAuth = await oauthRefresh(serverId, force: forceRefresh);
        // return {'Authorization': 'Bearer ${newAuth.accessToken}'};
      } on Exception catch (e) {
        _logger.severe(e.toString());
        rethrow;
      }
    }
    throw ResourceRepoException(
      ResourceRepoExCause.params,
      details: "invalid parameters: auth:$auth, serverId:$serverId",
    );
  }

  //-------------------WebDavServer-----------------------------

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
      /*
      final row = await _dbSrv.query(
        "SELECT * FROM servers WHERE id=$serverId",
      );
      */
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
      /*
      final data = server.toSqlite();
      final args = List.generate(data.length, (i) => "?").join(",");
      final keys = data.keys.join(',');
      return await _dbSrv.insert(
        "INSERT INTO servers($keys) VALUES($args)",
        data.values.toList(),
      );
      */
      final db = await DatabaseService.instance;
      return await db.insert("servers", server.toSqlite());
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<int> updateServer(WebDavServer server) async {
    try {
      /*
      final data = server.toSqlite();
      final serverId = data.remove('id');
      if (serverId != null) {
        final sets = data.keys.map((e) => '$e = ?').join(',');
        return await _dbSrv.update("UPDATE servers SET $sets WHERE id = ?", [
          ...data.values,
          serverId,
        ]);
      }
      return -1;
      */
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
      /*
      return await _dbSrv.delete('DELETE FROM servers WHERE id = ?', [
        serverId,
      ]);
      */
      final db = await DatabaseService.instance;
      return await db.delete("servers", where: "id = ?", whereArgs: [serverId]);
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<List<WebDavItem>> getDavItems(int? serverId, String path) async {
    if (serverId != null) {
      try {
        final server = await getServer(serverId);
        final headers = await _getAuthHeaders(server?.auth, server?.id);
        return await _wdSrv.propFind(
          url: '${server?.url}$path',
          headers: headers,
        );
      } on Exception catch (e) {
        _logger.severe(e.toString());
        rethrow;
      }
    }
    throw ResourceRepoException(
      ResourceRepoExCause.params,
      details: "parameter missing: serverId:$serverId",
    );
  }

  /*
  Future<WebDavServer> oauthRequest(int serverId, BuildContext context) async {
    try {
      final server = await getServer(serverId);
      if (server == null) {
        throw ResourceRepoException(
          ResourceRepoExCause.params,
          details: "server not found",
        );
      }
      // _logger.fine('server:$server');
      if (server.extra == null) {
        throw ResourceRepoException(
          ResourceRepoExCause.params,
          details: "parameter missing: server.extra:${server.extra}",
        );
      }
      // Pushed Authorization Request
      final par = await _oauth.pushedAuthRequest(server.auth);
      //
      // Authorization Code Grant using WebView
      //
      // https://datatracker.ietf.org/doc/html/rfc6749#section-4.1.1
      // Through PAR scheme
      // https://datatracker.ietf.org/doc/html/rfc9126#name-authorization-request
      //
      var authCode = "";
      if (context.mounted) {
        final authEp = server.auth.extra!["authEp"];
        final clientId = server.auth.username;
        final scope = server.auth.scope;
        final audience = server.auth.audience;
        final redirectUri = server.auth.redirectUri;
        // launch webview with par.requrest_uri
        final codeGrantResp = await context.push(
          Uri(
            path: "/oauth_consent",
            queryParameters: {
              'url': Uri.parse(authEp)
                  .replace(
                    queryParameters: {
                      "response_type": "code",
                      "client_id": clientId,
                      "scope": scope,
                      "audience": audience,
                      "request_uri": par.requestUri,
                      "state": par.nonce,
                    },
                  )
                  .toString(),
              'redirectUri': redirectUri,
            },
          ).toString(),
        );
        // https://datatracker.ietf.org/doc/html/rfc6749#section-4.1.2
        // {
        //   code: authelia_ac_keKr7gDzy9It...
        //   iss: https://nacauth.innomatic.ca,
        //   scope: offline_access authelia.bearer.authz,
        //   state: M6bv0OaDSZleIvzHFhu...
        // }
        // _logger.fine('auth code grant: $codeGrantResp');
        if (codeGrantResp is! Map || !codeGrantResp.containsKey("code")) {
          throw Exception('auth code grant failed:$codeGrantResp');
        }
        authCode = codeGrantResp["code"];
      } else {
        throw ResourceRepoException(
          ResourceRepoExCause.params,
          details: "context not mounted",
        );
      }
      // exchange token
      final tokenData = await _oauth.exchangeToken(
        auth: server.auth,
        code: authCode,
        pkce: par.pkce,
      );
      // final auth = server.auth;
      // auth.accessToken = tokenData.accessToken;
      server.auth.accessToken = tokenData.accessToken;
      // if (tokenData.refreshToken is String) {
      //   auth.refreshToken = tokenData.refreshToken;
      // }
      if (tokenData.refreshToken != null) {
        server.auth.refreshToken = tokenData.refreshToken;
      }
      // if (tokenData.expiresIn is int) {
      //   auth.expiresAt =
      //       tokenData.expiresIn! +
      //       DateTime.now().millisecondsSinceEpoch ~/ 1000;
      // }
      if (tokenData.expiresIn != null) {
        server.auth.expiresAt =
            tokenData.expiresIn! +
            DateTime.now().microsecondsSinceEpoch ~/ 1000;
      }
      // update server
      // await updateServer(serverId, {"auth": jsonEncode(auth.toSqlite())});
      await updateServer(server);
      final updated = await getServer(serverId);
      if (updated == null) {
        throw ResourceRepoException(
          ResourceRepoExCause.params,
          details: "failed to update server",
        );
      }
      return updated;
      // } on OAuthException catch (e) {
      //   _logger.severe(e.toString());
      //   rethrow;
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }

  Future<WebDavAuth> oauthRefresh(int serverId, {bool force = false}) async {
    try {
      final server = await getServer(serverId);
      if (server == null) {
        throw ResourceRepoException(
          ResourceRepoExCause.params,
          details: "server not found",
        );
      }
      // check the life time of the access token if exists
      if (!force) {
        final nowInSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        if (server.auth.accessToken != null &&
            server.auth.expiresAt != null &&
            (server.auth.expiresAt! - nowInSec) > refreshLimit) {
          // no need to update
          _logger.fine('access token is healthy');
          return server.auth;
        }
      }

      // refresh required
      final tokenData = await _oauth.refreshToken(server.auth);
      // update oauth data
      // final auth = server.auth;
      // auth.accessToken = tokenData.accessToken;
      server.auth.accessToken = tokenData.accessToken;
      // if (tokenData.refreshToken != null) {
      //   auth.refreshToken = tokenData.refreshToken;
      // }
      if (tokenData.refreshToken != null) {
        server.auth.refreshToken = tokenData.refreshToken;
      }
      // if (tokenData.expiresIn != null) {
      //   auth.expiresAt =
      //       tokenData.expiresIn! +
      //       DateTime.now().millisecondsSinceEpoch ~/ 1000;
      // }
      if (tokenData.expiresIn != null) {
        server.auth.expiresAt =
            tokenData.expiresIn! +
            DateTime.now().millisecondsSinceEpoch ~/ 1000;
      }

      // await updateServer(serverId, {"auth": jsonEncode(auth.toSqlite())});
      await updateServer(server);
      // return auth;
      return server.auth;
      // } on OAuthException catch (e) {
      //   _logger.severe(e.toString());
      //   rethrow;
    } on Exception catch (e) {
      _logger.severe(e.toString());
      rethrow;
    }
  }
  */
}
