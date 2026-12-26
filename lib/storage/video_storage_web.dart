import 'dart:typed_data';

import 'package:idb_shim/idb_browser.dart';

Database? _database;

Future<void> init() async {
  if (_database != null) return;

  _database = await idbFactoryWeb.open(
    'my_mate_videos',
    version: 1,
    onUpgradeNeeded: (event) {
      event.database.createObjectStore('videos');
    },
  );
}

Database get _db {
  final database = _database;

  if (database == null) {
    throw StateError('VideoStorage is not initialized.');
  }

  return database;
}

Future<void> save(String id, List<int> bytes) async {
  final txn = _db.transaction('videos', idbModeReadWrite);

  await txn.objectStore('videos').put(Uint8List.fromList(bytes), id);

  await txn.completed;
}

Future<List<int>?> read(String id) async {
  final txn = _db.transaction('videos', idbModeReadOnly);

  final result = await txn.objectStore('videos').getObject(id);

  await txn.completed;

  if (result == null) return null;

  if (result is Uint8List) return result;

  if (result is ByteBuffer) {
    return result.asUint8List();
  }

  if (result is List) {
    return List<int>.from(result);
  }

  return null;
}

Future<void> delete(String id) async {
  final txn = _db.transaction('videos', idbModeReadWrite);

  await txn.objectStore('videos').delete(id);

  await txn.completed;
}
