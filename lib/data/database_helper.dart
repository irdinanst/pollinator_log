import 'dart:convert';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:bcrypt/bcrypt.dart';

import '../models/sighting.dart';
import '../models/user.dart';
import 'seed_data.dart';
import 'species_info.dart';

/// The database agent: the ONLY class in the app that talks to SQLite.
/// Screens never write SQL. They call methods like
/// DatabaseHelper.instance.getSightings() and get model objects back.
///
/// Tables:
///   pollinator_groups  (Guide groups: Bee, Butterfly, ...)
///   species            -> group_name references pollinator_groups.name
///   users              (accounts from the Register screen)
///   sightings          -> species_id references species.id
///                      -> user_id    references users.id
class DatabaseHelper {
  // Singleton: one shared helper and one open database for the whole app.
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  static const _dbName = 'pollinator_log.db';
  // Version 2 (Final Project): sightings get latitude and longitude.
  static const _dbVersion = 2;

  Database? _db;

  /// Opens the database the first time it is needed, then reuses it.
  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      // SQLite ignores foreign keys unless they are switched on.
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  /// Runs ONCE, when the app is installed and the database file
  /// does not exist yet. Creates the tables and the starting rows.
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE pollinator_groups (
        name        TEXT PRIMARY KEY,
        label       TEXT NOT NULL,
        malay_name  TEXT NOT NULL,
        drawing     TEXT NOT NULL,
        diagram     TEXT,
        tint        INTEGER NOT NULL,
        examples    TEXT NOT NULL,
        tips        TEXT NOT NULL,
        sort_order  INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE species (
        id               INTEGER PRIMARY KEY AUTOINCREMENT,
        common_name      TEXT NOT NULL COLLATE NOCASE,
        scientific_name  TEXT NOT NULL DEFAULT '',
        group_name       TEXT NOT NULL REFERENCES pollinator_groups(name),
        description      TEXT NOT NULL DEFAULT '',
        drawing          TEXT,
        flower           TEXT,
        diagram          TEXT,
        emoji            TEXT,
        facts            TEXT NOT NULL DEFAULT '[]',
        body_parts       TEXT NOT NULL DEFAULT '[]',
        plants           TEXT NOT NULL DEFAULT '[]',
        UNIQUE (common_name, group_name)
      )
    ''');

    await db.execute('''
      CREATE TABLE users (
        id             INTEGER PRIMARY KEY AUTOINCREMENT,
        name           TEXT NOT NULL,
        email          TEXT NOT NULL UNIQUE COLLATE NOCASE,
        password_hash  TEXT NOT NULL,
        created_at     TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE sightings (
        id          INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id     INTEGER REFERENCES users(id) ON DELETE CASCADE,
        species_id  INTEGER NOT NULL REFERENCES species(id),
        count       INTEGER NOT NULL CHECK (count > 0),
        plant       TEXT NOT NULL,
        location    TEXT NOT NULL,
        date_time   TEXT NOT NULL,
        notes       TEXT NOT NULL DEFAULT '',
        verified    INTEGER NOT NULL DEFAULT 0,
        image_path  TEXT,
        latitude    REAL,
        longitude   REAL
      )
    ''');

    // Starting rows for the Guide and Species Detail.
    final batch = db.batch();
    for (final group in seedGroups) {
      batch.insert('pollinator_groups', group);
    }
    for (final species in seedSpecies()) {
      batch.insert('species', species);
    }
    await batch.commit(noResult: true);
  }

  /// Runs when an older database file is found (the app was updated).
  /// Adds the new columns without deleting the user's existing data.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE sightings ADD COLUMN latitude REAL');
      await db.execute('ALTER TABLE sightings ADD COLUMN longitude REAL');
    }
  }

  // ===================================================================
  // SIGHTINGS (Irdina): Create, Read, Update, Delete
  // ===================================================================

  /// The SELECT used by every sightings read: sighting columns plus
  /// the species name and group from the species table.
  static const _sightingSelect = '''
    SELECT s.*, sp.common_name, sp.scientific_name, sp.group_name
    FROM sightings s
    JOIN species sp ON sp.id = s.species_id
  ''';

  /// CREATE: saves a new sighting and returns its new id.
  Future<int> insertSighting(Sighting sighting) async {
    final db = await database;
    return db.transaction((txn) async {
      final speciesId = await _findOrCreateSpecies(txn, sighting);
      return txn.insert(
        'sightings',
        sighting.copyWith(speciesId: speciesId).toMap(),
      );
    });
  }

  /// READ: all sightings, newest first. If userId is given, only that
  /// user's sightings are returned.
  Future<List<Sighting>> getSightings({int? userId}) async {
    final db = await database;
    final rows = userId == null
        ? await db.rawQuery('$_sightingSelect ORDER BY s.date_time DESC')
        : await db.rawQuery(
            '$_sightingSelect WHERE s.user_id = ? ORDER BY s.date_time DESC',
            [userId], // the ? is filled in safely by SQLite
          );
    return rows.map(Sighting.fromMap).toList();
  }

  /// UPDATE: saves the changes to an existing sighting.
  /// Returns how many rows changed (1 if it worked).
  Future<int> updateSighting(Sighting sighting) async {
    final db = await database;
    return db.transaction((txn) async {
      final speciesId = await _findOrCreateSpecies(txn, sighting);
      return txn.update(
        'sightings',
        sighting.copyWith(speciesId: speciesId).toMap(),
        where: 'id = ?',
        whereArgs: [sighting.id],
      );
    });
  }

  /// DELETE: removes one sighting. Returns how many rows were removed.
  Future<int> deleteSighting(int id) async {
    final db = await database;
    return db.delete('sightings', where: 'id = ?', whereArgs: [id]);
  }

  /// The form lets users type any species name. If that species is
  /// already in the species table, reuse its id; if not, add it.
  Future<int> _findOrCreateSpecies(Transaction txn, Sighting s) async {
    final found = await txn.query(
      'species',
      columns: ['id'],
      where: 'common_name = ? AND group_name = ?',
      whereArgs: [s.species, s.group],
      limit: 1,
    );
    if (found.isNotEmpty) return found.first['id'] as int;

    return txn.insert('species', {
      'common_name': s.species,
      'scientific_name': s.scientificName,
      'group_name': s.group,
    });
  }

  // ===================================================================
  // USERS (Puteri): Register and Read User
  // ===================================================================

  /// CREATE: Registers a new user and saves the hashed password.
  /// Returns the new user ID, or null if the email already exists.
  Future<int?> registerUser({
    required String name,
    required String email,
    required String password,
  }) async {
    final db = await database;

    final cleanEmail = email.trim().toLowerCase();

    // Check whether this email is already registered.
    final existingUser = await db.query(
      'users',
      columns: ['id'],
      where: 'email = ?',
      whereArgs: [cleanEmail],
      limit: 1,
    );

    if (existingUser.isNotEmpty) {
      return null;
    }

    // Generate a unique salt and hash the password.
    final passwordHash = BCrypt.hashpw(
      password,
      BCrypt.gensalt(),
    );

    // Save the user and password hash into SQLite.
    final user = User(
      name: name.trim(),
      email: cleanEmail,
      passwordHash: passwordHash,
      createdAt: DateTime.now(),
    );
    return db.insert('users', user.toMap());
  }

  /// READ: Finds a registered user using their email.
  /// Returns null if the email does not exist.
  Future<User?> getUserByEmail(String email) async {
    final db = await database;

    final users = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email.trim().toLowerCase()],
      limit: 1,
    );

    if (users.isEmpty) {
      return null;
    }

    return User.fromMap(users.first);
  }

  // ===================================================================
  // SPECIES AND GUIDE (Norman): getSpeciesById, getGroups
  // Read from the species and pollinator_groups tables.
  // ===================================================================
  /// READ: all guide groups in their display order.
  Future<List<Map<String, Object?>>> getGroups() async {
    final db = await database;
    return db.query('pollinator_groups', orderBy: 'sort_order ASC');
  }

  // Join the group so newly logged species can use a group illustration.
  static const _speciesSelect = '''
    SELECT sp.*, pg.drawing AS group_drawing
    FROM species sp
    JOIN pollinator_groups pg ON pg.name = sp.group_name
  ''';

  /// READ: the actual species linked to a sighting by its foreign key.
  Future<SpeciesInfo?> getSpeciesById(int id) async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_speciesSelect WHERE sp.id = ? LIMIT 1', [id],
    );
    return rows.isEmpty ? null : _speciesFromRow(rows.first);
  }

  /// READ: supports the default detail page or a sighting without an ID.
  Future<SpeciesInfo?> getSpeciesByName(String name, String group) async {
    final db = await database;
    final rows = await db.rawQuery(
      '$_speciesSelect WHERE sp.common_name = ? AND sp.group_name = ? LIMIT 1',
      [name, group],
    );
    return rows.isEmpty ? null : _speciesFromRow(rows.first);
  }

  /// Convert SQLite values and JSON lists into the existing display model.
  SpeciesInfo _speciesFromRow(Map<String, Object?> row) {
    final facts = jsonDecode(row['facts'] as String) as List<dynamic>;
    final parts = jsonDecode(row['body_parts'] as String) as List<dynamic>;
    final plants = jsonDecode(row['plants'] as String) as List<dynamic>;
    return SpeciesInfo(
      name: row['common_name'] as String,
      scientificName: row['scientific_name'] as String,
      drawing: (row['drawing'] as String?) ?? row['group_drawing'] as String,
      flower: (row['flower'] as String?) ?? 'assets/illustrations/flower.svg',
      diagram: row['diagram'] as String?,
      emoji: row['emoji'] as String?,
      description: row['description'] as String,
      facts: [
        for (final fact in facts)
          (value: fact['value'] as String, label: fact['label'] as String),
      ],
      bodyParts: [
        for (final part in parts)
          (name: part['name'] as String, detail: part['detail'] as String),
      ],
      plants: plants.cast<String>(),
    );
  }
}
