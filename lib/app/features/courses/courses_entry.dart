import '../../core/models/app_models.dart';
import '../../core/services/remote_feature_flags.dart';

/// Où et quand le catalogue « Cours » apparaît.
///
/// Décision du propriétaire (28/11/2026) : dans le menu Outils et sur la page
/// de la bourse CSC. Le tout derrière l'interrupteur serveur `courses`, fermé
/// tant que le contenu n'est pas importé et publié.
abstract final class CoursesEntry {
  static bool get isVisible => RemoteFeatureFlags.instance.coursesEnabled;

  static final _cscPattern = RegExp(
    r'\bCSC\b|chinese government scholarship|gouvernement chinois|china scholarship council',
    caseSensitive: false,
  );

  /// La bourse demande-t-elle le chinois (HSK) ? Toute bourse en Chine, et
  /// toute bourse qui se nomme CSC / bourse du gouvernement chinois.
  static bool scholarshipNeedsHsk(LiveScholarshipModel scholarship) =>
      scholarship.countryId.toLowerCase() == 'chn' ||
      _cscPattern.hasMatch(scholarship.title);
}
