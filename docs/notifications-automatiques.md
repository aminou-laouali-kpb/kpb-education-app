# Notifications automatiques

Mise en place le 04/12/2026. Ce document dit ce que l'app envoie toute seule, à qui, quand,
et comment l'allumer ou l'éteindre.

**Tout est éteint par défaut.** Rien ne part tant qu'une variable n'est pas mise à `true` sur
le serveur. Allumer une variable est une action de production : elle demande le feu vert du
propriétaire.

## Ce que l'app envoie

| Quoi | À qui | Quand | Variable qui l'allume | L'élève peut le couper |
| --- | --- | --- | --- | --- |
| **Nouvelle bourse dans l'app** | Tous les comptes | À midi, heure du pays de l'élève | `KPB_NEW_SCHOLARSHIP_PUSH_ENABLED` | Oui : « Nouvelles bourses » |
| **Rendez-vous du jour** (une bourse, une destination ou un parcours, à tour de rôle) | Les élèves | À 18 h, heure du pays de l'élève | `KPB_DAILY_CONTENT_ENABLED` | Oui : « Rendez-vous du jour » |
| **Nouvelle publication dans la communauté**, avec un extrait | Les membres de la communauté | Dès qu'elle est visible | `KPB_COMMUNITY_NEW_POST_PUSH_ENABLED` (et la communauté ouverte) | Oui : « Communauté » |
| **Réponse à ta publication**, avec le texte de la réponse | L'auteur et ceux qui suivent la discussion | Dès qu'elle est visible | Aucune : suit l'ouverture de la communauté | Oui : « Communauté » |
| **Message de l'équipe KPB** dans un dossier, avec le début du message | L'élève du dossier | Tout de suite | Aucune : suit la messagerie | Non (c'est une réponse à sa demande) |

Chaque notification laisse aussi une ligne dans le centre de notifications de l'app. Un élève
qui a manqué le push la retrouve là.

## Les garde-fous

Ils s'appliquent à tout, sauf au message de l'équipe (réponse directe à l'élève) :

- **Heures calmes** : aucun push entre 21 h et 8 h, heure du pays de l'élève. La ligne entre
  quand même dans le centre de notifications.
- **Plafond** : 3 pushs au plus par élève sur 24 h, tous types confondus
  (`KPB_PUSH_MAX_PER_DAY`). Au-delà, la ligne est écrite sans push.
- **Jamais deux fois** : une même bourse, une même publication ou un même message n'est
  annoncé qu'une fois par personne, même si le serveur redémarre ou rejoue son passage.
- **Communauté** : au plus 2 annonces de nouvelles publications par membre sur 24 h
  (`KPB_COMMUNITY_NEW_POST_DAILY_MAX`). Rien n'est envoyé à l'auteur, à un membre banni, ni
  entre deux membres dont l'un a bloqué l'autre. Une publication retenue par le filtre n'est
  annoncée qu'une fois validée par la modération.

## Détail de chaque envoi

### Nouvelle bourse dans l'app

- « Nouvelle » veut dire : fiche publique (active, approuvée, vérifiée, non expirée) créée
  depuis moins de 14 jours (`KPB_NEW_SCHOLARSHIP_MAX_AGE_DAYS`).
- Une seule bourse : le push donne son nom et ouvre sa fiche. Plusieurs le même jour : un
  seul push « 3 nouvelles bourses dans l'app », qui ouvre la liste.
- Heure réglable : `KPB_NEW_SCHOLARSHIP_HOUR` (12 par défaut).
- **Le jour où on l'allume**, les bourses créées dans les 14 derniers jours sont annoncées en
  une fois, dans un seul push groupé.
- Limite : une fiche restée « en attente » plus de 14 jours avant d'être approuvée n'est pas
  annoncée automatiquement. On peut l'annoncer par une campagne depuis l'admin.

### Rendez-vous du jour

- Jour 1 : une bourse. Jour 2 : une destination. Jour 3 : un parcours (vidéo ou récit écrit).
  Puis on recommence, avec un contenu différent à chaque tour.
- Si un thème est vide ce jour-là (aucune bourse ouverte, par exemple), le suivant le remplace.
- Heure réglable : `KPB_DAILY_CONTENT_HOUR` (18 par défaut).
- L'ancienne « bourse du jour » (`KPB_DAILY_SCHOLARSHIP_ENABLED`, 19 h) existe toujours. Si les
  deux sont allumées, le rendez-vous du jour ne propose plus de bourse, pour ne pas en envoyer
  deux le même soir. **Conseil : n'allumer que le rendez-vous du jour.**
- La destination s'ouvre directement à partir de la version 59 de l'app. Sur une version plus
  ancienne, le push ouvre l'accueil.

### Communauté

- Nouvelle publication : le push montre le titre et le début du texte, et ouvre la discussion.
- Réponse : le push montre le début de la réponse. Si plusieurs réponses arrivent avant que
  l'élève ait lu, elles sont regroupées (« 3 nouvelles réponses »).
- Le texte montré est celui d'une publication déjà visible de tous les membres, donc déjà
  passé par le filtre anti-arnaque (numéros de téléphone, liens).

### Message de l'équipe

- Titre : « Prénom t'a répondu ». Corps : le début du message. Le tap ouvre le dossier.
- Plusieurs messages de l'équipe en moins de 2 minutes : une seule notification.
- Correction du 04/12 : quand l'équipe écrivait par la messagerie instantanée, l'élève
  recevait deux pushs pour le même message. Il n'en reçoit plus qu'un.

## Allumer, dans l'ordre conseillé

1. Vérifier d'abord, sur un vrai téléphone, qu'un push arrive (voir la recette de la 59).
   Tant que ce n'est pas prouvé, allumer ces variables n'envoie rien d'utile.
2. `KPB_NEW_SCHOLARSHIP_PUSH_ENABLED=true` — peu d'envois, forte valeur. Action
   `new-scholarship-push-on`.
3. `KPB_DAILY_CONTENT_ENABLED=true` — un push par jour et par élève. Action `daily-content-on`.
4. `KPB_COMMUNITY_NEW_POST_PUSH_ENABLED=true` — seulement une fois la communauté ouverte. Action
   `community-new-post-push-on`.

Chaque variable se pose depuis GitHub : Actions → **VPS ops** → choisir l'action. Une action
`-on` simule d'abord (case « dry_run » cochée) ; décocher pour appliquer. Elle écrit la variable,
relance le service `api` et vérifie que le serveur lit bien la nouvelle valeur. Pour éteindre :
l'action `-off` du même nom, qui agit tout de suite.

## Ce qui n'est pas fait

- Pas de ciblage par profil : la nouvelle bourse part à tous, même si le niveau ou le pays ne
  correspond pas à l'élève.
- Pas de vidéo TikTok ou YouTube « du jour » en dehors des parcours vidéo déjà dans l'app.
- Pas de statistiques d'ouverture propres à ces envois dans l'admin (les lignes existent dans
  la base, type `new_scholarship`, `daily_content`, `community_new_post`, `case_message`).

## Pour les développeurs

- `backend/src/modules/scholarships-index/new-scholarship-announcer.service.ts`
- `backend/src/modules/notifications/daily-content.service.ts`
- `backend/src/modules/community/community-notifications.service.ts` (`postPublished`, `replyPosted`)
- `backend/src/modules/cases/cases.service.ts` (`notifyStudentOfReply`)
- Clés de désinscription : `backend/src/common/notification-types.ts` et
  `lib/app/core/data/notification_opt_out.dart` (`new_scholarship`, `daily_content`).
- Les interrupteurs de l'app ne s'affichent que si le serveur sert `features.newScholarshipAlerts`
  ou `features.dailyContent` à `true` (`GET /app-config`).
- Aucune migration.
