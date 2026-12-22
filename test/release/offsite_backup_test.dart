import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// La copie des sauvegardes hors du serveur (22/12/2026).
///
/// Les sauvegardes vivaient sur le disque de la base : perdre le VPS perdait
/// tout. Ces tests tiennent ce qui rend la copie utile le jour d'un accident :
/// elle ne propage jamais un effacement, elle ne part pas en clair, et une
/// configuration incomplète se voit.
void main() {
  const scriptPath = 'backend/scripts/offsite-backup.sh';
  final script = File(scriptPath).readAsStringSync();
  final code = script
      .split('\n')
      .where((line) => !line.trimLeft().startsWith('#'))
      .join('\n');
  final compose = File('docker-compose.yml').readAsStringSync();
  final start = compose.indexOf('  backup-offsite:\n');
  final service = compose.substring(
    start,
    compose.indexOf('\n  admin:\n', start),
  );

  test('copie, jamais de miroir : rien ne s\u2019efface à distance', () {
    for (final forbidden in [
      'rclone sync',
      'command=sync',
      'rclone move',
      'command=move',
      'rclone delete',
      'rclone purge',
      '--delete',
    ]) {
      expect(code, isNot(contains(forbidden)), reason: forbidden);
    }
    expect(code, contains('--immutable'));
    expect(code, contains('command=cryptcheck'));
  });

  test('le service lit les sauvegardes, isolé de la base, éteint par défaut',
      () {
    expect(service, contains('- ./backups:/backups:ro'));
    expect(service, contains('profiles: ["offsite"]'));
    expect(service, isNot(contains('- internal')));
    // Une variable exigée ici bloquerait TOUTES les commandes compose, y
    // compris celles de l'API, sur un serveur où la copie n'est pas réglée.
    expect(service, isNot(contains(':?')));
  });

  test('configuration incomplète : refus explicite, sans dire le secret', () {
    ProcessResult run(Map<String, String> environment) => Process.runSync(
          'sh',
          [scriptPath, 'once'],
          environment: environment,
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        );

    final empty = run({});
    expect(empty.exitCode, 2);
    expect(empty.stdout, contains('KPB_OFFSITE_BUCKET'));
    expect(empty.stdout, contains('KPB_OFFSITE_PASSPHRASE'));

    final short = run({
      'OFFSITE_BUCKET': 'b',
      'OFFSITE_PASSPHRASE': 'trop-courte',
      'RCLONE_CONFIG_OFFSITE_ENDPOINT': 'http://127.0.0.1:9',
      'RCLONE_CONFIG_OFFSITE_ACCESS_KEY_ID': 'k',
      'RCLONE_CONFIG_OFFSITE_SECRET_ACCESS_KEY': 's',
    });
    expect(short.exitCode, 2);
    expect(short.stdout, contains('at least 20 characters'));
    expect('${short.stdout}${short.stderr}', isNot(contains('trop-courte')));
  });

  test('copie demandée dans .env mais service absent : la surveillance échoue',
      () {
    final root = Directory.systemTemp.createTempSync('kpb-offsite-');
    addTearDown(() => root.deleteSync(recursive: true));
    final bin = Directory('${root.path}/bin')..createSync();
    // Un Docker où seul `db-backup` existe.
    File('${bin.path}/docker').writeAsStringSync('''
#!/bin/sh
case "\$*" in
  *backup-offsite*) ;;
  *"ps -q db-backup"*) echo abc ;;
  *State.Status*) echo running ;;
esac
''');
    Process.runSync('chmod', ['+x', '${bin.path}/docker']);
    Directory('${root.path}/backups').createSync();
    final dump = List.generate(4000, (i) => 'ligne $i ${i * 7919 % 9973}');
    dump.add('-- PostgreSQL database dump complete');
    File('${root.path}/backups/kpb-kpb-20261222-030000Z.sql.gz')
        .writeAsBytesSync(gzip.encode(utf8.encode(dump.join('\n'))));

    ProcessResult check() => Process.runSync(
          'bash',
          [File('scripts/check-backup-freshness.sh').absolute.path],
          workingDirectory: root.path,
          environment: {'PATH': '${bin.path}:${Platform.environment['PATH']}'},
          stdoutEncoding: utf8,
          stderrEncoding: utf8,
        );

    // Pas demandée (la production d'aujourd'hui) : dit, sans échouer.
    File('${root.path}/.env').writeAsStringSync('KPB_OFFSITE_BUCKET=\n');
    final absent = check();
    expect(absent.exitCode, 0, reason: '${absent.stderr}');
    expect(absent.stdout, contains('offsite_copy=NOT CONFIGURED'));

    File('${root.path}/.env').writeAsStringSync('KPB_OFFSITE_BUCKET=copies\n');
    final broken = check();
    expect(broken.exitCode, 1);
    expect(broken.stderr, contains('backup-offsite'));
  });
}
