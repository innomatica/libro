import 'dart:convert';
import 'dart:io';

import 'package:logging/logging.dart';

import '../data/service/api/oauth.dart' show OAuthService;
import '../data/service/api/webdav.dart' show WebDavService;
import '../data/service/local/sqlite.dart' show DatabaseService;
import '../util/router.dart' show appRouter;

enum WebDavItemType { collection }

class WebDavItem {
  String href;
  DateTime? creationDate;
  String? displayName;
  String? contentLanguage;
  int? contentLength;
  ContentType? contentType;
  String? etag;
  DateTime? lastModified;
  WebDavItemType? resourceType;

  WebDavItem({
    required this.href,
    this.creationDate,
    this.displayName,
    this.contentLanguage,
    this.contentLength,
    this.contentType,
    this.etag,
    this.lastModified,
    this.resourceType,
  });

  @override
  String toString() {
    return {
      'href': href,
      'creationDate': creationDate?.toLocal(),
      'displayName': displayName,
      'contentLanguage': contentLanguage,
      'contentLength': contentLength,
      'contentType': contentType,
      'etag': etag,
      'lastModified': lastModified?.toLocal(),
      'resourceType': resourceType,
    }.toString();
  }
}

class NextCloudItem extends WebDavItem {
  int? id;
  int? fileId;
  int? favorite;
  String? commentsHref;
  int? commentsCount;
  bool? commentsUnread;
  int? ownerId;
  String? ownerDisplayName;
  String? shareTypes;
  String? checksums;
  bool? hasPreview;
  int? size;
  String? richWorkspace;
  int? containedFolderCount;
  int? containedFileCount;
  String? permissions;

  NextCloudItem({
    required super.href,
    super.contentLength,
    super.contentType,
    super.etag,
    super.lastModified,
    super.resourceType,
    this.id,
    this.fileId,
    this.favorite,
    this.commentsHref,
    this.commentsCount,
    this.commentsUnread,
    this.ownerId,
    this.ownerDisplayName,
    this.shareTypes,
    this.checksums,
    this.hasPreview,
    this.size,
    this.richWorkspace,
    this.containedFolderCount,
    this.containedFileCount,
    this.permissions,
  });

  @override
  String toString() {
    return {
      'href': href,
      'lastModified': lastModified?.toLocal(),
      'etag': etag,
      'resourceType': resourceType,
      'contentType': contentType,
      'contentLength': contentLength,
      'id': id,
      'fileId': fileId,
      'favorite': favorite,
      'commentsHref': commentsHref,
      'commentsCount': commentsCount,
      'commentsUnread': commentsUnread,
      'ownerId': ownerId,
      'owerDisplayName': ownerDisplayName,
      'shareTypes': shareTypes,
      'checksums': checksums,
      'hasPreview': hasPreview,
      'size': size,
      'richWorkspace': richWorkspace,
      'containedFileCount': containedFileCount,
      'containedFolderCount': containedFolderCount,
      'permissions': permissions,
    }.toString();
  }
}

enum AuthMethod { none, basic, arkiv }

class WebDavAuth {
  AuthMethod method;
  String? username;
  String? password;
  String? clientId;
  String? clientSecret;
  String? audience;
  String? redirectUrl;
  String? scope;
  String? issuer;
  String? idToken;
  String? accessToken;
  String? refreshToken;
  int? expiresAt;
  Map<String, dynamic>? extra;

  WebDavAuth({
    required this.method,
    this.username,
    this.password,
    this.clientId,
    this.clientSecret,
    this.audience,
    this.issuer,
    this.redirectUrl,
    this.scope,
    this.idToken,
    this.accessToken,
    this.refreshToken,
    this.expiresAt,
    this.extra,
  });

  // ignore: unused_field
  final _logger = Logger("WebDavAuth");

  Map<String, Object?> toMap() => {
    "method": method.name,
    "username": username,
    "password": password,
    "client_id": clientId,
    "client_secret": clientSecret,
    "audience": audience,
    "issuer": issuer,
    "redirect_url": redirectUrl,
    "scope": scope,
    "id_token": idToken,
    "access_token": accessToken,
    "refresh_token": refreshToken,
    "expires_at": expiresAt,
    "extra": extra,
  };

  @override
  String toString() => jsonEncode(toMap());

  factory WebDavAuth.fromMap(Map<String, dynamic> data) => WebDavAuth(
    method: AuthMethod.values.byName(data['method']),
    username: data['username'],
    password: data['password'],
    clientId: data['client_id'],
    clientSecret: data['client_secret'],
    audience: data['audience'],
    issuer: data['issuer'],
    redirectUrl: data['redirect_url'],
    scope: data['scope'],
    idToken: data['id_token'],
    accessToken: data['access_token'],
    refreshToken: data['refresh_token'],
    expiresAt: data['expires_at'],
    extra: data['extra'],
  );

  factory WebDavAuth.none() {
    return WebDavAuth(method: AuthMethod.none);
  }

  Future refresh() async {
    final oauth = OAuthService();
    final res = await oauth.refreshToken(this);
    accessToken = res.accessToken;
    if (res.refreshToken != null) {
      refreshToken = res.refreshToken;
    }
    expiresAt =
        DateTime.now().millisecondsSinceEpoch ~/ 1000 + (res.expiresIn ?? 0);
  }
  /*
  Future<Map<String, String>> getHeaders() async {
    final oauth = OAuthService();

    if (method == AuthMethod.basic) {
      // basic auth
      final credential = '$username:$password';
      final encoded = base64Encode(utf8.encode(credential));
      return {"Authorization": "Basic $encoded"};
    } else if (method == AuthMethod.arkiv) {
      // oauth bearer token
      if (issuer == null) {
        throw Exception('issuer is not specified');
      }
      // check endpoints
      if (extra == null ||
          [
            "authEp",
            "parEp",
            "tokenEp",
          ].any((key) => extra?.containsKey(key) == false)) {
        print('need to fetch endpoints');
        // get endpoint urls from well-known
        final cnf = await oauth.fetchWellKnown(issuer!);
        if (cnf != null) {
          extra = {
            "authEp": cnf["authorization_endpoint"],
            "parEp": cnf["pushed_authorization_request_endpoint"],
            "tokenEp": cnf["token_endpoint"],
          };
        } else {
          throw Exception('failed to fetch endpoints');
        }
      }

      // validate access token
      if (accessToken == null) {
        print('accessToken not exists');
        // get Pushed Authorization Request Response
        final par = await oauth.pushedAuthRequest(this);
        // request authorization code
        final codeGrantResp = await appRouter.push(
          Uri(
            path: '/oauth',
            queryParameters: {
              // url encoded with params
              'url': Uri.parse(extra!['authEp'])
                  .replace(
                    queryParameters: {
                      // "response_type": "code",
                      "client_id": clientId,
                      "request_uri": par.requestUri,
                      // "scope": scope,
                      // "audience": audience,
                      "state": par.nonce,
                    },
                  )
                  .toString(),
              // with redirect url to catch the response
              "redirectUrl": redirectUrl,
            },
          ).toString(),
        );
        if (codeGrantResp is! Map || !codeGrantResp.containsKey(("code"))) {
          throw Exception('auth code grant failed:$codeGrantResp');
        }
        _logger.fine('codeGrantResp:${codeGrantResp.toString()}');
        // retrieve authorization code
        final authCode = codeGrantResp["code"];
        // exchange token
        final tokenData = await oauth.exchangeToken(
          auth: this,
          code: authCode,
          pkce: par.pkce,
        );
        // retrieve tokens
        print('exchangeToken.res: ${tokenData.toString()}');
        accessToken = tokenData.accessToken;
        refreshToken = tokenData.refreshToken ?? refreshToken;
        // and expiration
        expiresAt =
            DateTime.now().millisecondsSinceEpoch ~/ 1000 +
            (tokenData.expiresIn ?? 0);
      } else if (DateTime.now().millisecondsSinceEpoch ~/ 1000 >
          (expiresAt ?? 0 + 30)) {
        print(
          'expiresAt($expiresAt) vs  now(${DateTime.now().millisecondsSinceEpoch ~/ 1000})',
        );
        final res = await oauth.refreshToken(this);
        print('refreshToken.res: ${res.toString()}');
        accessToken = res.accessToken;
        if (res.refreshToken != null && res.refreshToken!.isNotEmpty) {
          refreshToken = res.refreshToken;
        }
        expiresAt =
            DateTime.now().millisecondsSinceEpoch ~/ 1000 +
            (res.expiresIn ?? 0);
        // FIXME update server
      }
      // return headers with bearer token
      return {"Authorization": "Bearer $accessToken"};
    } else {
      // no auth
      return {};
    }
  }
  */
}

class WebDavServer {
  int? id;
  String title;
  String url;
  // String root;
  WebDavAuth auth;
  Map<String, dynamic>? extra;

  WebDavServer({
    this.id,
    required this.title,
    required this.url,
    // required this.root,
    required this.auth,
    this.extra,
  });

  final _wdSrv = WebDavService();
  final _logger = Logger('WebDavServer');

  factory WebDavServer.empty() {
    return WebDavServer(
      title: 'New Server',
      url: '',
      // root: '/',
      auth: WebDavAuth(method: AuthMethod.none),
      extra: {},
    );
  }

  factory WebDavServer.fromSqlite(Map<String, Object?> data) {
    return WebDavServer(
      id: data['id'] as int?,
      title: data['title'] as String,
      url: data['url'] as String,
      // root: data['root'] as String,
      auth: WebDavAuth.fromMap(jsonDecode(data['auth'] as String)),
      extra: jsonDecode(data['extra'] as String? ?? "null"),
    );
  }

  Map<String, Object?> toSqlite() {
    return {
      'id': id,
      'title': title,
      'url': url,
      // 'root': root,
      'auth': jsonEncode(auth.toMap()),
      'extra': jsonEncode(extra),
    };
  }

  @override
  String toString() => toSqlite().toString();

  Future<bool> validate() async {
    try {
      final headers = await _getHeaders();
      _logger.fine('headers:${headers.toString()}');
      final res = await _wdSrv.options(url: url, headers: headers);
      return res != null &&
          res['dav'] != null &&
          res['allow']?.contains('PROPFIND') == true;
    } catch (e) {
      _logger.severe(e.toString());
    }
    return false;
  }

  Future<List<WebDavItem>> getDavItems(String path) async {
    final headers = await _getHeaders();
    _logger.fine('headers:${headers.toString()}');
    return await _wdSrv.propFind(url: '$url$path', headers: headers);
    // final res = await _wdSrv.options(url: url, headers: headers);
    // return [];
  }

  Future<Map<String, String>> _getHeaders() async {
    final oAuthSrv = OAuthService();

    if (auth.method == AuthMethod.basic) {
      if (auth.username?.isNotEmpty != true ||
          auth.password?.isNotEmpty != true) {
        throw Exception(
          "invalid credential: username or password is null or empty",
        );
      }
      // basic auth
      final credential = '${auth.username}:${auth.password}';
      final encoded = base64Encode(utf8.encode(credential));
      return {"Authorization": "Basic $encoded"};
    } else if (auth.method == AuthMethod.arkiv) {
      // oauth bearer token
      if (auth.issuer?.isNotEmpty == false ||
          auth.audience?.isNotEmpty == false ||
          auth.clientId?.isNotEmpty == false ||
          auth.redirectUrl?.isNotEmpty == false ||
          auth.scope?.isNotEmpty == false) {
        throw Exception('some of mandatory parameters are missing');
      }
      // check endpoints
      if (auth.extra == null ||
          [
            "authEp",
            "parEp",
            "tokenEp",
          ].any((key) => auth.extra?.containsKey(key) == false)) {
        _logger.fine('need to fetch endpoint urls');
        // get endpoint urls from well-known
        final cnf = await oAuthSrv.fetchWellKnown(auth.issuer!);
        if (cnf != null) {
          auth.extra = {
            "authEp": cnf["authorization_endpoint"],
            "parEp": cnf["pushed_authorization_request_endpoint"],
            "tokenEp": cnf["token_endpoint"],
          };
          // update auth
          await _updateAuth();
        } else {
          throw Exception('failed to fetch endpoints');
        }
      }

      // validate access token
      if (auth.accessToken == null) {
        _logger.fine('accessToken not exists');
        // get Pushed Authorization Request Response
        final par = await oAuthSrv.pushedAuthRequest(auth);
        // request authorization code
        final codeGrantResp = await appRouter.push(
          Uri(
            path: '/oauth',
            queryParameters: {
              // url encoded with params
              'url': Uri.parse(auth.extra!['authEp'])
                  .replace(
                    queryParameters: {
                      // "response_type": "code",
                      "client_id": auth.clientId,
                      "request_uri": par.requestUri,
                      // "scope": scope,
                      // "audience": audience,
                      "state": par.nonce,
                    },
                  )
                  .toString(),
              // with redirect url to catch the response
              "redirectUrl": auth.redirectUrl,
            },
          ).toString(),
        );
        if (codeGrantResp is! Map || !codeGrantResp.containsKey(("code"))) {
          throw Exception('auth code grant failed:$codeGrantResp');
        }
        _logger.fine('codeGrantResp:${codeGrantResp.toString()}');
        // retrieve authorization code
        final authCode = codeGrantResp["code"];
        // exchange token
        final tokenData = await oAuthSrv.exchangeToken(
          auth: auth,
          code: authCode,
          pkce: par.pkce,
        );
        // retrieve tokens
        auth.accessToken = tokenData.accessToken;
        auth.refreshToken = tokenData.refreshToken ?? auth.refreshToken;
        // and expiration
        auth.expiresAt =
            DateTime.now().millisecondsSinceEpoch ~/ 1000 +
            (tokenData.expiresIn ?? 0);
      } else if (DateTime.now().millisecondsSinceEpoch ~/ 1000 >
          (auth.expiresAt ?? 0 + 30)) {
        // refresh token
        final res = await oAuthSrv.refreshToken(auth);
        auth.accessToken = res.accessToken;
        if (res.refreshToken != null && res.refreshToken!.isNotEmpty) {
          auth.refreshToken = res.refreshToken;
        }
        auth.expiresAt =
            DateTime.now().millisecondsSinceEpoch ~/ 1000 +
            (res.expiresIn ?? 0);
        // update auth
        await _updateAuth();
      }
      // return headers with bearer token
      return {"Authorization": "Bearer ${auth.accessToken}"};
    } else {
      // no auth
      return {};
    }
  }

  Future<int> _updateAuth() async {
    if (id != null) {
      final db = await DatabaseService.instance;
      return await db.update(
        "servers",
        {"auth": jsonEncode(auth.toMap())},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
    return 0;
    /*
    await dbSrv.update("UPDATE servers SET auth = ? WHERE id = ?", [
      jsonEncode(auth.toMap()),
      id,
    ]);
    */
  }
}
