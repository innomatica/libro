import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

import '../../../model/exception.dart' show NetworkException;
import '../../../model/webdav.dart';

class PushedAuthResponse {
  String pkce;
  String nonce;
  String requestUri;

  PushedAuthResponse({
    required this.pkce,
    required this.nonce,
    required this.requestUri,
  });

  @override
  String toString() =>
      {"pkce": pkce, "nonce": nonce, "requestUri": requestUri}.toString();
}

// https://datatracker.ietf.org/doc/html/rfc6749#section-5.1
class TokenXchResponse {
  String accessToken;
  String tokenType;
  String? refreshToken;
  int? expiresIn;
  String? scope;

  TokenXchResponse({
    required this.accessToken,
    required this.tokenType,
    this.refreshToken,
    this.expiresIn,
    this.scope,
  });

  @override
  String toString() => {
    "accessToken": accessToken,
    "tokenType": tokenType,
    "refreshToken": refreshToken,
    "expiresIn": expiresIn,
    "scope": scope,
  }.toString();
}

// https://datatracker.ietf.org/doc/html/rfc6749#section-5.1
class RefreshTokenResponse {
  String accessToken;
  String tokenType;
  int? expiresIn;
  String? refreshToken;
  String? scope;

  RefreshTokenResponse({
    required this.accessToken,
    required this.tokenType,
    this.expiresIn,
    this.refreshToken,
    this.scope,
  });

  @override
  String toString() => {
    "accessToken": accessToken,
    "tokenType": tokenType,
    "refreshToken": refreshToken,
    "expiresIn": expiresIn,
    "scope": scope,
  }.toString();
}

class OAuthService {
  // singleton class
  OAuthService._internal();
  static final OAuthService _instance = OAuthService._internal();
  factory OAuthService() => _instance;

  static const refreshMargin = 600; // 10 minutes
  // ignore: unused_field
  final _logger = Logger("OAuthService");

  Future<Map<String, dynamic>> fetchWellKnown(String issuer) async {
    try {
      final res = await http.get(
        Uri.parse('$issuer/.well-known/openid-configuration'),
      );

      if (res.statusCode == 200) {
        return jsonDecode(res.body);
      } else {
        throw NetworkException(
          'fetchWellKnown received unexpected status: ${res.statusCode}',
          statusCode: res.statusCode,
          extra: {'response': res.body},
        );
      }
    } catch (e) {
      _logger.severe('fetchWellKnown failed: $e');
      rethrow;
    }
  }

  // RFC9126 PAR: https://datatracker.ietf.org/doc/html/rfc9126
  // RFC7636 PKCE: https://datatracker.ietf.org/doc/html/rfc7636
  Future<PushedAuthResponse> pushedAuthRequest(WebDavAuth auth) async {
    _logger.fine('PAR with auth:${auth.toString()}');
    try {
      // check OIDC parameters
      final authEp = auth.extra?["authEp"];
      final parEp = auth.extra?["parEp"];
      final redirectUrl = auth.redirectUrl;
      final scope = auth.scope;
      final audience = auth.audience;
      final clientId = auth.clientId;
      if ([
        authEp,
        parEp,
        redirectUrl,
        scope,
        audience,
        clientId,
      ].any((e) => e == null)) {
        throw Exception(
          "pushedAuthRequest parameters invalid: authEp:$authEp,parEp:$parEp,"
          "redirectUri:$redirectUrl,scope:$scope,audience:$audience",
        );
      }

      // // in case auth header is required
      // final clientSecret = auth.password;
      // if (clientSecret == null || clientSecret.isEmpty ) {
      //   throw Exception(
      //     "pushedAuthRequest credentials invalid: id:$clientId,"
      //     "secret:$clientSecret",
      //   );
      // }
      // final credentials = base64Encode(utf8.encode('$clientId:$clientSecret'));

      // create nonce as state
      final nonce = _getRandomString();

      // create pkce (code verifier)
      // https://datatracker.ietf.org/doc/html/rfc7636/#section-4.1
      final pkce = _getRandomString(32).substring(0, 43); // remove padding

      // create code challenge with S256 encoding
      // https://datatracker.ietf.org/doc/html/rfc7636/#section-4.2
      final challenge = base64Url
          .encode(sha256.convert(utf8.encode(pkce)).bytes)
          .substring(0, 43); // remove padding

      //
      // Pushed Authorization Requests (RFC 9129:2.1)
      //
      // https://datatracker.ietf.org/doc/html/rfc9126#name-request
      //
      // with PKCE
      // https://datatracker.ietf.org/doc/html/rfc7636/#section-4.3
      //
      final res = await http.post(
        Uri.parse(parEp),
        // // in case auth header is required
        // headers: {'Authorization': 'Basic $credentials'},
        body: {
          "response_type": "code",
          "state": nonce,
          "client_id": clientId,
          "redirect_uri": redirectUrl,
          "code_challenge": challenge,
          "code_challenge_method": "S256",
          "scope": scope,
          // NOTE: audience parameter is broken at the moment
          // https://github.com/authelia/authelia/issues/12984
          // https://github.com/authelia/authelia/pull/12992
          // "audience": audience,
          // use resource instead
          "resource": audience,
        },
      );

      // PAR response
      // https://datatracker.ietf.org/doc/html/rfc9126#section-2.2
      _logger.fine('PAR response: ${res.statusCode} - ${res.body}');
      if (res.statusCode == 201) {
        // final lifetime = jsonDecode(parResp.body)['expires_in'];
        final requestUri = jsonDecode(res.body)['request_uri'];
        return PushedAuthResponse(
          pkce: pkce,
          nonce: nonce,
          requestUri: requestUri,
        );
      } else {
        throw NetworkException(
          'pushedAuthRequest received unexpected status:${res.statusCode}',
          statusCode: res.statusCode,
          extra: {'response': res.body},
        );
      }
    } catch (e) {
      _logger.severe('pushedAuthRequest failed: $e');
      rethrow;
    }
  }

  Future<TokenXchResponse> exchangeToken({
    required WebDavAuth auth,
    required String code,
    required String pkce,
  }) async {
    try {
      // check auth parameters
      final tokenEp = auth.extra!["tokenEp"];
      final redirectUrl = auth.redirectUrl;
      final audience = auth.audience;
      final clientId = auth.clientId;
      if ([tokenEp, redirectUrl, audience, clientId].any((e) => e == null)) {
        throw Exception(
          "exchangeToken parameters invalid: tokenEp:$tokenEp,"
          "redirectUri:$redirectUrl, audience:$audience, clientId:$clientId",
        );
      }
      // // in case auth header is required
      // final clientSecret = auth.clientSecret;
      // if (clientSecret == null || clientSecret.isEmpty) {
      //   throw Exception(
      //     "exchangeToken credentials invalid: id:$clientId, secret:$clientSecret",
      //   );
      // }
      // final credentials = base64Encode(utf8.encode('$clientId:$clientSecret'));

      //
      // Access Token Exchange (RFC 6749:4.1)
      //
      // https://datatracker.ietf.org/doc/html/rfc6749#section-4.1.3
      //
      // with PKCE
      // https://datatracker.ietf.org/doc/html/rfc7636/#section-4.5
      //
      final res = await http.post(
        Uri.parse(tokenEp),
        // // incase auth header is required
        // headers: {'Authorization': 'Basic $credentials'},
        body: {
          "grant_type": "authorization_code",
          "code": code,
          "redirect_uri": redirectUrl,
          "client_id": clientId,
          "code_verifier": pkce,
          // NOTE: audience parameter is broken at the moment
          // https://github.com/authelia/authelia/issues/12984
          // https://github.com/authelia/authelia/pull/12992
          // "audience": audience,
          // use resource instead
          "resource": audience,
        },
      );
      // expected response
      // https://datatracker.ietf.org/doc/html/rfc6749#section-4.1.4
      // {
      //   "access_token":"authelia_at_...",
      //   "expires_in": 3599,
      //   "refresh_token":"authelia_rt_...",
      //   "scope": "offline_access authelia.bearer.authz",
      //   "token_type": "bearer"
      // }
      _logger.fine('token response:${res.statusCode} - ${res.body}');
      if (res.statusCode == 200) {
        // save token data
        final tokenData = (jsonDecode(res.body) as Map);
        return TokenXchResponse(
          accessToken: tokenData["access_token"],
          tokenType: tokenData['token_type'],
          refreshToken: tokenData['refresh_token'],
          expiresIn: tokenData["expires_in"],
          scope: tokenData["scope"],
        );
      } else {
        throw NetworkException(
          'exchangeToken received unexpected status:${res.statusCode}',
          statusCode: res.statusCode,
          extra: {'response': res.body},
        );
      }
    } catch (e) {
      _logger.severe('exchangeToken failed: $e');
      rethrow;
    }
  }

  Future<RefreshTokenResponse> refreshToken(WebDavAuth auth) async {
    try {
      final tokenEp = auth.extra?['tokenEp'];
      final refreshToken = auth.refreshToken;
      final expiresAt = auth.expiresAt;
      final clientId = auth.clientId;
      if ([tokenEp, refreshToken, expiresAt, clientId].any((e) => e == null)) {
        throw Exception(
          "refreshToken parameters invalid: tokenEp:$tokenEp,"
          "refreshToken:$refreshToken,expiresAt:$expiresAt,clientId:$clientId",
        );
      }
      // // in case auth header is required
      // final clientSecret = auth.password;
      // if (clientSecret == null || clientSecret.isEmpty ) {
      //   throw Exception(
      //     "pushedAuthRequest credentials invalid: id:$clientId,"
      //     "secret:$clientSecret",
      //   );
      // }
      // final credentials = base64Encode(utf8.encode('$clientId:$clientSecret'));

      //
      // Refresh Token
      // https://datatracker.ietf.org/doc/html/rfc6749#section-6
      //
      final res = await http.post(
        Uri.parse(auth.extra!['tokenEp']),
        // // in case auth header is required
        // headers: {'Authorization': 'Basic $credentials'},
        body: {
          'client_id': clientId,
          'grant_type': 'refresh_token',
          'refresh_token': auth.refreshToken,
          "scope": auth.scope,
        },
      );
      // https://datatracker.ietf.org/doc/html/rfc6749#section-5.1
      // {
      //   "access_token":"authelia_at_...",
      //   "expires_in": 3599,
      //   "refresh_token":"authelia_rt_...",
      //   "scope": "offline_access authelia.bearer.authz",
      //   "tokey_type": "bearer"
      // }
      _logger.fine('refresh response:${res.statusCode} -${res.body}');
      if (res.statusCode == 200) {
        final tokenData = (jsonDecode(res.body) as Map);
        return RefreshTokenResponse(
          accessToken: tokenData["access_token"],
          tokenType: tokenData["token_type"],
          expiresIn: tokenData["expires_in"],
          refreshToken: tokenData["refresh_token"],
          scope: tokenData["scope"],
        );
      } else {
        throw NetworkException(
          'refreshToken received unexpected status:${res.statusCode}',
          statusCode: res.statusCode,
          extra: {'response': res.body},
        );
      }
    } catch (e) {
      _logger.severe('refreshToken failed: $e');
      rethrow;
    }
    // check auth parameters
  }

  String _getRandomString([int size = 16]) {
    return base64Url
        .encode(List<int>.generate(size, (_) => Random.secure().nextInt(256)))
        .replaceAll("=", "");
  }
}
