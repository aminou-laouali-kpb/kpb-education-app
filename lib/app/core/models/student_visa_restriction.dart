import 'package:flutter/foundation.dart';

import '../data/world_countries.dart';
import '../utils/country_utils.dart';
import '../utils/external_link.dart';
import '../utils/search_text.dart';

/// Ce qu'une destination regarde pour refuser un visa étudiant.
enum VisaRestrictionBasis {
  /// La nationalité : le passeport donné pour la demande.
  nationality,

  /// Le pays où l'on vit, quelle que soit la nationalité.
  residence,
}

/// Un pays de la liste d'une destination.
@immutable
class VisaRestrictedCountry {
  const VisaRestrictedCountry({
    required this.code,
    required this.nameFr,
    required this.nameEn,
  });

  /// ISO 3166-1 alpha-2, en majuscules.
  final String code;
  final String nameFr;
  final String nameEn;

  /// Le nom affiché. En français, c'est celui des listes où l'élève choisit son
  /// pays (« RD Congo ») : le serveur écrit « République démocratique du
  /// Congo », et le même pays changeait de nom d'une phrase à l'autre. En
  /// anglais, le nom servi reste : il distingue les deux Congo.
  String nameFor(String localeCode) =>
      localeCode == 'en' ? nameEn : worldCountryByIso2(code)?.nameFr ?? nameFr;
}

/// Le refus des visas étudiants d'UNE destination selon le pays de l'élève, tel
/// que `/config/app` le sert.
///
/// ## Une liste servie, avec un repli embarqué
///
/// Ces mesures changent au rythme des gouvernements, pas à celui des stores : le
/// serveur les sert, et l'exploitation les change par une variable
/// d'environnement (`docs/api-contracts.md`). [StudentVisaRestrictions.fallback]
/// porte les mêmes listes que le défaut serveur, pour un serveur plus ancien ou
/// injoignable.
///
/// ## Le pays de l'élève ne quitte pas le téléphone
///
/// [concerns] et [concernsCode] comparent localement. Rien de cette comparaison
/// n'est envoyé au serveur ni aux mesures d'audience.
@immutable
class StudentVisaRestriction {
  const StudentVisaRestriction({
    required this.destinationId,
    required this.basis,
    required this.countries,
    this.lastVerifiedAt,
    this.endsAt,
    this.sourceUrl,
    this.sourceUrlEn,
  });

  /// La destination, par son identifiant de catalogue (`usa`, `gbr`…).
  final String destinationId;
  final VisaRestrictionBasis basis;

  /// Vide : aucun refus, rien à montrer ni à demander.
  final List<VisaRestrictedCountry> countries;

  /// Le jour de la dernière vérification, ou `null` (aucune date affichée).
  final DateTime? lastVerifiedAt;

  /// Le dernier jour ANNONCÉ de la mesure, ou `null`. Une annonce, pas une
  /// levée : voir [endIsPast].
  final DateTime? endsAt;

  /// La page officielle, ouvrable (https), en français quand elle existe — ou
  /// `null` : pas de bouton.
  final String? sourceUrl;

  /// La même page en anglais, seulement quand son adresse est différente.
  final String? sourceUrlEn;

  bool get isActive => countries.isNotEmpty;

  /// Décode une entrée servie. `null` si elle est illisible : l'appelant garde
  /// alors ce qu'il avait. Une liste VIDE servie est respectée (`none` côté
  /// serveur : la mesure est levée). Une liste pleine dont aucun code ne se lit
  /// est illisible, pas vide : la croire levée dirait « éligible » à tort.
  static StudentVisaRestriction? tryParse(
    Object? raw, {
    required String destinationId,
    VisaRestrictionBasis defaultBasis = VisaRestrictionBasis.nationality,
  }) {
    final served = raw is Map ? raw['countries'] : null;
    if (raw is! Map || served is! List) return null;
    final countries = <VisaRestrictedCountry>[];
    final seen = <String>{};
    for (final entry in served) {
      if (entry is! Map) continue;
      final code = (entry['code'] as Object?)?.toString().trim().toUpperCase();
      if (code == null || !RegExp(r'^[A-Z]{2}$').hasMatch(code)) continue;
      if (!seen.add(code)) continue;
      String name(String key) {
        final value = entry[key];
        return value is String && value.trim().isNotEmpty ? value.trim() : code;
      }

      countries.add(VisaRestrictedCountry(
        code: code,
        nameFr: name('nameFr'),
        nameEn: name('nameEn'),
      ));
    }
    if (countries.isEmpty && served.isNotEmpty) return null;
    return StudentVisaRestriction(
      destinationId: destinationId,
      basis: switch (raw['basis']) {
        'nationality' => VisaRestrictionBasis.nationality,
        'residence' => VisaRestrictionBasis.residence,
        _ => defaultBasis,
      },
      countries: List.unmodifiable(countries),
      lastVerifiedAt: _parseDay(raw['lastVerifiedAt']),
      endsAt: _parseDay(raw['endsAt']),
      sourceUrl: _openableUrl(raw['sourceUrl']),
      sourceUrlEn: _openableUrl(raw['sourceUrlEn']),
    );
  }

  /// La liste, dans la langue de l'élève, séparée par des virgules.
  String namesFor(String localeCode) =>
      countries.map((c) => c.nameFor(localeCode)).join(', ');

  /// La page officielle dans la langue de l'élève, ou `null`.
  String? sourceUrlFor(String localeCode) =>
      localeCode == 'en' ? sourceUrlEn ?? sourceUrl : sourceUrl;

  /// La fin annoncée est-elle passée ? La mesure n'est pas levée pour autant :
  /// la fin canadienne a déjà été repoussée une fois. L'app continue donc de se
  /// taire sur l'éligibilité, dit que la date est passée et renvoie à la page
  /// officielle, jusqu'à ce que le serveur serve une liste à jour.
  bool endIsPast(DateTime now) {
    final end = endsAt;
    return end != null && DateTime(now.year, now.month, now.day).isAfter(end);
  }

  /// Le pays de code [iso2] est-il dans la liste ?
  bool concernsCode(String? iso2) =>
      iso2 != null && countries.any((c) => c.code == iso2.toUpperCase());

  /// Le pays écrit [country] (texte du profil) est-il dans la liste ?
  ///
  /// **Le sens de l'échec est choisi** : un pays vide, inconnu ou ambigu rend
  /// `false`. À n'utiliser que là où l'avis reste affiché de toute façon (fiches
  /// États-Unis). Un verdict, lui, distingue « pas dans la liste » de « inconnu »
  /// avec [countryCodeOf].
  bool concerns(String? country) => concernsCode(countryCodeOf(country));

  /// Le code ISO alpha-2 d'un pays écrit à la main ou enregistré dans le profil
  /// (« Sénégal », « cote d’ivoire », « RDC », « CI »), ou `null` s'il est vide,
  /// inconnu ou ambigu.
  ///
  /// « Congo » seul est ambigu (Brazzaville ou Kinshasa) : ces deux pays ne sont
  /// pas dans les mêmes listes, et deviner annoncerait à un élève un refus — ou
  /// une éligibilité — qui n'est pas le sien.
  static String? countryCodeOf(String? country) {
    final key = foldForSearch(country ?? '');
    if (key.isEmpty || _ambiguous.contains(key)) return null;
    return _aliases[key] ??
        worldCountryByName(key)?.iso2 ??
        (key.length == 2 ? worldCountryByIso2(key)?.iso2 : null);
  }

  static const _ambiguous = {'congo'};

  /// Graphies courantes que la table des pays ne porte pas, pliées par
  /// [foldForSearch].
  static const _aliases = <String, String>{
    'burkina': 'BF',
    'republique du congo': 'CG',
    'congo-brazzaville': 'CG',
    'congo brazzaville': 'CG',
    'congo (brazzaville)': 'CG',
    'republic of the congo': 'CG',
    'ivory coast': 'CI',
    'cote divoire': 'CI',
    'the gambia': 'GM',
    'rdc': 'CD',
    'drc': 'CD',
    'congo rdc': 'CD',
    'congo-kinshasa': 'CD',
    'congo kinshasa': 'CD',
    'congo (kinshasa)': 'CD',
    'republique democratique du congo': 'CD',
    'democratic republic of the congo': 'CD',
    'sud-soudan': 'SS',
    'sud soudan': 'SS',
  };

  /// Un jour affiché à l'élève : « 25/12/2026 ».
  static String formatDay(DateTime day) =>
      '${day.day.toString().padLeft(2, '0')}/'
      '${day.month.toString().padLeft(2, '0')}/${day.year}';

  static String? _openableUrl(Object? value) =>
      value is String && isOpenableWebUrl(value.trim()) ? value.trim() : null;

  static DateTime? _parseDay(Object? value) {
    if (value is! String) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
    if (match == null) return null;
    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    final date = DateTime(year, month, day);
    if (date.year != year || date.month != month || date.day != day) {
      return null;
    }
    return date;
  }
}

/// Les refus de visa étudiant de toutes les destinations.
@immutable
class StudentVisaRestrictions {
  StudentVisaRestrictions(Iterable<StudentVisaRestriction> restrictions)
      : _byDestination = Map.unmodifiable({
          for (final restriction in restrictions)
            restriction.destinationId: restriction,
        });

  final Map<String, StudentVisaRestriction> _byDestination;

  Iterable<StudentVisaRestriction> get all => _byDestination.values;

  /// Le refus en vigueur pour cette destination, ou `null` : aucun connu, ou
  /// levé (liste vide).
  StudentVisaRestriction? forDestination(String? countryId) {
    final restriction = _byDestination[normalizeCountryId(countryId ?? '')];
    return restriction != null && restriction.isActive ? restriction : null;
  }

  /// Lit `/config/app`. Destination par destination, une entrée absente ou
  /// illisible garde le repli embarqué ; une liste VIDE servie est respectée.
  ///
  /// Un serveur d'avant la 60 ne sert que `usVisaSuspension` : elle vaut alors
  /// pour les États-Unis, et les autres destinations gardent leur repli.
  factory StudentVisaRestrictions.fromConfig(Map<String, dynamic> config) {
    final byDestination = {...fallback._byDestination};

    void read(String destinationId, Object? raw) {
      final parsed = StudentVisaRestriction.tryParse(
        raw,
        destinationId: destinationId,
        defaultBasis: byDestination[destinationId]?.basis ??
            VisaRestrictionBasis.nationality,
      );
      if (parsed != null) byDestination[destinationId] = parsed;
    }

    read('usa', config['usVisaSuspension']);
    final served = config['studentVisaRestrictions'];
    if (served is List) {
      for (final entry in served) {
        final id = entry is Map ? entry['destinationId'] : null;
        if (id is String && id.trim().isNotEmpty) {
          read(normalizeCountryId(id), entry);
        }
      }
    }
    return StudentVisaRestrictions(byDestination.values);
  }

  /// Le défaut serveur, embarqué (`student-visa-restrictions.ts`, où sont les
  /// sources). Un test compare les deux copies : on ne change pas l'une sans
  /// l'autre.
  static final fallback = StudentVisaRestrictions([
    StudentVisaRestriction(
      destinationId: 'usa',
      basis: VisaRestrictionBasis.nationality,
      countries: const [
        VisaRestrictedCountry(
            code: 'AF', nameFr: 'Afghanistan', nameEn: 'Afghanistan'),
        VisaRestrictedCountry(code: 'AO', nameFr: 'Angola', nameEn: 'Angola'),
        VisaRestrictedCountry(
            code: 'AG',
            nameFr: 'Antigua-et-Barbuda',
            nameEn: 'Antigua and Barbuda'),
        VisaRestrictedCountry(code: 'BJ', nameFr: 'Bénin', nameEn: 'Benin'),
        VisaRestrictedCountry(
            code: 'MM', nameFr: 'Birmanie', nameEn: 'Myanmar'),
        VisaRestrictedCountry(
            code: 'BF', nameFr: 'Burkina Faso', nameEn: 'Burkina Faso'),
        VisaRestrictedCountry(code: 'BI', nameFr: 'Burundi', nameEn: 'Burundi'),
        VisaRestrictedCountry(
            code: 'CG', nameFr: 'Congo', nameEn: 'Republic of the Congo'),
        VisaRestrictedCountry(
            code: 'CI', nameFr: 'Côte d\'Ivoire', nameEn: 'Côte d\'Ivoire'),
        VisaRestrictedCountry(code: 'CU', nameFr: 'Cuba', nameEn: 'Cuba'),
        VisaRestrictedCountry(
            code: 'DM', nameFr: 'Dominique', nameEn: 'Dominica'),
        VisaRestrictedCountry(
            code: 'ER', nameFr: 'Érythrée', nameEn: 'Eritrea'),
        VisaRestrictedCountry(code: 'GA', nameFr: 'Gabon', nameEn: 'Gabon'),
        VisaRestrictedCountry(
            code: 'GM', nameFr: 'Gambie', nameEn: 'The Gambia'),
        VisaRestrictedCountry(
            code: 'GQ',
            nameFr: 'Guinée équatoriale',
            nameEn: 'Equatorial Guinea'),
        VisaRestrictedCountry(code: 'HT', nameFr: 'Haïti', nameEn: 'Haiti'),
        VisaRestrictedCountry(code: 'IR', nameFr: 'Iran', nameEn: 'Iran'),
        VisaRestrictedCountry(code: 'LA', nameFr: 'Laos', nameEn: 'Laos'),
        VisaRestrictedCountry(code: 'LY', nameFr: 'Libye', nameEn: 'Libya'),
        VisaRestrictedCountry(code: 'MW', nameFr: 'Malawi', nameEn: 'Malawi'),
        VisaRestrictedCountry(code: 'ML', nameFr: 'Mali', nameEn: 'Mali'),
        VisaRestrictedCountry(
            code: 'MR', nameFr: 'Mauritanie', nameEn: 'Mauritania'),
        VisaRestrictedCountry(code: 'NE', nameFr: 'Niger', nameEn: 'Niger'),
        VisaRestrictedCountry(code: 'NG', nameFr: 'Nigeria', nameEn: 'Nigeria'),
        VisaRestrictedCountry(code: 'SN', nameFr: 'Sénégal', nameEn: 'Senegal'),
        VisaRestrictedCountry(
            code: 'SL', nameFr: 'Sierra Leone', nameEn: 'Sierra Leone'),
        VisaRestrictedCountry(code: 'SO', nameFr: 'Somalie', nameEn: 'Somalia'),
        VisaRestrictedCountry(code: 'SD', nameFr: 'Soudan', nameEn: 'Sudan'),
        VisaRestrictedCountry(
            code: 'SS', nameFr: 'Soudan du Sud', nameEn: 'South Sudan'),
        VisaRestrictedCountry(code: 'SY', nameFr: 'Syrie', nameEn: 'Syria'),
        VisaRestrictedCountry(
            code: 'TZ', nameFr: 'Tanzanie', nameEn: 'Tanzania'),
        VisaRestrictedCountry(code: 'TD', nameFr: 'Tchad', nameEn: 'Chad'),
        VisaRestrictedCountry(code: 'TG', nameFr: 'Togo', nameEn: 'Togo'),
        VisaRestrictedCountry(code: 'TO', nameFr: 'Tonga', nameEn: 'Tonga'),
        VisaRestrictedCountry(
            code: 'VE', nameFr: 'Venezuela', nameEn: 'Venezuela'),
        VisaRestrictedCountry(code: 'YE', nameFr: 'Yémen', nameEn: 'Yemen'),
        VisaRestrictedCountry(code: 'ZM', nameFr: 'Zambie', nameEn: 'Zambia'),
        VisaRestrictedCountry(
            code: 'ZW', nameFr: 'Zimbabwe', nameEn: 'Zimbabwe'),
      ],
      lastVerifiedAt: DateTime(2026, 12, 25),
      sourceUrl: 'https://travel.state.gov/content/travel/en/News/visas-news/'
          'suspension-of-visa-issuance-to-foreign-nationals-to-protect-the-security-of-the-united-states.html',
    ),
    StudentVisaRestriction(
      destinationId: 'gbr',
      basis: VisaRestrictionBasis.nationality,
      countries: const [
        VisaRestrictedCountry(
            code: 'AF', nameFr: 'Afghanistan', nameEn: 'Afghanistan'),
        VisaRestrictedCountry(
            code: 'CM', nameFr: 'Cameroun', nameEn: 'Cameroon'),
        VisaRestrictedCountry(
            code: 'MM', nameFr: 'Birmanie', nameEn: 'Myanmar'),
        VisaRestrictedCountry(code: 'SD', nameFr: 'Soudan', nameEn: 'Sudan'),
      ],
      lastVerifiedAt: DateTime(2026, 12, 25),
      sourceUrl: 'https://www.gov.uk/guidance/'
          'visa-brake-changes-to-the-uk-visa-system',
    ),
    StudentVisaRestriction(
      destinationId: 'can',
      basis: VisaRestrictionBasis.residence,
      countries: const [
        _drCongo,
        _southSudan,
        VisaRestrictedCountry(code: 'UG', nameFr: 'Ouganda', nameEn: 'Uganda'),
      ],
      lastVerifiedAt: DateTime(2026, 12, 25),
      endsAt: DateTime(2027, 2, 25),
      sourceUrl:
          'https://www.canada.ca/fr/immigration-refugies-citoyennete/services/'
          'mesures-speciales/ebola-2026.html',
      sourceUrlEn: 'https://www.canada.ca/en/immigration-refugees-citizenship/'
          'services/special-measures/ebola-2026.html',
    ),
    StudentVisaRestriction(
      destinationId: 'are',
      basis: VisaRestrictionBasis.nationality,
      countries: const [_drCongo, _southSudan],
      lastVerifiedAt: DateTime(2026, 12, 25),
      sourceUrl: 'https://www.wam.ae/en/article/'
          'c37a8hx-uae-eases-precautionary-entry-measures-for-ugandan',
    ),
  ]);

  static const _drCongo = VisaRestrictedCountry(
    code: 'CD',
    nameFr: 'République démocratique du Congo',
    nameEn: 'Democratic Republic of the Congo',
  );
  static const _southSudan = VisaRestrictedCountry(
    code: 'SS',
    nameFr: 'Soudan du Sud',
    nameEn: 'South Sudan',
  );
}
