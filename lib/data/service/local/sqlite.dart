import 'package:logging/logging.dart' show Logger;
import 'package:path/path.dart' show join;
import 'package:sqflite/sqflite.dart';

const dbname = "libro";
const dbversion = 1;

const resourceSchema = """CREATE TABLE resources (
  resource_id TEXT PRIMARY KEY, 
  category TEXT NOT NULL,
  genre TEXT NOT NULL,
  title TEXT NOT NULL, 
  author TEXT NOT NULL,
  description TEXT,
  thumbnail TEXT,
  keywords TEXT,
  media_types TEXT NOT NULL,
  items TEXT NOT NULL,
  bookmark TEXT,
  server_id INTEGER,
  extra TEXT
);""";

const serverSchema = """CREATE TABLE servers (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  url TEXT NOT NULL,
  auth TEXT,
  extra TEXT
);""";

class DatabaseService {
  DatabaseService._();
  static Future<Database>? _db;
  static Future<Database> get instance => _db ??= _open();
  // ignore: unused_field
  static final _logger = Logger('DatabaseService');

  static Future<Database> _open() async {
    try {
      final path = join(await getDatabasesPath(), dbname);
      return await openDatabase(
        path,
        version: dbversion,
        onConfigure: (db) async {
          await db.rawQuery('PRAGMA busy_timeout=5000');
          await db.rawQuery('PRAGMA journal_mode=WAL');
        },
        onCreate: (db, version) async {
          await db.execute(resourceSchema);
          await db.execute(serverSchema);
        },
      );
    } catch (_) {
      _db = null;
      rethrow;
    }
  }

  static Future<Database> open() async {
    _logger.fine('open');
    return await _open();
  }

  Future<void> close() async {
    final future = _db;
    _db = null;
    if (future != null) {
      final db = await future;
      await db.close();
    }
  }

  /*
  // private constructor
  DatabaseService._internal();
  // create a private instance using the private constructor
  static final DatabaseService _instance = DatabaseService._internal();
  // return the private instance using factory constructor
  factory DatabaseService() => _instance;

  Database? _db;
  // ignore: unused_field
  final _logger = Logger('Sqlite');

  Future<Database> openAppDatabase() async {
    return _db ??= await openDatabase(
      dbname,
      version: dbversion,
      onCreate: (db, version) async {
        _logger.fine('oncreate: $db, $version');
        await db.execute(resourceSchema);
        await db.execute(serverSchema);
      },
      singleInstance: true, // Prevents multiple open connections
    );
  }

  Future<void> close() async {
    final db = await openAppDatabase();
    db.close();
  }
  */
}
