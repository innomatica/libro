import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../model/webdav.dart';
import 'model.dart';

class DavSettingsView extends StatefulWidget {
  final DavSettingsViewModel model;
  final int? serverId;
  const DavSettingsView({
    super.key,
    required this.model,
    required this.serverId,
  });

  @override
  State<DavSettingsView> createState() => _DavSettingsViewState();
}

class _DavSettingsViewState extends State<DavSettingsView> {
  bool _create = true;
  bool _obscurePassword = true;
  WebDavAuth _auth = WebDavAuth.none();

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _serverUrlController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _issuerController = TextEditingController();
  final _audienceController = TextEditingController();
  final _redirUrlController = TextEditingController();
  final _scopeController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.serverId != null) {
      widget.model.getServer(widget.serverId!).then((server) {
        if (server != null) {
          _titleController.text = server.title;
          _serverUrlController.text = server.url;
          _auth = server.auth;
          if (_auth.method != AuthMethod.none) {
            _usernameController.text = _auth.username ?? '';
            _passwordController.text = _auth.password ?? '';
            if (_auth.method == AuthMethod.arkiv) {
              _usernameController.text = _auth.clientId ?? '';
              _issuerController.text = _auth.issuer ?? '';
              _audienceController.text = _auth.audience ?? '';
              _redirUrlController.text = _auth.redirectUrl ?? '';
              _scopeController.text = _auth.scope ?? '';
            }
          }
          setState(() {
            _create = false;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    super.dispose();
    _titleController.dispose();
    _serverUrlController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _issuerController.dispose();
    _audienceController.dispose();
    _redirUrlController.dispose();
    _scopeController.dispose();
  }

  WebDavServer _serverFromForm() {
    final server = WebDavServer(
      id: widget.serverId,
      title: _titleController.text.trim(),
      url: _serverUrlController.text.trim(),
      auth: _auth,
    );
    if (_auth.method == AuthMethod.basic) {
      server.auth.username = _usernameController.text.trim();
      server.auth.password = _passwordController.text.trim();
    } else if (_auth.method == AuthMethod.arkiv) {
      server.auth.clientId = _usernameController.text.trim();
      server.auth.issuer = _issuerController.text.trim();
      server.auth.audience = _audienceController.text.trim();
      server.auth.redirectUrl = _redirUrlController.text.trim();
      server.auth.scope = _scopeController.text.trim();
    }
    return server;
  }

  void _fillArkivData() {
    if (_auth.method == AuthMethod.arkiv) {
      _titleController.text = 'arkiv';
      _serverUrlController.text = 'https://dav.innomatic.ca/dav';
      _usernameController.text = 'ca.innomatic.libro';
      _issuerController.text = 'https://auth.innomatic.ca';
      _audienceController.text = 'https://dav.innomatic.ca';
      _scopeController.text = 'offline_access authelia.bearer.authz';
      _redirUrlController.text = 'ca.innomatic.libro://oauth/callback';
    }
  }

  String? _passwordValidator(String? value) =>
      value is String && value.trim().isNotEmpty ? null : "field required";

  String? _usernameValidator(String? value) =>
      value is String && value.trim().isNotEmpty ? null : "field required";

  String? _urlValidator(String? value) {
    if (value is String) {
      final uri = Uri.tryParse(value);
      if (uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty &&
          uri.host.contains('.')) {
        return null;
      }
    }
    return "invalid url";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.pop(),
          icon: Icon(CupertinoIcons.back),
        ),
        title: _create
            ? GestureDetector(
                onDoubleTap: _fillArkivData,
                child: Text('Register New Server'),
              )
            : Text('Update WebDAV Settings'),
      ),

      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Form(
            key: _formKey,
            child: Column(
              spacing: 16,
              children: [
                // title
                TextFormField(
                  controller: _titleController,
                  validator: _usernameValidator,
                  decoration: InputDecoration(
                    labelText: 'title',
                    hintText: 'server title',
                    // border: OutlineInputBorder(),
                  ),
                ),
                // url
                TextFormField(
                  controller: _serverUrlController,
                  validator: _urlValidator,
                  decoration: InputDecoration(
                    labelText: 'webdav url',
                    hintText: 'https://dav.example.com/dav',
                    // border: OutlineInputBorder(),
                  ),
                ),
                // auth method
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Authentication Method',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    DropdownButton(
                      // isExpanded: true,
                      value: _auth.method.name,
                      onChanged: (value) {
                        setState(() {
                          _auth.method = AuthMethod.values.byName(value!);
                        });
                      },
                      items: AuthMethod.values
                          .map(
                            (a) => DropdownMenuItem(
                              value: a.name,
                              child: Text(a.name),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
                _auth.method == AuthMethod.none
                    ? SizedBox() // no auth
                    : _auth.method == AuthMethod.arkiv
                    ? Column(
                        // authelia with PAR
                        spacing: 16,
                        children: [
                          // client id
                          TextFormField(
                            controller: _usernameController,
                            validator: _usernameValidator,
                            decoration: InputDecoration(
                              labelText: 'client ID',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          // issuer
                          TextFormField(
                            controller: _issuerController,
                            validator: _urlValidator,
                            decoration: InputDecoration(
                              labelText: 'issuer',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          // audience
                          TextFormField(
                            controller: _audienceController,
                            validator: _usernameValidator,
                            decoration: InputDecoration(
                              labelText: 'audience',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          // redirect url
                          TextFormField(
                            controller: _redirUrlController,
                            validator: _usernameValidator,
                            decoration: InputDecoration(
                              labelText: 'redirect URL',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          // scope
                          TextFormField(
                            controller: _scopeController,
                            validator: _usernameValidator,
                            decoration: InputDecoration(
                              labelText: 'scope',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          // token
                          _auth.accessToken != null
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  spacing: 16.0,
                                  children: [
                                    TextButton(
                                      child: Text("refresh token"),
                                      onPressed: () async {
                                        await widget.model.refreshToken();
                                      },
                                    ),
                                    TextButton(
                                      child: Text("delete token"),
                                      onPressed: () async {
                                        await widget.model.deleteTokens();
                                      },
                                    ),
                                  ],
                                )
                              : SizedBox(),
                        ],
                      )
                    : Column(
                        // basic auth
                        spacing: 16,
                        children: [
                          // username
                          TextFormField(
                            controller: _usernameController,
                            validator: _usernameValidator,
                            decoration: InputDecoration(
                              labelText: 'username',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          // password
                          TextFormField(
                            controller: _passwordController,
                            validator: _passwordValidator,
                            obscureText: _obscurePassword,
                            decoration: InputDecoration(
                              labelText: 'password',
                              border: OutlineInputBorder(),
                              suffixIcon: IconButton(
                                icon: _obscurePassword
                                    ? Icon(Icons.visibility)
                                    : Icon(Icons.visibility_off_outlined),
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                // Create / Update / Delete
                _create
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 16.0,
                        children: [
                          FilledButton.tonal(
                            child: Text('Create Server'),
                            onPressed: () async {
                              if (_formKey.currentState!.validate()) {
                                widget.model
                                    .createServer(_serverFromForm())
                                    .then((flag) {
                                      if (context.mounted) {
                                        flag
                                            ? Navigator.of(context).pop()
                                            : ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        widget.model.error,
                                                      ),
                                                    ),
                                                  );
                                      }
                                    });
                              }
                            },
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 16.0,
                        children: [
                          FilledButton(
                            child: Text('Update'),
                            onPressed: () async {
                              if (_formKey.currentState!.validate()) {
                                widget.model
                                    .createServer(_serverFromForm())
                                    .then((flag) {
                                      if (context.mounted) {
                                        flag
                                            ? Navigator.of(context).pop()
                                            : ScaffoldMessenger.of(context)
                                                  .showSnackBar(
                                                    SnackBar(
                                                      content: Text(
                                                        widget.model.error,
                                                      ),
                                                    ),
                                                  );
                                      }
                                    });
                              }
                            },
                          ),
                          FilledButton.tonal(
                            child: Text('Delete'),
                            onPressed: () async {
                              await widget.model.deleteServer(widget.serverId);
                              if (context.mounted) {
                                context.go('/');
                              }
                            },
                          ),
                        ],
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
