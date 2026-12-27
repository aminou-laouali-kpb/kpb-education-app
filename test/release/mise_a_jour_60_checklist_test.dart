// La checklist de la 60 : version marketing 2.3.2 (la 2.3.1 est en vente),
// numéro 60, mise à jour d'entretien sans aucun changement natif. On verrouille
// ce qui, une fois faux, coûte un numéro de build ou envoie une build qui ment.
//
// Contexte (26/12/2026) : la 59 est en vente (archive `8912c535`). La production
// sert les cours (`courses` ouvert) et les listes de refus de visa étudiant.
// Couplage `requires-new`, comme la 59 : la production sert exactement RELEASE.
//
// L'état de la ligne `60` du registre (avant l'archive, puis après l'envoi) est
// gardé par `build_number_test.dart`, qui accepte les deux : ce test-ci n'a pas
// à changer le jour de l'envoi.
//
// Ce test lit les documents et le code ; il ne lance aucune commande (elles
// touchent les boutiques et la production).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _path = 'docs/mise-a-jour-60-checklist.md';
const _packPath = 'docs/release-60-store-pack.md';
const _qaPath = 'docs/device-qa-build60.md';

/// L'archive de la 59, point de départ de tous les écarts.
const _archive59 = '8912c535';

/// La dernière migration de la 59, et la seule venue depuis.
const _lastMigration59 = '20261204120000_course_pending_access';
const _migration60 = '20261222120000_case_contact_tracking';

/// Les fonctions que les notes de revue disent fermées. La même liste doit se
/// retrouver aux étapes 2 et 8 de la checklist : une clé oubliée là-bas, et la
/// build part en revue avec une fonction ouverte que les notes disent éteinte.
const _offAtReview = [
  'scholarshipMatch',
  'onboardingV2',
  'eefHelpBubble',
  'eefPrivateSchools',
  'referralOnboardingCode',
  'referralLeaderboard',
  'community',
  'assistBridge',
  'newScholarshipAlerts',
  'dailyContent',
  'caseMessaging',
];

const _appleLimit = 4000;
const _minMargin = 50;
const _playLimit = 500;

String _read(String path) => File(path).readAsStringSync();

String _flat(String text) => text.replaceAll(RegExp(r'\s+'), ' ');

List<String> _blocks(String doc) => RegExp(r'```[a-z]*\n(.*?)```', dotAll: true)
    .allMatches(doc)
    .map((m) => m.group(1)!)
    .toList();

String _section(String doc, String headingStart) {
  final start = doc.indexOf(headingStart);
  if (start == -1) {
    throw TestFailure('la section « $headingStart » a disparu');
  }
  final rest = doc.substring(start + headingStart.length);
  final end = rest.indexOf(RegExp(r'^## ', multiLine: true));
  return end == -1 ? rest : rest.substring(0, end);
}

({String name, String build}) _pubspec() {
  final m = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
    multiLine: true,
  ).firstMatch(_read('pubspec.yaml'))!;
  return (name: m.group(1)!, build: m.group(2)!);
}

String _expected(String script, String variable) =>
    RegExp('^$variable="([^"]*)"', multiLine: true)
        .firstMatch(_read(script))!
        .group(1)!;

int _utf8Length(String s) => s.runes.fold<int>(0, (n, r) {
      if (r <= 0x7f) return n + 1;
      if (r <= 0x7ff) return n + 2;
      if (r <= 0xffff) return n + 3;
      return n + 4;
    });

String _thousands(int n) {
  final s = n.toString();
  if (s.length <= 3) return s;
  return '${s.substring(0, s.length - 3)} ${s.substring(s.length - 3)}';
}

void main() {
  group('La checklist de la 60', () {
    final doc = _read(_path);
    final flat = _flat(doc);

    test('porte la version 2.3.2 (60), et les préflights l\'attendent', () {
      final shipping = _pubspec();
      expect(shipping.build, '60');
      expect(shipping.name, '2.3.2');
      for (final needle in [
        '2.3.2 (60)',
        'version: 2.3.2+60',
        '`FLUTTER_BUILD_NAME=2.3.2` et `FLUTTER_BUILD_NUMBER=60`',
        'Préflight iOS OK — 2.3.2 (60)',
        'Préflight Android OK — 2.3.2 (60)',
        '../kpb-release-60',
        'ITMS-90062',
      ]) {
        expect(doc, contains(needle));
      }
      for (final stale in [
        'FLUTTER_BUILD_NUMBER=59',
        'Préflight iOS OK — 2.3.1',
        'Préflight Android OK — 2.3.1',
        '../kpb-release-59',
        'EXPECTED_BUILD="59"',
        'EXPECTED_VERSION_CODE="59"',
        '-f backend_coupling=tolerates-old',
      ]) {
        expect(doc.contains(stale), isFalse,
            reason: 'la checklist de la 60 contient encore « $stale »');
      }
      const ios = 'scripts/preflight-ios-archive.sh';
      const android = 'scripts/preflight-android-aab.sh';
      expect(_expected(ios, 'EXPECTED_BUILD'), '60');
      expect(_expected(ios, 'EXPECTED_VERSION'), '2.3.2');
      expect(_expected(android, 'EXPECTED_VERSION_CODE'), '60');
      expect(_expected(android, 'EXPECTED_VERSION_NAME'), '2.3.2');
      // Les messages d'erreur du préflight iOS renvoient à CETTE checklist.
      expect(_read(ios), contains('docs/mise-a-jour-60-checklist.md, étape 4'));
      expect(_read(ios), isNot(contains('docs/mise-a-jour-59-checklist.md')));
    });

    test('RELEASE est un marqueur à renseigner, jamais un SHA inventé', () {
      expect(doc, contains('export RELEASE=<SHA>'));
      expect(RegExp(r'\b[0-9a-f]{40}\b').hasMatch(doc), isFalse,
          reason: 'un SHA complet figure dans la checklist : inventé ?');
    });

    test('aucun secret n\'est écrit dans les papiers de la 60', () {
      final secrets = <String, RegExp>{
        'clé PostHog': RegExp(r'phc_[A-Za-z0-9]{20,}'),
        'clé privée': RegExp(r'-----BEGIN [A-Z ]*PRIVATE KEY'),
        'jeton GitHub': RegExp(r'\bgh[pousr]_[A-Za-z0-9]{20,}'),
        'compte de service': RegExp(r'"private_key"'),
        'empreinte figée': RegExp(r'\b[0-9A-Fa-f]{64}\b'),
      };
      for (final paper in [_path, _packPath, _qaPath]) {
        secrets.forEach((name, re) {
          expect(re.hasMatch(_read(paper)), isFalse,
              reason: '$paper contient : $name');
        });
      }
    });

    test('§0.3 : les PR attendues, et la seule ligne version de pubspec', () {
      final step = _section(doc, '### 0.3');
      expect(step,
          contains('git --no-pager log --oneline --first-parent $_archive59'));
      final list = RegExp(
        r'--first-parent 8912c535\.\.\x22\$\{RELEASE:\?\}\x22([\s\S]*?)et rien d.autre',
      ).firstMatch(_flat(step))!.group(1)!;
      for (final pr in [
        '#441', '#442', '#446', '#447', '#448', '#449', '#450', //
        '#451', '#452', '#453', '#454', '#455', '#456', '#457', '#458', //
        '#459', '#460', '#428',
      ]) {
        expect(list, contains(pr), reason: '$pr absente de la liste du §0.3');
      }
      final expected = RegExp(r'```text\n([\s\S]*?)\n```')
          .firstMatch(step)!
          .group(1)!
          .split('\n');
      expect(expected, ['-version: 2.3.1+59', '+version: 2.3.2+60']);
      expect(
          step,
          contains(
              'git diff --quiet $_archive59 "\${RELEASE:?}" -- pubspec.lock '
              'ios android assets && echo'));
      expect(step, contains('pubspec_overrides.yaml'));
    });

    test('requires-new : la production sert exactement RELEASE', () {
      for (final heading in ['### 0.3', '## 2. Vérifications']) {
        expect(
          _section(doc, heading),
          contains('test -n "\$PROD" && '
              'test "\$PROD" = "\${RELEASE:0:\${#PROD}}" && echo'),
          reason: '$heading ne compare plus la production à RELEASE',
        );
      }
      expect(flat, contains('**Couplage backend : `requires-new`**'));
      expect(
          flat,
          contains(
              '**plus rien ne se fusionne sur `main` et plus rien ne se déploie**'));
      expect(
          flat,
          contains(
              '**Ne déployer aucun autre commit avant la fin du préflight.**'));
      // Le repli qui rend `tolerates-old` possible existe dans l'app.
      expect(_read('lib/app/core/models/student_visa_restriction.dart'),
          contains('final byDestination = {...fallback._byDestination};'));
    });

    // Le Terminal du Mac (zsh interactif) ne connaît pas les commentaires tant
    // que `interactivecomments` n'est pas posé : `git status --porcelain   # rien
    // à afficher` cherche des fichiers nommés « # », « rien »… et se tait, même
    // si la copie est sale. Constaté le 26/12/2026 sur les commandes de la 59.
    test('les commandes se collent telles quelles, sans commentaire', () {
      final commands = RegExp(r'```bash\n([\s\S]*?)```')
          .allMatches(doc)
          .map((m) => m.group(1)!)
          .toList();
      expect(commands.length, greaterThan(20));
      for (final block in commands) {
        for (final line in block.split('\n')) {
          // `${#PROD}` et le motif entre apostrophes ne sont pas des
          // commentaires : on les retire avant de chercher un « # » isolé.
          final bare = line.replaceAll(RegExp(r"'[^']*'"), "''");
          expect(RegExp(r'(^|\s)#').hasMatch(bare), isFalse,
              reason: 'un commentaire dans une commande à coller : « $line »');
          // L'afficheur de git avalerait les lignes collées à sa suite.
          expect(RegExp(r'\bgit (log|diff --stat)').hasMatch(line), isFalse,
              reason: 'ajouter --no-pager : « $line »');
        }
      }
    });

    // Une vérification doit s'afficher quand elle réussit : le silence, c'est
    // l'échec. Et une réponse vide du serveur ne doit jamais valoir « OK ».
    test('une vérification muette ou vide n\'est jamais prise pour un succès',
        () {
      expect(
          RegExp(r'&&\s*git status --porcelain\s*$', multiLine: true)
              .hasMatch(doc),
          isFalse);
      const clean = 'test -n "\$RELEASE" && '
          'test "\$(git rev-parse HEAD)" = "\$RELEASE" && '
          'test -z "\$(git status --porcelain)" && '
          'echo "copie propre de RELEASE : OK"';
      expect(_section(doc, '## 2. Vérifications'), contains(clean));
      expect(_section(doc, '## 4. iOS'), contains(clean));
      final prod = RegExp(r'test "\$PROD" = ').allMatches(doc).length;
      final guarded = RegExp(r'test -n "\$PROD" && test "\$PROD" = ')
          .allMatches(doc)
          .length;
      expect(prod, greaterThanOrEqualTo(2));
      expect(guarded, prod);
      // `RELEASE` n'existe pas encore à l'étape 1 : elle compare à `main`.
      expect(_section(doc, '## 1. Serveur'), isNot(contains(r'$RELEASE')));
      expect(_section(doc, '## 1. Serveur'), isNot(contains(r'${RELEASE')));
      // Le dépôt a changé de propriétaire : `gh` doit savoir où il est.
      expect(_section(doc, '### 0.3'),
          contains('export GH_REPO=aminou-laouali-kpb/kpb-education-app'));
    });

    // `RELEASE` ne vaut que dans la fenêtre où on l'a tapé. Vide, `gh run list
    // --commit ""` ignore le filtre et montre les CI d'un autre commit.
    test('une commande refuse de partir quand RELEASE est vide', () {
      for (final block in RegExp(r'```bash\n([\s\S]*?)```')
          .allMatches(doc)
          .map((m) => m.group(1)!)) {
        for (final line in block.split('\n')) {
          if (!line.contains(r'"$RELEASE"')) continue;
          expect(
              line.contains(r'test -n "$RELEASE" && ') ||
                  line.contains(r"printf '%s' "),
              isTrue,
              reason: r'écrire "${RELEASE:?}" : ' '« $line »');
        }
      }
    });

    test('une seule migration depuis la 59, nommée, additive', () {
      final after = Directory('backend/prisma/migrations')
          .listSync()
          .whereType<Directory>()
          .map((d) => d.uri.pathSegments.where((p) => p.isNotEmpty).last)
          .where((n) => n.compareTo(_lastMigration59) > 0)
          .toList();
      expect(after, [_migration60],
          reason: 'une migration de plus : la nommer à l\'étape 1');
      expect(_section(doc, '## 1. Serveur'), contains(_migration60));
      final sql = _read('backend/prisma/migrations/$_migration60/migration.sql')
          .split('\n')
          .where((l) => !l.trim().startsWith('--'))
          .join('\n')
          .toUpperCase();
      for (final destructive in [
        'DROP TABLE',
        'DROP COLUMN',
        'DELETE FROM',
        'TRUNCATE',
      ]) {
        expect(sql, isNot(contains(destructive)));
      }
    });

    test('le préflight : requires-new, ref, dérogation après la preuve', () {
      final blocks = _blocks(doc);
      final launches = blocks
          .where((b) => b.contains('gh workflow run release-preflight.yml'))
          .toList();
      expect(launches, hasLength(1));
      final command = launches.single.replaceAll(RegExp(r'\\\s*\n\s*'), ' ');
      for (final part in [
        '--ref main',
        r'-f ref="${RELEASE:?}"',
        '-f backend_coupling=requires-new',
        '-f require_24h_stability=false',
      ]) {
        expect(command, contains(part));
      }
      final proof = blocks
          .indexWhere((b) => b.contains('gh run list --workflow uptime.yml'));
      expect(proof, isNot(-1));
      expect(proof, lessThan(blocks.indexOf(launches.single)));
      expect(flat, contains('n\'est PAS une preuve'));
      // Le contrôle de la sauvegarde n'a pas de lancement manuel : si on lui en
      // donne un, l'étape 5 doit le dire.
      expect(_flat(_section(doc, '## 5. Préflight')),
          contains('**n\'a pas de bouton de lancement**'));
      expect(_read('.github/workflows/backup-readiness.yml'),
          isNot(contains('workflow_dispatch:')));
    });

    test('la clé PostHog se saisit seule, et l\'IPA exportée est contrôlée',
        () {
      final blocks = _blocks(doc);
      final readers = blocks.where((b) => b.contains('read -rs POSTHOG_API'));
      expect(readers, isNotEmpty);
      for (final block in readers) {
        expect(block, isNot(contains('flutter build')));
      }
      final build = blocks.indexWhere((b) =>
          b.contains('flutter build ios --release') &&
          b.contains('--dart-define=POSTHOG_API_KEY='));
      final only = blocks.indexWhere((b) => b.contains('--posthog-only'));
      expect(build, isNot(-1));
      expect(only, greaterThan(build));
      final ios = _section(doc, '## 4. iOS');
      expect(
          ios,
          contains('scripts/preflight-ios-archive.sh --xcconfig '
              'ios/Flutter/Generated.xcconfig --app "\${D:?}/Payload/Runner.app"'));
      // Un dossier neuf à chaque fois : jamais l'app d'un contrôle précédent.
      expect(ios, contains(r'D=$(mktemp -d) && unzip -q "${IPA:?}" -d "$D"'));
      expect(_flat(ios),
          contains('Pas d\'envoi direct depuis l\'Organizer sans ce contrôle'));
      // Aucun autre define : les drapeaux sont serveur.
      expect(RegExp(r'--dart-define=KPB_EEF').hasMatch(doc), isFalse);
    });

    test('les anciens AAB sont interdits d\'import, nommés', () {
      final android = _section(doc, '## 3. Android');
      expect(android, contains('NE PAS importer'));
      for (final run in [
        '47913254544',
        '42491189220',
        '37322572087',
        '36945000021',
      ]) {
        expect(android, contains(run));
      }
      expect(android, contains('de la 56 ou de la 57'));
    });

    test('chaque étape de distribution porte son 🔒', () {
      for (final heading in [
        '## 1. Serveur',
        '## 3. Android',
        '## 4. iOS',
        '## 6. Recette',
        '## 8. Soumettre',
      ]) {
        final line = doc
            .split('\n')
            .firstWhere((l) => l.startsWith(heading), orElse: () => '');
        expect(line, contains('🔒'), reason: '« $heading » n\'a plus 🔒');
      }
      expect(
          _flat(doc.replaceAll('\n> ', '\n')),
          contains('aucune ne se fait sans le feu vert explicite du '
              'propriétaire'));
    });

    test('les fonctions dites fermées à la revue sont vérifiées partout', () {
      final start = _section(doc, '## 2. Vérifications');
      final submit = _section(doc, '## 8. Soumettre');
      final server =
          _read('backend/src/modules/config/app-config.controller.ts');
      for (final flag in _offAtReview) {
        expect(start, contains(flag), reason: '$flag absent de l\'étape 2');
        expect(RegExp('\\b$flag\\b').hasMatch(server), isTrue,
            reason: '$flag n\'est plus servi par le serveur');
        if (!flag.startsWith('referral')) {
          expect(submit, contains('`$flag=false`'),
              reason: '$flag absent de l\'étape 8');
        }
      }
      expect(submit, contains('les trois drapeaux du parrainage à `false`'));
      expect(submit, contains('`courses=true`'));
      // Les actions de fermeture citées existent.
      final workflow = _read('.github/workflows/vps-ops.yml');
      final actions = RegExp(r'`([a-z0-9-]+-(?:off|shadow|set))`')
          .allMatches(doc)
          .map((m) => m.group(1)!)
          .toSet();
      expect(actions, hasLength(greaterThanOrEqualTo(12)));
      for (final action in actions) {
        expect(workflow, contains('          - $action\n'),
            reason: 'l\'action VPS « $action » n\'existe pas');
      }
    });

    test('avant de soumettre : la 60, et les listes de visa relues', () {
      final submit = _flat(_section(doc, '## 8. Soumettre'));
      expect(submit, contains('rattacher la build **`60`** — jamais la 59'));
      expect(submit, contains('**relire les quatre listes de refus de visa**'));
      expect(submit, contains('**compte de démonstration**'));
      expect(submit, contains('Phased release for automatic updates'));
    });

    test('les chemins cités par les papiers de la 60 existent', () {
      final re = RegExp(
        r'`((?:docs|scripts|test|lib|backend|web|\.github)/'
        r'[A-Za-z0-9_./-]+\.[a-z]+)`',
      );
      final links = <String>{
        for (final paper in [_path, _packPath, _qaPath])
          ...re.allMatches(_read(paper)).map((m) => m.group(1)!),
      };
      expect(links, containsAll([_path, _packPath, _qaPath]));
      for (final link in links) {
        expect(File(link).existsSync(), isTrue,
            reason: 'les papiers de la 60 citent `$link`, qui n\'existe pas');
      }
    });
  });

  group('Pack de soumission de la build 60', () {
    final pack = _read(_packPath);
    final block = RegExp(r'```\n(SIGN-IN\n.*?)\n```', dotAll: true)
        .firstMatch(pack)!
        .group(1)!;

    test('les notes de revue tiennent sous 4 000 caractères, décompte exact',
        () {
      expect(block.length, lessThanOrEqualTo(_appleLimit - _minMargin));
      expect(_utf8Length(block), lessThanOrEqualTo(_appleLimit));
      final stamp = RegExp(
        r'<!-- notes-for-review: chars=(\d+) bytes=(\d+) reserve=(\d+) -->',
      ).firstMatch(pack)!;
      expect(int.parse(stamp.group(1)!), block.length);
      expect(int.parse(stamp.group(2)!), _utf8Length(block));
      expect(int.parse(stamp.group(3)!), 0);
      expect(pack, contains('${_thousands(block.length)} caractères'));
      expect(RegExp(r'<[A-Z]+>').hasMatch(block), isFalse,
          reason: 'un marqueur reste à remplir dans le texte à coller');
    });

    test('elles déclarent les cours ouverts et chaque fonction fermée', () {
      expect(block, contains('COURSES (flag courses, ON at review time)'));
      expect(block, contains('no price is shown in the app'));
      // L'app est en français seulement : la personne qui relit chez Apple
      // cherche à l'écran ce que les notes citent.
      expect(block, contains('"Mes suivis"'));
      expect(pack, isNot(contains('My follows')));
      final off = block.indexOf('OFF at review time');
      expect(off, isNot(-1));
      for (final flag in _offAtReview) {
        expect(block.indexOf('features.$flag'), greaterThan(off),
            reason: '$flag n\'est pas déclaré « OFF at review time »');
      }
      // Existent dans l'app, fermés, et jamais déclarés : le pack le dit.
      for (final flag in ['publicImpactStats', 'successLab']) {
        expect(block.contains(flag), isFalse);
        expect(_section(pack, '**Jamais ouvrir sans l\'avoir déclaré**'),
            contains(flag));
      }
    });

    test('elles disent ce que devient la nationalité choisie', () {
      expect(
          block,
          contains('it stays on the device and is never stored, sent or '
              'written in the simulator\'s PDF'));
      // La politique de confidentialité dit la même chose, dans l'app et sur le
      // web : sinon l'une des trois ment.
      for (final policy in [
        'lib/app/core/translations/app_translations_fr.dart',
        'web/public/confidentialite.html',
      ]) {
        expect(
            _read(policy).replaceAll(r"\'", '\''),
            contains(
                'Ce choix reste sur votre téléphone : il n\'est ni envoyé, ni '
                'enregistré'),
            reason: policy);
      }
    });

    test('les notes Google Play tiennent sous 500 caractères', () {
      for (final lang in ['FR', 'EN']) {
        final play = RegExp(
          '\\*\\*Google Play — $lang \\(500 caractères au plus\\)\\*\\*\n'
          '```\n(.*?)\n```\nDécompte : \\*\\*(\\d+) caractères\\*\\*',
          dotAll: true,
        ).firstMatch(pack)!;
        expect(play.group(1)!.length, lessThanOrEqualTo(_playLimit));
        expect(int.parse(play.group(2)!), play.group(1)!.length,
            reason: 'le décompte Google Play $lang est faux');
      }
    });

    test('elles annoncent les corrections visibles, et elles seules', () {
      final blocks = RegExp(r'```\n(.*?)\n```', dotAll: true)
          .allMatches(_section(pack, '## 2. Notes de version'))
          .map((m) => m.group(1)!)
          .toList();
      expect(blocks, hasLength(4));
      for (final block in blocks) {
        expect(block, contains('euro'));
        // Ces deux défauts n'ont jamais été sur une version en vente.
        for (final unseen in ['VoiceOver', 'TalkBack', 'écran', 'record']) {
          expect(block, isNot(contains(unseen)));
        }
      }
    });

    test('les notes de version n\'annoncent aucune fonction fermée', () {
      final notes = _section(pack, '## 2. Notes de version');
      for (final closed in [
        'messagerie',
        'communauté',
        'parrain',
        'concours',
        'Mes 10 bourses',
        '☰ ',
      ]) {
        final text = RegExp(r'```\n(.*?)\n```', dotAll: true)
            .allMatches(notes)
            .map((m) => m.group(1)!)
            .join('\n');
        expect(text.contains(closed), isFalse, reason: closed);
      }
    });
  });

  group('Fiche de recette de la build 60', () {
    final qa = _read(_qaPath);
    final ids = RegExp(r'^\| ([A-Za-z]+-\d+) \|', multiLine: true)
        .allMatches(qa)
        .map((m) => m.group(1)!)
        .toList();

    test('les numéros sont uniques et continus par préfixe', () {
      expect(ids.toSet().length, ids.length);
      for (final prefix in [
        'Nouveau',
        'Socle',
        'HorsLigne',
        'Push',
        'Lecteur',
        'Boutique',
      ]) {
        final numbers = ids
            .where((id) => id.startsWith('$prefix-'))
            .map((id) => int.parse(id.split('-').last))
            .toList();
        expect(numbers, isNotEmpty, reason: 'aucun cas $prefix-');
        expect(numbers, List<int>.generate(numbers.length, (i) => i + 1),
            reason: '$prefix- doit être numéroté 1, 2, 3… sans trou');
      }
    });

    test('elle dit ce qui n\'est pas une preuve, et l\'état des défauts', () {
      expect(
          _flat(qa),
          contains(
              '**Ce n\'est pas la build des boutiques, et ce n\'est pas une '
              'preuve sur téléphone.**'));
      final defects = _section(qa, '## 2. Défauts trouvés');
      final numbers = RegExp(r'^\| (\d+) \|', multiLine: true)
          .allMatches(defects)
          .map((m) => int.parse(m.group(1)!))
          .toList();
      expect(numbers, List<int>.generate(18, (i) => i + 1));
      // Chaque ligne dit ce qu'elle est devenue. Le titre, la checklist, le pack
      // et le registre nomment le seul défaut ouvert : un état changé dans le
      // tableau doit l'être partout.
      List<String> inState(String state) =>
          RegExp('^\\| (\\d+) \\|.*\\*\\*(?:$state)', multiLine: true)
              .allMatches(defects)
              .map((m) => m.group(1)!)
              .toList();
      expect(inState('À décider'), ['18']);
      expect(inState('Corrigé|Réglé'), hasLength(numbers.length - 1));
      expect(_section(_read(_path), '### 0.1'), contains('n° 18'));
      expect(_section(_read(_packPath), '## 6. Ce que'), contains('n° 18'));
      expect(
          _flat(_read('docs/release-ledger.md')),
          contains('**Un défaut reste à trancher par le propriétaire avant '
              'l\'archive**, le n° 18'));
      expect(_flat(qa),
          contains('**un seul reste à trancher avant l\'archive, le n° 18**'));
      // Le n° 12 est réglé par un réglage, pas par du code : il faut le dire.
      expect(defects, contains('**Réglé sans build le 26/12/2026**'));
      expect(qa, contains('**iPhone SE**'));
      expect(qa, contains('360 dp'));
      expect(qa, contains('| Boutique-1 | **C\'est la build soumise**'));
      expect(qa, contains('**2.3.2 (60)**'));
    });
  });

  group('Le registre', () {
    final ledger = _read('docs/release-ledger.md');
    final courant = ledger.split('## Courant').last;

    test('la 60 est courante, la 2.3.1 en vente', () {
      final first = RegExp(r'^-\s+`(\d+)`\s+—', multiLine: true)
          .firstMatch(courant)!
          .group(1);
      expect(first, _pubspec().build);
      final line60 = _flat(courant.substring(0, courant.indexOf('\n### ')));
      expect(line60, contains('`2.3.2 (60)`'));
      expect(line60, contains('**`requires-new`**'));
      for (final paper in [_path, _packPath, _qaPath]) {
        expect(line60, contains(paper));
      }
      expect(ledger, contains('Version marketing EN VENTE : `2.3.1`'));
      final entry = ledger.substring(
        ledger.indexOf('### Préparation de la build 60'),
      );
      expect(entry, contains(_archive59));
      expect(entry, contains(_migration60));
    });
  });
}
