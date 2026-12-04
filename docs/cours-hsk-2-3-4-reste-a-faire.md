# Cours HSK : état au 28/11/2026 et reste à faire pour HSK 2, 3 et 4

## 1. Ce qui est prêt (HSK 1)

| Élément | État |
|---|---|
| Vidéos | 62 leçons en ligne sur YouTube (« non répertoriées »), 4 h 38 |
| Parties | 15 parties ; chaque partie se termine par un dialogue et porte son nom |
| Quiz | 186 questions (3 par leçon) : écoute avec le son lent et naturel, lecture, compréhension |
| Quiz de partie | Questions des leçons de la partie, mélangées, 12 au plus ; validée à 70 % |
| Guide PDF | 116 pages : méthode, planning de 8 semaines, tons, examen, 15 parties (vocabulaire, grammaire, dialogue, auto-test, fiche de révision, grille d'écriture), 300 mots officiels, corrigé |
| App | Outils → Cours HSK, carte « Prépare le test HSK » sur les bourses en Chine / CSC, quiz, guide PDF, progression |
| Admin | Page « Cours » : publier, annoncer « bientôt », ouvrir l'accès d'un élève par e-mail |

Le code est sur la branche `feat/cours-hsk`. Ni poussée ni fusionnée : `main` est gelée jusqu'à l'envoi de la 59.

**Restent pour HSK 1 :**

- les 2 examens blancs prévus par le plan du cours (64 vidéos au total) ;
- la relecture par un locuteur natif des points C002 et C006 de l'audit ;
- le son des quiz dans le guide imprimé : par nature, il n'existe que dans l'app.

## 2. Ce qui est déjà générique (rien à recoder pour HSK 2, 3, 4)

- **App, serveur et admin.** Ils ne connaissent ni HSK 1 ni aucun niveau en particulier. Un niveau = un module du manifest.
- **`npm run courses:bundle`** lit tous les modules, les fichiers de leçons, les sons des quiz et le guide PDF.
- **Les parties** se découpent seules (une partie se termine par un dialogue).
- **`scripts/build_student_guide.py hsk-2`** produit le guide du niveau à partir de ses leçons et des mots officiels de ce niveau.
- **L'accès réservé** (HSK 2+) est déjà en place. Un nouveau niveau arrive en brouillon, réservé, puis s'annonce « bientôt » et se publie dans l'admin.

**Conditions pour chaque nouveau niveau :**

- garder le schéma de leçon 2.0.0, quiz compris ;
- garder le rythme vocabulaire, vocabulaire, grammaire, dialogue ;
- mettre `youtubeVideoId` dans le manifest une fois les vidéos en ligne.

## 3. Ce qu'il faut produire

Estimation au rythme du HSK 1 : 10 mots par leçon de vocabulaire, et une partie = 2 leçons de vocabulaire + 1 de grammaire + 1 dialogue.

| Niveau | Mots nouveaux (cumul) | Parties | Leçons vidéo (env.) | Particularités (plan du cours) |
|---|---|---|---|---|
| HSK 2 | 200 (500) | ≈ 10 | ≈ 42 avec méthode et examens blancs | vie quotidienne, autonomie à l'université ; 100 caractères à écrire partagés avec HSK 1 |
| HSK 3 | 500 (1 000) | ≈ 25 | ≈ 100 | pinyin retiré progressivement, oral HSKK intégré ; seuil CSC Licence et année préparatoire |
| HSK 4 | 1 000 (2 000) | ≈ 50 | ≈ 200 | rédaction guidée, stratégies d'examen chronométrées, oral couplé ; seuil CSC Master et Doctorat |

**Ordre de grandeur du temps.** HSK 1 a demandé environ une semaine de production (19 → 24/11), puis l'audit et les corrections (25 → 27/11). En gardant le même rythme :

- HSK 2 : environ 1 à 1,5 semaine ;
- HSK 3 : environ 2 à 3 semaines ;
- HSK 4 : environ 4 à 6 semaines.

**Goulots d'étranglement :**

- la génération des voix et le rendu vidéo ;
- le contrôle qualité. Le propriétaire ne parle pas chinois : il faut un relecteur natif à partir du HSK 3, où le pinyin disparaît et où l'oral compte.

## 4. Lancement avec l'ouverture CSC (dans 2 semaines)

L'ordre est imposé par le gel de la 59 :

1. Envoyer la 59, puis fusionner `feat/cours-hsk` (avec la mise à jour de la checklist, qui attend une seule migration).
2. Déployer le serveur (migration), puis copier `kpb-course-bundle.json` sur le serveur et lancer `courses:import` (aperçu, puis `--apply`).
3. Dans l'admin : publier HSK 1, et annoncer HSK 2, 3 et 4 « bientôt ».
4. Bâtir la **60** (le lecteur audio des quiz exige un binaire neuf), puis la faire passer en revue App Store / Play (1 à 3 jours).
5. Une fois la 60 en ligne : `KPB_COURSES_ENABLED=true`, puis redémarrer l'API.
6. Faire une vérification sur un vrai téléphone : vidéo, quiz avec le son, guide PDF, cours réservé → WhatsApp.

**Recommandation.** Lancer au moment de l'ouverture CSC avec :

- HSK 1 complet ;
- le guide ;
- les quiz ;
- HSK 2 à 4 annoncés.

Produire ensuite HSK 2 en priorité, puis HSK 3. Ouvrir chaque niveau dès qu'il est publié : c'est possible sans nouvelle version de l'app. Dire aux candidats de vérifier l'exigence HSK de leur programme : elle change selon la langue d'enseignement et l'université.

## 5. Décisions à prendre

1. Un relecteur natif (enseignant ou étudiant chinois) pour valider HSK 2 et suivants. Sans lui, le niveau de garantie reste celui du HSK 1 : contrôles automatiques et Whisper.
2. L'ordre de production après HSK 2 : HSK 3 d'abord (seuil Licence), ou HSK 4 en parallèle pour les candidats Master ?
3. Mettre le dossier du cours (`~/Downloads/hsk-course`) sous Git. Il contient le générateur du guide, le fichier de cours et les sources ; aujourd'hui, rien n'en garde l'historique.
