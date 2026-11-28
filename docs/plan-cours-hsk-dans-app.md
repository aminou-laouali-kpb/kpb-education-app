# Plan — les cours HSK dans l'app (HSK 1 puis les niveaux suivants)

28/11/2026. Plan seulement : rien n'est codé.

## Point de départ

- **Contenu prêt** : HSK 1, 62 leçons, en ligne sur YouTube en « non répertoriée ».
  `~/Downloads/hsk-course/manifest.json` (schéma 2.0.0) porte pour chaque leçon : ordre, slug, titres FR/EN, type (vocab, grammaire, dialogue, méthode), durée, `youtubeVideoId`.
  Le manifest est déjà prévu pour plusieurs niveaux : `modules[]`, avec un `hskLevel` par module.
- **Dans l'app, un module « Academy » existe mais il dort** :
  - un écran de lecture (`lib/app/features/academy/academy_player_screen.dart`) avec le lecteur YouTube intégré (`youtube_player_flutter`) et la liste des leçons ;
  - aucune route n'y mène ;
  - les données sont fictives (`academy_data.dart`) ;
  - un « achat » qui ne fait que marquer le cours comme acheté sur le téléphone.
- **En base**, les tables `AcademyCourse` et `AcademyLesson` existent. Il n'y a aucune route API, aucune page admin, et le prix est obligatoire.

## Principe : un « catalogue de cours » générique, pas un écran HSK 1 codé en dur

Ajouter HSK 2, HSK 3, etc. (ou tout autre cours vidéo) doit se faire **sans nouvelle version de l'app**, en trois gestes :

1. importer le manifest ;
2. relire dans l'admin ;
3. cliquer « Publier ».

## Lots

### Lot 1 — Base de données
- Faire évoluer `AcademyCourse` :
  - ajouter `slug` (unique), `track` (« hsk »), `level` (1…9), `order`, `status` (brouillon / publié / bientôt) ;
  - rendre le prix facultatif, puis le retirer de l'affichage.
- Faire évoluer `AcademyLesson` :
  - ajouter `slug`, `type` (vocab / grammaire / dialogue / méthode) et `youtubeVideoId` ;
  - ajouter `contentVersion`, pour savoir de quelle version du manifest vient la leçon.
- Laisser `AcademyPurchase` de côté : aucune vente dans l'app (voir les décisions).

### Lot 2 — Import du manifest
- Créer un script `backend/scripts/import-course-manifest.ts <manifest.json>`. Il lit tous les `modules[]` et met à jour cours et leçons par slug.
  - On peut le relancer sans créer de doublons.
  - Un cours nouveau arrive en **brouillon**.
  - Le script refuse une leçon sans `youtubeVideoId`.
- Mode `--dry-run` : il affiche ce qui changerait sans rien écrire.

### Lot 3 — API
- Pour l'app :
  - `GET /content/courses` : les cours publiés ou « bientôt », groupés par parcours ;
  - `GET /content/courses/:slug` : un cours et ses leçons dans l'ordre.
- Pour l'admin : la liste de tous les cours, plus publier / dépublier / passer en « bientôt ».
- Ajouter des tests unitaires et un test d'intégration sur Postgres jetable : un brouillon n'est jamais servi à l'app.

### Lot 4 — Admin
- Créer une page « Cours » :
  - la liste des cours avec leur nombre de leçons et leur statut ;
  - le détail des leçons (titre, durée, lien YouTube cliquable) ;
  - les boutons de statut.

### Lot 5 — App : l'espace « Cours »
- **Écran Cours** : des cartes par niveau.
  - Un niveau publié affiche « HSK 1 · 62 leçons · 3 h 40 ».
  - Un niveau à venir affiche « HSK 2 · bientôt ».
- **Écran d'un cours** : l'écran de lecture existant, remis à neuf.
  - En haut, la vidéo intégrée.
  - En dessous, le titre de la leçon et le bouton « Leçon suivante ».
  - Puis la liste groupée par type (Vocabulaire, Grammaire, Dialogue), avec une coche sur les leçons vues.
- **Progression** : enregistrée sur le téléphone en v1, en reprenant là où l'élève s'est arrêté. Elle sera synchronisée avec le compte dans un second temps.
- Retirer les faux cours Fulbright / Canada et la logique d'achat.
- Textes en FR et EN.
- Ajouter un interrupteur serveur `features.courses` (même mécanique que `features.eef`) : le code part fermé dans une version, et on ouvre le jour voulu sans repasser par Apple.
- Ajouter des événements PostHog : cours ouvert, leçon lancée, leçon terminée.

### Lot 6 — Mise en ligne
- Viser la **build 60** : la 59 est en cours, on n'y mêle rien.
- Déroulé :
  1. déployer le serveur ;
  2. importer HSK 1 ;
  3. relire dans l'admin ;
  4. publier ;
  5. ouvrir l'interrupteur.
- Faire une vérification sur appareil réel : le lecteur intégré se comporte mal en simulateur.

### Plus tard (hors de ce plan)
- **Quiz dans l'app** : les fichiers de leçon contiennent déjà `quiz` et `recap`, qu'on pourra afficher après la vidéo.
- Synchroniser la progression avec le compte.
- Ajouter des sous-titres YouTube, à partir des textes FR/zh des leçons.

## Décisions du propriétaire (28/11/2026)

1. **Accès** :
   - **HSK 1 est gratuit.**
   - **HSK 2 et suivants sont réservés.** L'accès est ouvert par l'équipe KPB, après discussion, uniquement aux étudiants qui préparent une candidature à la bourse CSC.
2. **Connexion obligatoire**, pour tous les cours, HSK 1 compris.
3. **Emplacements** : le menu Outils et la page bourse CSC.
4. **Parcours** : HSK 1 → HSK 4, conforme au plan du cours (`manifest.json` déclare déjà `hsk-1` … `hsk-4`).
   - HSK 3 = seuil CSC Licence et année préparatoire (预科).
   - HSK 4 = seuil CSC Master et Doctorat.
   - L'objectif affiché à l'élève : « niveau 3 à 4 pour être éligible ».

## Ce que ces décisions ajoutent au plan

### Accès réservé (lots 1, 3, 4, 5)
- **Base** :
  - ajouter un champ `access` sur le cours : `free` (avec compte) ou `granted` ;
  - créer une table `AcademyCourseAccess` : élève, cours ou parcours, accordé par (admin), date, expiration facultative, motif (« candidat CSC »).
- **Serveur** : les leçons (et leurs identifiants YouTube) d'un cours `granted` ne sont envoyées qu'aux élèves qui ont l'accès. Sans accès, l'app reçoit la fiche du cours, sans les leçons.
- **Admin** : un bouton « Donner l'accès » sur la fiche d'un utilisateur (et la liste des accès accordés, révocables).
- **App** : une carte HSK 2 / 3 / 4 verrouillée, avec « Réservé aux candidats bourse CSC » et un bouton « En parler à un conseiller ». Ce bouton ouvre WhatsApp avec un message prérempli, comme le reste de l'app.
- **Limite connue** : les vidéos sont « non répertoriées ». Une personne qui a le lien d'une leçon HSK 2 peut la partager hors de l'app. Si ça devient un problème, passer les niveaux réservés en vidéos privées hébergées ailleurs. C'est hors de ce plan.

### Apple
- Ouvrir un cours **gratuitement** à des élèves choisis par l'équipe ne pose pas de problème.
- En revanche, il ne faut **jamais** présenter l'accès HSK 2+ comme une contrepartie d'un paiement (Pass Bourses payé sur le web, mobile money…). Ce serait du contenu numérique vendu hors du système d'achat d'Apple (règle 3.1.1).
- Dans l'app, la formulation reste « réservé aux candidats CSC », sans prix.

### Objectif HSK sur la page bourse CSC
- Ajouter un encadré « Niveau demandé : HSK 3 (Licence) / HSK 4 (Master, Doctorat) ».
- Y mettre la progression de l'élève dans le parcours et l'accès direct au cours.

## État au 28/11/2026 (branche `feat/cours-hsk`)

Fait :

- **Serveur** :
  - migration `20261128120000_course_catalog_access` ;
  - module `courses` ;
  - `courses:import` ;
  - interrupteur `features.courses` (`KPB_COURSES_ENABLED`) ;
  - suppression de compte et export incluent les accès.
- **Admin** : page `/cours`.
- **App** : les éléments suivants, l'ancien module « Academy » fictif étant retiré (faux cours, faux achat, ancien lecteur).
  - l'écran Cours ;
  - le lecteur ;
  - l'entrée Outils ;
  - la carte « Prépare le test HSK » sur la fiche des bourses.

Écarts par rapport au plan :

- **Leçons dans l'ordre du cours**, et non regroupées par type. Le cours alterne vocabulaire, grammaire et dialogue par unité : les regrouper casserait la progression. Chaque leçon porte son type.
- **Carte HSK** : affichée sur toute bourse en Chine (`countryId = chn`) et sur toute bourse dont le titre dit CSC / « Chinese Government Scholarship » / « gouvernement chinois ». Le catalogue n'a pas de fiche CSC unique.
- **Leçon « vue »** : à 90 % de la vidéo, ou à la fin.

## Mise en ligne (après fusion, avec la build 60)

1. Déployer le serveur, ce qui applique la migration.
2. Copier `manifest.json` sur le serveur, puis lancer l'import :
   - `npm run courses:import -- manifest.json` : aperçu ;
   - puis la même commande avec `--apply`.
3. Dans l'admin, page Cours :
   - relire HSK 1 et le publier ;
   - passer HSK 2 à 4 en « Annoncer bientôt ».
4. Envoyer la build 60 aux stores (feu vert du propriétaire).
5. Une fois la 60 en ligne : `KPB_COURSES_ENABLED=true`, puis redémarrer l'API. L'entrée Outils et la carte apparaissent.
6. Faire une vérification sur un vrai téléphone : lecture, « Leçon suivante », coche « vue », cours réservé → WhatsApp.
