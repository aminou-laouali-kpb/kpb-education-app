// Ce qu'un PDF produit par le paquet `pdf` ÉCRIT et vers quoi il RENVOIE.
//
// Le document sort en polices standard : chaque mot est une chaîne Latin-1
// `[(mot)]TJ` dans un flux compressé (zlib), et chaque lien une annotation
// `/URI (…)` en clair. Lire ces deux choses suffit pour vérifier ce que l'élève
// partage, sans rendu ni dépendance de plus.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Les mots du document, dans l'ordre où ils sont posés, séparés par un espace.
String pdfText(Uint8List bytes) {
  final raw = latin1.decode(bytes);
  final words = <String>[];
  for (final stream in RegExp(r'stream\r?\n(.*?)\r?\nendstream', dotAll: true)
      .allMatches(raw)) {
    final String content;
    try {
      content = latin1.decode(zlib.decode(latin1.encode(stream.group(1)!)));
    } on FormatException {
      continue; // Un flux qui n'est pas une page (police, image).
    }
    for (final shown
        in RegExp(r'\[\(((?:[^()\\]|\\.)*)\)\]TJ').allMatches(content)) {
      words.add(_unescape(shown.group(1)!));
    }
  }
  return words.join(' ');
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
