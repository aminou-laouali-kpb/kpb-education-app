// Les refus de visa étudiant par destination : décodage de `/config/app`, repli
// embarqué, et comparaison au pays de l'élève.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:karatou/app/core/data/world_countries.dart';
import 'package:karatou/app/core/models/student_visa_restriction.dart';

StudentVisaRestriction _fallback(String destinationId) =>
    StudentVisaRestrictions.fallback.forDestination(destinationId)!;

StudentVisaRestriction? _parse(Object? raw) =>
    StudentVisaRestriction.tryParse(raw, destinationId: 'gbr');

List<String> _codes(StudentVisaRestriction? restriction) =>
    [...?restriction?.countries.map((c) => c.code)];

void main() {
  group('tryParse — une entrée servie', () {
    test('absente ou illisible : null, l\'appelant garde ce qu\'il avait', () {
      expect(_parse(null), isNull);
      expect(_parse('BF'), isNull);
      expect(_parse({'countries': 'BF'}), isNull);
    });

    test('une liste pleine dont aucun code ne se lit n\'est pas une levée', () {
      for (final countries in const <List<Object?>>[
        ['CM', 'SD'],
        [
          {'code': 'Cameroun'},
          {'nameFr': 'Soudan'},
        ],
        [null, 12],
      ]) {
        expect(_parse({'countries': countries}), isNull);
        expect(
          StudentVisaRestrictions.fromConfig({
            'studentVisaRestrictions': [
              {'destinationId': 'gbr', 'countries': countries},
            ],
          }).forDestination('gbr'),
          same(_fallback('gbr')),
        );
      }
    });

    test('décode codes, noms, jours et sources ; écarte le reste', () {
      final served = _parse({
        'basis': 'residence',
        'countries': [
          {'code': 'ng', 'nameFr': 'Nigeria', 'nameEn': 'Nigeria'},
          {'code': 'NG', 'nameFr': 'doublon'},
          {'code': 'XYZ'},
          'BF',
          {'code': 'SL'},
        ],
        'lastVerifiedAt': '2026-11-02',
        'endsAt': '2027-02-25',
        'sourceUrl': 'javascript:alert(1)',
        'sourceUrlEn': 'https://example.org/en',
      })!;
      expect(served.basis, VisaRestrictionBasis.residence);
      expect(_codes(served), ['NG', 'SL']);
      expect(served.countries[1].nameFr, 'SL',
          reason: 'sans nom servi, le code tient lieu de nom');
      expect(served.lastVerifiedAt, DateTime(2026, 11, 2));
      expect(served.endsAt, DateTime(2027, 2, 25));
      expect(served.sourceUrl, isNull,
          reason: 'un lien non https n\'atteint pas de bouton');
      expect(served.sourceUrlFor('fr'), isNull);
      expect(served.sourceUrlFor('en'), 'https://example.org/en');
      expect(
        _parse({'countries': <Object>[], 'lastVerifiedAt': '2026-02-30'})!
            .lastVerifiedAt,
        isNull,
      );
    });
  });

  group('fromConfig — la réponse de /config/app', () {
    test('serveur muet : les quatre replis embarqués', () {
      final read = StudentVisaRestrictions.fromConfig({});
      for (final id in ['usa', 'gbr', 'can', 'are']) {
        expect(read.forDestination(id), same(_fallback(id)));
      }
      expect(read.forDestination('fra'), isNull);
    });

    test('serveur d\'avant la 60 : `usVisaSuspension` vaut pour les États-Unis',
        () {
      final read = StudentVisaRestrictions.fromConfig({
        'usVisaSuspension': {
          'countries': [
            {'code': 'NG', 'nameFr': 'Nigeria', 'nameEn': 'Nigeria'},
          ],
        },
      });
      expect(_codes(read.forDestination('usa')), ['NG']);
      expect(read.forDestination('usa')!.lastVerifiedAt, isNull,
          reason: 'aucune date servie : aucune date inventée');
      expect(read.forDestination('gbr'), same(_fallback('gbr')));
    });

    test('la nouvelle clé l\'emporte, destination par destination', () {
      final read = StudentVisaRestrictions.fromConfig({
        'usVisaSuspension': {
          'countries': [
            {'code': 'NG'},
          ],
        },
        'studentVisaRestrictions': [
          {
            'destinationId': 'usa',
            'countries': [
              {'code': 'SL'},
            ],
          },
          {'destinationId': 'gbr', 'countries': <Object>[]},
          {'destinationId': 'can', 'countries': 'illisible'},
          {'countries': <Object>[]},
          'illisible',
          {
            'destinationId': 'tur',
            'basis': 'residence',
            'countries': [
              {'code': 'CD'},
            ],
          },
        ],
      });
      expect(_codes(read.forDestination('usa')), ['SL']);
      expect(read.forDestination('gbr'), isNull,
          reason: 'liste vide servie : la mesure est levée');
      expect(read.forDestination('can'), same(_fallback('can')));
      expect(read.forDestination('are'), same(_fallback('are')));
      expect(_codes(read.forDestination('tur')), ['CD'],
          reason: 'une destination ajoutée par le serveur est lue');
    });

    test('sans `basis` servi, une destination garde le critère qu\'elle avait',
        () {
      final read = StudentVisaRestrictions.fromConfig({
        'studentVisaRestrictions': [
          {
            'destinationId': 'can',
            'countries': [
              {'code': 'CD'},
            ],
          },
        ],
      });
      expect(read.forDestination('can')!.basis, VisaRestrictionBasis.residence);
    });
  });

  group('le pays de l\'élève', () {
    test('États-Unis : noms français, anglais, codes, casse et accents', () {
      for (final typed in [
        'Burkina Faso',
        'burkina',
        'SÉNÉGAL',
        'Senegal',
        'Côte d\'Ivoire',
        'Cote d’Ivoire',
        'Ivory Coast',
        'CI',
        'Tchad',
        'Chad',
        'Bénin',
        'Mauritanie',
        'Congo-Brazzaville',
        'République du Congo',
        'Togo',
        'Burundi',
        'Nigeria',
        'Guinée équatoriale',
        'Guinee Equatoriale',
        'Equatorial Guinea',
        'GQ',
        'Sierra Leone',
        'Gambie',
        'Gambia',
        'The Gambia',
        'Angola',
        'Haïti',
        'haiti',
        'Birmanie',
        'Myanmar',
        'Dominica',
        'Érythrée',
        'Tanzania',
        'Soudan du Sud',
      ]) {
        expect(_fallback('usa').concerns(typed), isTrue, reason: typed);
      }
    });

    test('pays non listé, vide ou ambigu : jamais « concerné »', () {
      for (final typed in [
        null,
        '',
        '   ',
        'Cameroun',
        'France',
        'Autre',
        // Trois Guinées, une seule dans la liste (l'équatoriale).
        'Guinée',
        'Guinea',
        'Guinée-Bissau',
        // La Dominique y est, pas la République dominicaine.
        'République dominicaine',
        'Dominican Republic',
        // Visas étudiants rétablis par la proclamation 10998.
        'Turkménistan',
        // Brazzaville ou Kinshasa : on ne sait pas.
        'Congo',
        'RD Congo',
      ]) {
        expect(_fallback('usa').concerns(typed), isFalse, reason: '$typed');
      }
    });

    test('chaque pays servi se reconnaît à ses deux noms et à son code', () {
      for (final id in const ['usa', 'gbr', 'can', 'are']) {
        for (final country in _fallback(id).countries) {
          for (final typed in [country.nameFr, country.nameEn, country.code]) {
            // « Congo » seul reste ambigu, voir plus bas.
            if (typed == 'Congo') continue;
            expect(StudentVisaRestriction.countryCodeOf(typed), country.code,
                reason: '$id, $typed');
          }
        }
      }
    });

    test('les deux Congo ne se confondent pas ; « Congo » seul reste inconnu',
        () {
      for (final typed in [
        'RDC',
        'rd congo',
        'République démocratique du Congo',
        'Congo-Kinshasa',
        'Democratic Republic of the Congo',
        'CD',
      ]) {
        expect(StudentVisaRestriction.countryCodeOf(typed), 'CD',
            reason: typed);
      }
      for (final typed in ['Congo-Brazzaville', 'République du Congo', 'CG']) {
        expect(StudentVisaRestriction.countryCodeOf(typed), 'CG',
            reason: typed);
      }
      for (final typed in ['Congo', 'Autre', '', 'ZZ', null]) {
        expect(StudentVisaRestriction.countryCodeOf(typed), isNull,
            reason: '$typed');
      }
    });
  });

  // Recette de la 60, défaut n° 10 : le même pays s'appelait « RD Congo » dans la
  // liste où l'élève le choisit et « République démocratique du Congo » dans la
  // phrase suivante.
  test('en français, un pays porte le nom sous lequel l\'élève le choisit', () {
    for (final restriction in StudentVisaRestrictions.fallback.all) {
      for (final country in restriction.countries) {
        expect(country.nameFor('fr'), worldCountryByIso2(country.code)!.nameFr,
            reason: '${restriction.destinationId}, ${country.code}');
      }
    }
    expect(_fallback('can').namesFor('fr'), contains('RD Congo'));
    // En anglais, le nom servi distingue les deux Congo.
    expect(_fallback('can').namesFor('en'),
        contains('Democratic Republic of the Congo'));
    // Un pays hors de la table garde le nom servi.
    expect(
      const VisaRestrictedCountry(code: 'XX', nameFr: 'Servi', nameEn: 'Served')
          .nameFor('fr'),
      'Servi',
    );
  });

  test('la liste et la source affichées suivent la langue', () {
    // Dans l'ordre alphabétique : à 38 noms, l'élève cherche le sien.
    expect(_fallback('usa').namesFor('fr'),
        startsWith('Afghanistan, Angola, Antigua-et-Barbuda, Bénin, Birmanie'));
    expect(_fallback('usa').namesFor('en'), contains('Chad'));
    expect(_fallback('can').sourceUrlFor('fr'), contains('canada.ca/fr/'));
    expect(_fallback('can').sourceUrlFor('en'), contains('canada.ca/en/'));
    expect(_fallback('gbr').sourceUrlFor('fr'),
        _fallback('gbr').sourceUrlFor('en'),
        reason: 'une seule adresse : la même dans les deux langues');
  });

  test('fin annoncée : le dernier jour compte encore', () {
    final canada = _fallback('can');
    expect(canada.endsAt, DateTime(2027, 2, 25));
    expect(canada.endIsPast(DateTime(2027, 2, 25, 23, 59)), isFalse);
    expect(canada.endIsPast(DateTime(2027, 2, 26)), isTrue);
    expect(_fallback('gbr').endIsPast(DateTime(2099)), isFalse,
        reason: 'aucune fin annoncée');
  });

  test('le repli embarqué est EXACTEMENT le défaut du serveur', () {
    // Deux copies d'une même liste vérifiée : si l'une bouge sans l'autre, un
    // téléphone hors ligne dirait autre chose que le serveur. Le même fichier
    // est comparé côté serveur par `app-config.controller.spec.ts`.
    final fixture = jsonDecode(
      File('backend/src/modules/config/contracts/fixtures/'
              'student-visa-restrictions-v1.fixture.json')
          .readAsStringSync(),
    );
    String? day(DateTime? value) => value?.toIso8601String().substring(0, 10);
    expect([
      for (final restriction in StudentVisaRestrictions.fallback.all)
        {
          'destinationId': restriction.destinationId,
          'basis': restriction.basis.name,
          'countries': [
            for (final country in restriction.countries)
              {
                'code': country.code,
                'nameFr': country.nameFr,
                'nameEn': country.nameEn,
              },
          ],
          'lastVerifiedAt': day(restriction.lastVerifiedAt),
          'endsAt': day(restriction.endsAt),
          'sourceUrl': restriction.sourceUrl,
          'sourceUrlEn': restriction.sourceUrlEn,
        },
    ], fixture);
  });
}
