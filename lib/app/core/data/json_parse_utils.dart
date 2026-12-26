/// Shared JSON helpers for API / snapshot parsing.
List<String> stringListFromJson(Object? raw) {
  if (raw is List<dynamic>) {
    return raw.whereType<String>().toList();
  }
  return const <String>[];
}

/// La série du bac lue dans [raw], ou `null` si c'est en fait une moyenne.
///
/// Des profils ont enregistré la moyenne (« 12 - 14/20 ») comme série. Une
/// série commence par une lettre (« D », « A4 »), une moyenne par un chiffre.
String? bacSeriesFromJson(Object? raw) {
  final value = raw is String ? raw.trim() : '';
  return RegExp(r'^[A-Za-z]').hasMatch(value) ? value : null;
}
