import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:karatou/app/core/models/app_models.dart';
import 'package:karatou/app/core/services/app_search_service.dart';

FieldModel _field({
  required String id,
  required String nameFr,
  required String nameEn,
}) {
  return FieldModel(
    id: id,
    name: LocalizedText(fr: nameFr, en: nameEn),
    description: const LocalizedText(fr: 'Desc', en: 'Desc'),
    subjects: const [],
    careers: const [],
    dailyLife: const [],
    skills: const [],
    personalityTraits: const [],
    relatedCountryIds: const [],
    relatedScholarshipIds: const [],
    accentColor: Colors.blue,
  );
}

CountryModel _country(String id, String nameFr, String nameEn) {
  const none = LocalizedText(fr: '', en: '');
  return CountryModel(
    id: id,
    name: LocalizedText(fr: nameFr, en: nameEn),
    whyStudy: none,
    tuitionRange: none,
    livingCostRange: none,
    visaOverview: none,
    admissionDifficulty: none,
    popularFieldIds: const [],
  );
}

void main() {
  // Recette de la 60, défaut n° 6 : le serveur nomme ces pays « USA » et « EAU
  // (Dubaï) », et la recherche ne connaissait que ces noms-là.
  group('un pays se trouve sous son nom courant', () {
    final service = AppSearchService(AppSearchContext(
      localeCode: 'fr',
      fields: const [],
      countries: [
        _country('fra', 'France', 'France'),
        _country('usa', 'USA', 'USA'),
        _country('are', 'EAU (Dubaï)', 'UAE (Dubai)'),
        _country('gbr', 'Royaume-Uni', 'United Kingdom'),
      ],
      institutions: const [],
      programs: const [],
      scholarships: const [],
      profile: null,
      latestOrientationSession: null,
    ));
    List<String> found(String query) =>
        service.run(query).map((result) => result.id).toList();

    const queries = <String, List<String>>{
      'états-unis': ['usa'],
      'etats-unis': ['usa'],
      'Etats Unis': ['usa'],
      'united states': ['usa'],
      'usa': ['usa'],
      'royaume uni': ['gbr'],
      'royaume-uni': ['gbr'],
      'émirats': ['are'],
      'emirats arabes unis': ['are'],
      'dubai': ['are'],
      'unis': ['usa', 'are'],
      'france': ['fra'],
      '-': [],
    };
    queries.forEach((query, ids) {
      test('« $query »', () => expect(found(query), ids));
    });

    test('le titre affiché reste celui du serveur', () {
      expect(service.run('états-unis').single.title, 'USA');
    });
  });

  group('AppSearchService', () {
    late AppSearchContext ctx;
    late AppSearchService service;

    setUp(() {
      ctx = AppSearchContext(
        localeCode: 'fr',
        fields: [
          _field(id: 'f1', nameFr: 'Médecine', nameEn: 'Medicine'),
        ],
        countries: const [],
        institutions: const [],
        programs: const [],
        scholarships: const [],
        profile: null,
        latestOrientationSession: null,
      );
      service = AppSearchService(ctx);
    });

    test('run returns empty for empty or whitespace query', () {
      expect(service.run(''), isEmpty);
      expect(service.run('   '), isEmpty);
      expect(service.run('\t'), isEmpty);
    });

    test('run matches field by localized name (EN substring)', () {
      final results = service.run('med');
      expect(results, hasLength(1));
      expect(results.single.type, SearchResultType.field);
      expect(results.single.id, 'f1');
      expect(results.single.title, 'Médecine');
    });

    // Audit avant la 59 : un clavier sans accents ne trouvait rien. « medecine »
    // n'est contenu ni dans « Médecine » ni dans « Medicine » tels quels : seul
    // le pliage des accents le fait trouver.
    test('une requête sans accents trouve un texte accentué', () {
      expect(service.run('medecine').single.id, 'f1');
    });

    test('une requête en majuscules accentuées trouve aussi', () {
      expect(service.run('MÉDECINE').single.id, 'f1');
    });

    test('fieldMatch uses baseline score when profile is null', () {
      expect(service.fieldMatch(ctx.fields.single), 40);
    });
  });

  group('AppSearchContext', () {
    test('stores locale and empty catalog lists', () {
      const ctx = AppSearchContext(
        localeCode: 'en',
        fields: [],
        countries: [],
        institutions: [],
        programs: [],
        scholarships: [],
        profile: null,
        latestOrientationSession: null,
      );
      expect(ctx.localeCode, 'en');
      expect(ctx.fields, isEmpty);
      expect(ctx.profile, isNull);
    });
  });
}
