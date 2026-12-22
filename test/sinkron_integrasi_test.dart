import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalaartha/committee.dart';
import 'package:kalaartha/models.dart';
import 'package:kalaartha/state.dart';

/// Integrasi nyata: server sinkron Rust dijalankan lokal, dua store
/// (dua perangkat) berubah bergantian dan harus saling melihat.
/// Dilewati bila binary server belum dibangun
/// (`cargo build` di mcp-server/).
void main() {
  test('dua perangkat tersinkron lewat server pendamping', () async {
    final File binary = File('mcp-server/target/debug/kalaartha-mcp');
    if (!binary.existsSync()) {
      markTestSkipped('binary kalaartha-mcp belum dibangun');
      return;
    }
    final Directory dataDir =
        await Directory.systemTemp.createTemp('kalaartha-sync-');
    const int port = 18787;
    const String token = 'token-integrasi-uji-123456';
    final Process server = await Process.start(
      binary.path,
      <String>['sync-serve', '--port', '$port'],
      environment: <String, String>{
        'KALAARTHA_SYNC_TOKEN': token,
        'KALAARTHA_SYNC_DATA_DIR': dataDir.path,
      },
    );
    addTearDown(() async {
      server.kill();
      await dataDir.delete(recursive: true);
    });
    // Tunggu server siap.
    bool ready = false;
    for (int i = 0; i < 50 && !ready; i++) {
      try {
        final HttpClient client = HttpClient();
        final HttpClientRequest request = await client.getUrl(
          Uri.parse('http://127.0.0.1:$port/health'),
        );
        request.headers.set('Authorization', 'Bearer $token');
        final HttpClientResponse response = await request.close();
        ready = response.statusCode == 200;
        client.close();
      } on Object {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
    expect(ready, isTrue, reason: 'server sinkron harus menyala');

    AppStore device(String name) {
      final AppStore store = AppStore();
      store.profileName = name;
      store.currentUserName = name;
      store.updateIntegrationSettings(
        syncMode: 'realtime',
        syncUrl: 'http://127.0.0.1:$port',
        syncToken: token,
      );
      return store;
    }

    // Perangkat A membuat acara, perangkat B restore backup-nya
    // (identitas acara sama) lalu keduanya sinkron.
    final AppStore a = device('Alya');
    a.createCommittee(
      name: 'Panitia Sinkron',
      eventName: 'Acara Sinkron',
      chairName: 'Alya',
      financePassword: 'KalaArtha2026',
    );
    if (a.activeTeams.isEmpty) a.addTeam('Panitia');
    final String backup = a.exportEventBackup()!;
    final AppStore b = device('Bima');
    final Committee? restored = b.importEventBackup(backup);
    expect(restored, isNotNull);
    expect(restored!.id, a.activeCommittee!.id);
    if (b.activeTeams.isEmpty) b.addTeam('Panitia');

    a.addTask(
      title: 'Tugas dari perangkat A',
      teamId: a.activeTeams.first.id,
      assignee: 'Alya',
      due: DateTime(2026, 11, 13),
      division: 'Acara',
    );
    expect(await a.syncNow(), contains('Tersinkron'));
    expect(await b.syncNow(), contains('Tersinkron'));
    expect(
      b.activeTasks.any((TaskItem t) => t.title == 'Tugas dari perangkat A'),
      isTrue,
      reason: 'perubahan A harus muncul di B',
    );

    b.addTask(
      title: 'Tugas dari perangkat B',
      teamId: b.activeTeams.first.id,
      assignee: 'Bima',
      due: DateTime(2026, 11, 13),
      division: 'Humas',
    );
    expect(await b.syncNow(), contains('Tersinkron'));
    expect(await a.syncNow(), contains('Tersinkron'));
    expect(
      a.activeTasks.any((TaskItem t) => t.title == 'Tugas dari perangkat B'),
      isTrue,
      reason: 'perubahan B harus muncul di A',
    );
    expect(a.syncPending, isFalse);
    expect(a.syncLastAt, isNotNull);
  });
}
