Future<void> init() async {}

Future<void> save(String id, List<int> bytes) async {
  throw UnsupportedError('Video storage is not supported.');
}

Future<List<int>?> read(String id) async {
  throw UnsupportedError('Video storage is not supported.');
}

Future<void> delete(String id) async {
  throw UnsupportedError('Video storage is not supported.');
}
