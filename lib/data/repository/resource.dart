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

  Future<int> deleteResource(Resource resource) async {
    try {
      // delete directory first
      await resource.deleteDirectory();
      // delete db entry next
      final db = await DatabaseService.instance;
      return await db.delete(
        "resources",
        where: "resource_id = ?",
        whereArgs: [resource.resourceId],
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
