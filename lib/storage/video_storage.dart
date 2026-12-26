import 'video_storage_stub.dart'
    if (dart.library.io) 'video_storage_io.dart'
    if (dart.library.html) 'video_storage_web.dart'
    as platform;

class VideoStorage {
  static Future<void> init() => platform.init();

  static Future<void> save(String id, List<int> bytes) =>
      platform.save(id, bytes);

  static Future<List<int>?> read(String id) => platform.read(id);

  static Future<void> delete(String id) => platform.delete(id);
}
