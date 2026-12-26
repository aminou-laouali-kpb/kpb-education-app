import 'package:intl/intl.dart';

/// Une date à afficher, dont [pattern] écrit le jour sans zéro (« d MMM »).
///
/// En français, le premier du mois se dit « 1er » : `DateFormat` rend
/// « 1 févr. », une faute que l'élève lit sur les dates limites (recette de la
/// 60, défaut n° 10).
///
/// Lève comme `DateFormat` quand les données de la langue ne sont pas chargées
/// (tests sans `MaterialApp`) : l'appelant garde son repli numérique.
String formatDisplayDay(DateTime date, String pattern, String locale) {
  final text = DateFormat(pattern, locale).format(date);
  if (date.day != 1 || !locale.startsWith('fr')) return text;
  return text.replaceFirst('1 ', '1er ');
}
