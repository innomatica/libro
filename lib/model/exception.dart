class DatabaseException implements Exception {
  final String message;
  const DatabaseException(this.message);

  @override
  String toString() => 'DatabaseException: $message';
}

class NetworkException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? extra;
  const NetworkException(this.message, {this.statusCode, this.extra});

  @override
  String toString() => 'NetworkException: $message';
}

class StorageException implements Exception {
  final String message;
  const StorageException(this.message);

  @override
  String toString() => 'StorageException: $message';
}
