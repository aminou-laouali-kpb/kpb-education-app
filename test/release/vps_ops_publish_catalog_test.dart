import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `publish-catalog` et son entrée `hold` : une bourse dont le texte n'est pas
/// encore validé reste telle quelle en ligne, sans bloquer les autres.
///
/// Le vrai script est exécuté ; seul `docker` est faux.
const _scriptPath = '.github/scripts/vps-ops.sh';
const _workflowPath = '.github/workflows/vps-ops.yml';
const _held = 'uwc_burkina_faso_2027_forecast';

({int code, String output, List<String> catalogCalls}) _publish({
  required String dryRun,
  String? hold,
}) {
  final root = Directory.systemTemp.createTempSync('vps_ops_catalog_');
  addTearDown(() => root.deleteSync(recursive: true));
  final vps = Directory('${root.path}/vps')..createSync();
  final bin = Directory('${root.path}/bin')..createSync();
  File('${vps.path}/.env').writeAsStringSync('KPB_EEF_SPACE_ENABLED=true\n');
  File('${vps.path}/docker-compose.yml')
      .writeAsStringSync(File('docker-compose.yml').readAsStringSync());
  final log = File('${root.path}/docker.log')..writeAsStringSync('');
  final docker = File('${bin.path}/docker')
    ..writeAsStringSync('#!/usr/bin/env bash\necho "\$*" >> "\$FAKE_LOG"\n');
  Process.runSync('chmod', ['+x', docker.path]);

  final result = Process.runSync(
    'bash',
    [File(_scriptPath).absolute.path],
    environment: {
      'PATH': '${bin.path}:${Platform.environment['PATH']}',
      'VPS_PATH': vps.path,
      'ACTION': 'publish-catalog',
      'DRY_RUN': dryRun,
      if (hold != null) 'CATALOG_HOLD': hold,
      'FAKE_LOG': log.path,
    },
    includeParentEnvironment: false,
  );
  return (
    code: result.exitCode,
    output: '${result.stdout}\n${result.stderr}',
    catalogCalls: log
        .readAsLinesSync()
        .where((line) => line.contains('npm run catalog:'))
        .map((line) => line.split('npm run ').last.trim())
        .toList(),
  );
}

void main() {
  for (final (dryRun, mode) in [('true', '--dry-run'), ('false', '--apply')]) {
    test('$mode : la fiche retenue n\'est annoncée qu\'à reconcile', () {
      expect(_publish(dryRun: dryRun, hold: _held).catalogCalls, [
        'catalog:import -- $mode',
        'catalog:reconcile -- $mode --hold=$_held',
        'catalog:switch -- $mode',
      ]);
    });

    test('$mode : sans retenue, les commandes sont inchangées', () {
      for (final hold in [null, '']) {
        expect(_publish(dryRun: dryRun, hold: hold).catalogCalls, [
          'catalog:import -- $mode',
          'catalog:reconcile -- $mode',
          'catalog:switch -- $mode',
        ]);
      }
    });
  }

  test('une retenue mal formée est refusée avant toute commande', () {
    for (final hold in [
      'a b',
      "x'; rm -rf /",
      'a,,b',
      'A',
      '--apply',
      'a\nb'
    ]) {
      final run = _publish(dryRun: 'false', hold: hold);
      expect(run.code, isNot(0), reason: '« $hold »');
      expect(run.output, contains('hold n\'a pas la forme attendue'));
      expect(run.catalogCalls, isEmpty, reason: '« $hold »');
    }
  });

  test('le workflow borne « hold » pour toutes les actions, puis le transmet',
      () {
    final workflow = File(_workflowPath).readAsStringSync();
    expect(workflow, contains(r'CATALOG_HOLD: ${{ inputs.hold }}'));
    expect(workflow, contains(r"CATALOG_HOLD='${CATALOG_HOLD}' bash"));
    final check = workflow.indexOf(r'bounded hold "$CATALOG_HOLD"');
    expect(check, greaterThan(-1));
    expect(
      check,
      lessThan(workflow.indexOf(r'if [ "$ACTION" = "eef-publish" ]; then')),
      reason: 'hors de toute condition d\'action',
    );
  });
}
