// Ce qu'un PDF produit par le paquet `pdf` ÉCRIT et vers quoi il RENVOIE.
//
// Chaque mot est posé dans le flux compressé (zlib) d'une page, après le nom de sa
// police : `/F7 8 Tf … [(mot)]TJ` avec une police standard, en Latin-1, et
// `/F7 8 Tf … [<00010002>]TJ` avec une police incorporée — des numéros de signes,
// que la table `/ToUnicode` de cette police traduit. Chaque lien est une
// annotation `/URI (…)` en clair. Lire tout cela suffit pour vérifier ce que
// l'élève partage, sans rendu ni dépendance de plus.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Les mots du document, dans l'ordre où ils sont posés, séparés par un espace.
///
/// Un signe que la police ne sait pas écrire n'y est pas : le paquet dessine une
/// case barrée à sa place.
String pdfText(Uint8List bytes) {
  final raw = latin1.decode(bytes);
  final fonts = _embeddedFonts(raw);
  final words = <String>[];
  for (final content in _streams(raw)) {
    var signs = const <int, String>{};
    for (final token in _fontOrWord.allMatches(content)) {
      final font = token.namedGroup('font');
      final plain = token.namedGroup('plain');
      final coded = token.namedGroup('coded');
      if (font != null) {
        signs = fonts[font] ?? const {};
      } else if (plain != null) {
        words.add(_unescape(plain));
      } else if (coded != null) {
        words.add([
          for (var i = 0; i < coded.length; i += 4)
            signs[int.parse(coded.substring(i, i + 4), radix: 16)]!,
        ].join());
      }
    }
  }
  return words.join(' ');
}

final _fontOrWord = RegExp(r'(?<font>/F\d+) [\d.]+ Tf'
    r'|\[\((?<plain>(?:[^()\\]|\\.)*)\)\]TJ'
    r'|\[<(?<coded>[0-9a-f]+)>\]TJ');

/// Le contenu des flux de [raw] qui se lisent comme du texte.
Iterable<String> _streams(String raw) sync* {
  for (final stream in RegExp(r'stream\r?\n(.*?)\r?\nendstream', dotAll: true)
      .allMatches(raw)) {
    try {
      yield latin1.decode(zlib.decode(latin1.encode(stream.group(1)!)));
    } on FormatException {
      continue; // Un flux qui n'est pas compressé (image).
    }
  }
}

/// Pour chaque police incorporée, sous son nom dans les pages (`/F` et le numéro de
/// son objet), le signe que désigne chaque numéro.
Map<String, Map<int, String>> _embeddedFonts(String raw) {
  final objects = {
    for (final object
        in RegExp(r'(\d+) 0 obj(.*?)endobj', dotAll: true).allMatches(raw))
      object.group(1)!: object.group(2)!,
  };
  return {
    for (final MapEntry(key: number, value: object) in objects.entries)
      if (RegExp(r'/ToUnicode (\d+) 0 R').firstMatch(object) case final table?)
        '/F$number': {
          for (final line in RegExp('<([0-9A-F]+)> <([0-9A-F]+)>')
              .allMatches(_streams(objects[table.group(1)]!).single))
            int.parse(line.group(1)!, radix: 16):
                String.fromCharCode(int.parse(line.group(2)!, radix: 16)),
        },
  };
}

/// Les adresses des liens du document.
List<String> pdfLinks(Uint8List bytes) => [
      for (final link in RegExp(r'/URI\s*\(((?:[^()\\]|\\.)*)\)')
          .allMatches(latin1.decode(bytes)))
        _unescape(link.group(1)!),
    ];

String _unescape(String value) => value.replaceAllMapped(
      RegExp(r'\\(.)'),
      (match) => switch (match.group(1)) {
        'n' => '\n',
        'r' => '\r',
        't' => '\t',
        final char => char!,
      },
    );
