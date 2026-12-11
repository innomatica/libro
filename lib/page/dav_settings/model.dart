import 'package:logging/logging.dart';

import '../../data/repository/resource.dart';
import '../../model/webdav.dart';

class DavSettingsViewModel {
  final ResourceRepository _resourceRepo;
  DavSettingsViewModel({required this._resourceRepo});

  // ignore: unused_field
  final _logger = Logger('DavSettingsViewModel');

  WebDavServer? _server;
  String _error = "";

  WebDavServer get server => _server ?? WebDavServer.empty();
  String get error => _error;

  void clearError() => _error = '';

  Future<WebDavServer?> getServer(int serverId) async {
    _logger.fine('dav_settings.getserver');
    _error = '';
    try {
      return await _resourceRepo.getServer(serverId);
    } catch (e) {
      _error = e.toString();
      _logger.severe(_error);
    }
    return null;
  }

  Future<bool> createServer(WebDavServer server) async {
    clearError();
    try {
      if (await server.validate() == false) {
        _error = 'failed to get response';
        return false;
      }
      if (server.id != null) {
        if (await _resourceRepo.updateServer(server) == 1) {
          return true;
        }
      } else {
        if (await _resourceRepo.createServer(server) > 0) {
          return true;
        }
      }
    } catch (e) {
      _error = e.toString();
      _logger.severe(_error);
      return false;
    }
    _error = 'failed to update server';
    return false;
  }

  Future<bool> deleteServer(int? serverId) async {
    clearError();
    try {
      if (serverId != null) {
        return await _resourceRepo.deleteServer(serverId) == 1;
      }
    } catch (e) {
      _error = e.toString();
      _logger.severe(_error);
    }
    return false;
  }

  Future<bool> refreshToken() async {
    clearError();
    try {
      final srv = _server;
      if (srv != null && srv.id != null) {
        print('calling srv.auth.refresh');
        await srv.auth.refresh();
        if (await _resourceRepo.updateServer(srv) == 1) {
          return true;
        } else {
          _error = 'failed to refresh token';
        }
      } else {
        print('srv is null or srv.id is null: ${srv.toString()}');
        _error = 'server has no id';
      }
    } catch (e) {
      _error = e.toString();
      _logger.severe(_error);
    }
    return false;
  }

  Future<bool> deleteTokens() async {
    clearError();
    try {
      final srv = _server;
      if (srv != null && srv.id != null) {
        srv.auth.accessToken = null;
        srv.auth.refreshToken = null;
        if (await _resourceRepo.updateServer(srv) == 1) {
          return true;
        } else {
          _error = 'failed to delete token';
        }
      } else {
        _error = 'server has no id';
      }
    } catch (e) {
      _error = e.toString();
      _logger.severe(_error);
    }
    return false;
  }
}
