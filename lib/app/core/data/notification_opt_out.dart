/// Per-type notification opt-outs (KPB-169) — the app-side mirror of
/// `backend/src/common/notification-types.ts`.
///
/// Each recurring, non-transactional notification family is one stable key.
/// The same strings are the dispatch `kind` server-side, so a key read in the
/// feed, in analytics and in the preference screen always means the same thing.
///
/// Transactional notifications (deadlines, dossier updates, messages) are NOT
/// listed here on purpose: they are not opt-out-able, and an opt-out of one
/// family never silences another.
abstract final class NotificationOptOutType {
  /// KPB-162 — "Bourse du jour", 19h local.
  static const dailyScholarship = 'daily_scholarship';

  /// KPB-163 — Monday 08h local recap (push + email).
  static const weeklyDigest = 'weekly_digest';

  /// KPB-169 — Sunday 18h local "récit de la semaine".
  static const parcoursWeekly = 'parcours_weekly';

  /// Chantier C/G — « une bourse que tu suis est ouverte » (`scholarship_opened`
  /// et son push groupé). Une clé de FAMILLE, pas un `kind`. Coupe le push
  /// seulement : l'entrée reste dans le centre de notifications, et les rappels
  /// de date limite (transactionnels) continuent. Un backend antérieur au
  /// chantier C ne la connaît pas et la retire à l'écriture : la ligne des
  /// préférences ne s'affiche donc que si le serveur sert les routes du suivi.
  static const followedScholarshipUpdates = 'followed_scholarship_updates';

  /// Communauté (C1 + C2) — réponses à tes publications, aux discussions que
  /// tu suis, réponses vérifiées (`community_reply`,
  /// `community_followed_reply`, `community_verified_answer`). Coupe le push
  /// seulement : la ligne reste dans le centre de notifications. Les
  /// notifications de modération (`community_moderation`) concernent le
  /// compte et ne se coupent pas. La ligne des préférences ne s'affiche que
  /// drapeau `community` ouvert.
  static const community = 'community';

  /// Bot « Passerelle » (C3 bis) — suggestions privées de l'équipe KPB
  /// (`assist_bridge`) : quand l'élève écrit qu'il cherche quelque chose, une
  /// notification lui montre la fonction de l'app qui peut l'aider. La clé
  /// coupe TOUT (ni push, ni ligne du fil). La ligne des préférences ne
  /// s'affiche que drapeau `assistBridge` ouvert (serveur en mode `on`, qui
  /// connaît donc la clé).
  static const assistBridge = 'assist_bridge';

  /// Correctifs 57 (XC-06) — les PUSH des campagnes de l'équipe marquées
  /// promotionnelles (offre, mise en avant, annonce). Les messages de service
  /// ne la lisent pas. Depuis le chantier juridique 57 (App Store 4.5.4), le
  /// push promotionnel exige EN PLUS un opt-in explicite
  /// (`UserProfile.promotionsPushOptIn`, non par défaut) : l'interrupteur des
  /// préférences l'écrit, et retire cette clé quand l'élève accepte.
  /// L'e-mail promotionnel est un consentement à part
  /// (`UserProfile.promotionsEmailOptIn`, non par défaut).
  static const kpbPromotions = 'kpb_promotions';

  /// Automatisation des notifications (04/12/2026) — « une nouvelle bourse est
  /// dans l'app » (`new_scholarship`), envoyée à tous les comptes. La clé
  /// coupe TOUT (ni push, ni ligne du fil). La ligne des préférences ne
  /// s'affiche que drapeau `newScholarshipAlerts` ouvert : un backend plus
  /// ancien ne connaît pas la clé et la retirerait à l'écriture.
  static const newScholarship = 'new_scholarship';

  /// Même chantier — le rendez-vous du jour (`daily_content`) : une
  /// notification par jour au thème tournant (bourse, destination, parcours).
  /// La clé coupe TOUT. Ligne des préférences visible drapeau `dailyContent`
  /// ouvert seulement.
  static const dailyContent = 'daily_content';

  /// Every key this build understands. An unknown key coming back from a newer
  /// server is preserved as-is (see [applyOptOut]) rather than dropped, so an
  /// older app never silently re-enables a family it cannot render a row for.
  static const all = [
    dailyScholarship,
    weeklyDigest,
    parcoursWeekly,
    followedScholarshipUpdates,
    community,
    assistBridge,
    kpbPromotions,
    newScholarship,
    dailyContent,
  ];
}

/// Returns [current] with [type] added or removed. Unknown keys are carried
/// through untouched — this build must not clear a preference it doesn't know.
List<String> applyOptOut(
  List<String> current,
  String type, {
  required bool optOut,
}) {
  final next = current.toSet();
  if (optOut) {
    next.add(type);
  } else {
    next.remove(type);
  }
  final sorted = next.toList()..sort();
  return List.unmodifiable(sorted);
}
