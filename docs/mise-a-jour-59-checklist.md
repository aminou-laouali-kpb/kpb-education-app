# Mise à jour 2.3.1 (59) — la checklist du 09/11/2026

> **✅ TERMINÉE : la 59 est en vente (App Store le 11/12/2026, Google Play constaté le 26/12/2026).
> La suite est dans `docs/mise-a-jour-60-checklist.md`.** Le contenu ci-dessous est conservé tel
> qu'écrit ; ce qui s'est vraiment passé à l'envoi (notes de revue avec un paragraphe « COURSES »,
> cours ouverts, Google Play à 100 % d'emblée) est au registre, entrée « Envoi de la build 59 ».

> **Ce que ce fichier est.** L'ordre exact des opérations pour vérifier, archiver, recetter,
> soumettre et déployer **par étapes** la 59, avec les commandes. Il **succède** à
> `docs/mise-a-jour-58-checklist.md`. La 58 (`5332a128`, téléversée le 08/11/2026 sur App Store
> Connect et en test interne Play, jamais soumise) ne part pas en revue : décision du propriétaire
> du 09/11/2026, « je veux qu'il y ait tout déjà ». Ce que la 59 ajoute : l'espace parent sans
> prix (onglet « Accompagnement », « Demander le tarif »), « Premium » → « Pass Karatou », la
> carte invité « Découvre les bourses pour lesquelles tu es éligible » (derrière
> `scholarshipMatch`), « Déjà un compte ? » à l'entrée, la messagerie du dossier dans les deux
> sens (derrière le nouveau drapeau `caseMessaging`, fermé par défaut) et la compétition des
> ambassadeurs corrigée. Les textes à coller sont dans `docs/release-59-store-pack.md` (ce qui
> change) et `docs/release-57-store-pack.md` (tout le reste) ; la recette appareil dans
> `docs/device-qa-build59.md` ; l'historique dans `docs/release-ledger.md`.
>
> **État de départ — relevé du 09/11/2026** : **2.3.0 en vente** sur l'App Store (depuis le
> 07/10/2026) et sur Google Play ; la `2.3.1 (58)` est sur App Store Connect et en test interne
> Play, **non soumise** ; aucune 2.3.1 n'a jamais été en vente. Backend de production `5332a128`
> (le commit archivé de la 58, déployé après son envoi le 08/11/2026). Les drapeaux n'ont pas été
> remesurés depuis le 07/11/2026 : l'étape 2 le fait.
>
> **Révision du 13/11/2026 — la production a pris de l'avance sur la build.** Le backend et
> l'admin ont été déployés le 13/11/2026 sur `main` (`1034bb01` à 06 h 23 UTC, puis `b730a4ef` à
> 07 h 10 UTC, run 43383015342), **avant** l'archive de la 59 : la production sert le serveur de
> la 59 **plus** les correctifs sans build de l'audit (#412, #415). Le préflight en
> `tolerates-old` exige une production **en retard** sur la build : il ne peut plus passer.
> Décision du propriétaire du 13/11/2026 : **la 59 se construit sur le code que sert la
> production**, et le préflight passe en **`requires-new`** (production = `RELEASE`, exactement).
> Conséquence : la 59 embarque aussi #414 (catalogue de repli : Québec, francophonie hors Québec,
> trois universités américaines, Belgique, Allemagne). Les étapes 0.3, 1, 2, 5, 6 et 9 sont
> réécrites en ce sens ; le reste ne change pas.
>
> **Mise à jour du 14/11/2026 — la production sert `92a5fea1`.** Après la révision, cinq PR ont
> été fusionnées puis déployées au feu vert du propriétaire (#417 à #421 ; dernier déploiement :
> run 43639436240, 14/11/2026 à 20 h 52 UTC, contrôle de santé vert). Côté serveur, seule #421
> change du code : le SQL brut ne dépend plus du fuseau horaire de la base (aucune migration,
> aucune route nouvelle). Les autres touchent la CI, les tests, un runbook et cette checklist.
> **La fusion de cette mise à jour déplace à son tour la tête de `main`** (documents seulement) :
> la redéployer (🔒, feu vert du propriétaire), puis relever `RELEASE` (§0.3) — jamais
> `92a5fea1` écrit de mémoire.
>
> **Mise à jour du 04/12/2026 — les cours entrent dans la 59.** Décision du propriétaire du
> 04/12/2026 : la 59 part **avec** la partie « Cours » (HSK, CSCA, anglais), derrière le drapeau
> `features.courses` (`KPB_COURSES_ENABLED`, **fermé** par défaut) ; les liens YouTube arrivent
> ensuite par import côté serveur, sans nouvelle build. Conséquences, toutes reprises plus bas :
> **un déploiement est de nouveau dû** avant l'archive (🔒) ; **deux migrations additives de
> plus** (`20261128120000_course_catalog_access`, `20261204120000_course_pending_access`) ; **une
> dépendance native de plus** (`just_audio`, sons des quiz : `pubspec.lock` et `ios/Podfile.lock`
> bougent) ; la recette appareil gagne une section « Cours » (`docs/device-qa-build59.md`).
> L'accès aux cours réservés se donne dans l'admin (recherche d'élèves) ou par l'entrée n8n
> (`KPB_COURSE_ACCESS_WEBHOOK_SECRET`, vide = fermée) : jamais contre un paiement dans l'app.
>
> **Relevé du 08/12/2026 — quatre PR de plus, la production sert `8912c535`.** Depuis la PR des
> cours (#437), `main` a reçu #438 (envois automatiques : nouvelle bourse, rendez-vous du jour,
> communauté, message de l'équipe — tous **fermés** par défaut, aucune migration), #439
> (convertisseur du manifest du cours d'anglais, outil serveur), #440 (actions VPS pour ouvrir
> et fermer « Cours » et les annonces, CI seulement) et #427 (inscription : 241 pays et
> indicatifs, avec une recherche ; Sahara occidental et Kosovo exclus par décision du
> propriétaire ; app seulement). `8912c535` (#427) a été déployé le 07/12/2026 (run 47898499869,
> 19 h 06 UTC ; `/api/health/version` = `8912c535`). Le préflight du 07/12/2026 (run
> 47918332812) a échoué **sur la fraîcheur de la sauvegarde seulement** (12,6 h pour 8 h au
> plus) : le relancer. Mesuré le 08/12/2026 : `courses`, `caseMessaging`, `community` =
> `false`. **La fusion de ce relevé déplace à son tour la tête de `main`** (documents et leur
> test) : la redéployer (🔒), puis relever `RELEASE` (§0.3).
>
> **🔒 = étape de distribution ou de production.** Déploiement du backend, AAB importé, IPA
> envoyée, soumission, élargissement d'un palier, ouverture d'un drapeau :
> **aucune ne se fait sans le feu vert explicite du propriétaire, donné pour cette étape.** Le reste (lire, comparer,
> lancer un préflight en lecture seule) se fait librement.
>
> **Ce que la mise à jour ne fait PAS** : déployer un autre commit que `RELEASE` avant la fin du
> préflight, ouvrir `features.courses` avant la mise en vente de la 59 et l'import des cours, ouvrir
> `features.caseMessaging` en dehors d'une fenêtre de recette refermée avant la soumission, ouvrir
> `features.scholarshipMatch`, `features.onboardingV2`, `features.community`,
> `features.assistBridge` ou les drapeaux du parrainage, passer le mode d'ouverture hors de
> `legacy`, relever `KPB_MIN_APP_VERSION`, envoyer une notification de masse, lancer
> `roll-omnes-fall-2027`. Tout cela vient après, dans l'ordre du pack 57 §5 et §6 et de l'étape 9.

## Ce qui change par rapport à la checklist de la 58

- **Version attendue : `2.3.1 (59)`.** Même version marketing que la 58 : la 2.3.0 est en vente,
  App Store Connect refuse une version qui ne lui est pas strictement supérieure (ITMS-90062), et
  la 2.3.1 n'a jamais été soumise. Le numéro 58 est consommé (téléversé chez Apple et chez
  Google) : la 59 en est le successeur direct. La 58 ne repart pas.
- **Couplage backend : `requires-new`** (révisé le 13/11/2026 ; la 58 et la première version de
  cette checklist disaient `tolerates-old`). La production sert déjà le serveur de la 59 : le
  préflight exige qu'elle serve **exactement** `RELEASE`. Les replis de l'app restent dans le
  code (registre, entrée « Préparation de la build 59 ») et protègent la 59 si le serveur devait
  revenir en arrière :
  - `features.caseMessaging` **absente** (serveur de la 58) vaut `false` : le dossier renvoie vers
    WhatsApp exactement comme la 58 ; ouverte, la saisie utilise `POST /cases/:id/messages`, déjà
    servie par la production ;
  - `me.ineligible` absent vaut 0 (pas de ligne « Ne comptent pas ») ; `competition.phase` absent
    laisse le non-participant comme avant ; sans `code` dans un 403, les refus de code se lisent au
    message anglais du serveur ; sans `campaign.rulesUrl`, le lien du règlement vient du classement
    public, sinon de sa page ;
  - la carte invité suit `features.scholarshipMatch`, déjà servie (fermée).
- **Le serveur de la 59 est en production depuis le 13/11/2026** (étape 1) : routes
  `/admin/cases/:id/messages`, notification de réponse, alerte e-mail, clé `caseMessaging`
  (servie à `false`), compétition, et la migration additive
  `20261109120000_case_message_case_created_idx`. **Plus aucun déploiement n'est dû** pour la 59 ;
  la recette de la messagerie se joue directement contre la production.
- **Durcissement du 10/11/2026 (audit avant l'archive).** Dix
  corrections entrent dans la 59 parce qu'elles exigeaient une build : un dossier trop long
  n'est plus refusé ; le numéro WhatsApp peut être servi par le serveur
  (`support.whatsappNumber`) ; la dernière réponse de `/config/app` est gardée sur le téléphone
  et relue au retour au premier plan ; la garde de mise à jour se rejoue à chaque réponse fraîche
  du serveur ; un avis peut être affiché en haut de l'accueil (`notice`) ; la recherche
  ignore les accents ; la sonde « hors ligne » vise l'API de KPB ; les liens `kpb://` et les
  raccourcis de l'icône respectent l'écran d'entrée ; les parcours se rafraîchissent ; l'écran
  d'erreur de démarrage a une issue. Les deux clés nouvelles (`support.whatsappNumber`,
  `notice`) valent « rien à faire » quand elles manquent ; la production les sert à `null`
  depuis le 13/11/2026.
- **Dépendances et manifestes : rien ne bouge** depuis la 58. `pubspec.yaml` ne change que par sa
  ligne `version:` (étape 0.3).
- **Le préflight de l'IPA exportée (`--app`) reste obligatoire**, comme pour la 58.
- **Recette en un seul temps** (étape 6, révisée le 13/11/2026) : contre la production, qui sert
  déjà le serveur de la 59, messagerie comprise, sur la fiche `docs/device-qa-build59.md`. Le
  « temps A » (la 59 face au serveur de la 58) n'est plus jouable.
- **Notes de revue recomptées** : plus aucun prix affiché (onglet parent « Accompagnement ») et
  `features.caseMessaging` déclarée parmi les fonctions activables à distance ; le pack 59 §3
  remplace les packs 57 §3 et 58 §3.

## 0. Ce qui doit être vrai avant d'archiver

### 0.1 Décisions à avoir prises AVANT d'archiver

| | Décision | Conséquence sur l'archive |
|---|---|---|
| **a** | **Version marketing** : `2.3.1`, inchangée depuis la 57 | Posée par la PR de préparation (§0.2) |
| **b** | **Textes compilés de la 59** : « Accompagnement », « Demander le tarif », « Les tarifs se demandent à votre conseiller KPB, sur WhatsApp », la carte invité (« Découvre les bourses pour lesquelles tu es éligible », « Créer mon compte et voir mes bourses »), « Déjà un compte ? Utilise le même Google ou le même e-mail » | Textes **compilés** : après l'archive, ils ne changent qu'avec une 60. À VALIDER (propriétaire) |
| **c** | **Messagerie du dossier** : qui répond depuis l'administration, et dans quel délai | Ne bloque pas l'archive (drapeau serveur, fermé à la revue) ; bloque son **ouverture** (étape 9). À VALIDER (propriétaire) |
| **d** | **Notes de version** : la puce « Parents » du pack 59 §2, ou le texte du pack 57 §2 / 58 §2 tel quel | Ne bloque pas l'archive (texte de console). À VALIDER (propriétaire) |
| **e** | **Drapeaux fermés à la revue** : `scholarshipMatch`, `onboardingV2`, `eefHelpBubble`, `eefPrivateSchools`, les trois drapeaux du parrainage, `community`, `assistBridge`, **`caseMessaging`** | Les notes de revue les disent « OFF at review time » : ils restent fermés jusqu'à l'approbation. **La compétition reste fermée pendant la revue** ; l'ouvrir oblige à réécrire et recompter les notes (pack 59 §3) |

### 0.2 La PR de préparation de la 59 (avant de relever `RELEASE`)

> **Fait le 09/11/2026** (branche `claude/59-papers`, sur `claude/build-59`, à fusionner avant de
> relever `RELEASE`) : les points 1 à 6 ci-dessous sont posés.

1. `pubspec.yaml` : `version: 2.3.1+59`.
2. `scripts/preflight-ios-archive.sh` : `EXPECTED_BUILD="59"`, `EXPECTED_VERSION="2.3.1"` ;
   `scripts/preflight-android-aab.sh` : `EXPECTED_VERSION_NAME="2.3.1"`,
   `EXPECTED_VERSION_CODE="59"` (gardés par `test/release/artifact_signing_contract_test.dart`).
   Version marketing EN VENTE : `2.3.0` (registre, inchangée).
3. `docs/release-ledger.md` :
   - « Version marketing EN VENTE : `2.3.0` » ne change pas (la 2.3.1 n'est pas en vente) ;
   - la ligne `58` passe sous **Consommés** : téléversée le 08/11/2026, commit archivé `5332a128`,
     jamais soumise, remplacée par la 59 sur décision du propriétaire du 09/11/2026 ;
   - une ligne `59` sous **Courant**, à l'état « avant l'archive » (« EN COURS (archive à faire) :
     non téléversée, non soumise », marqueur `<RELEASE>`).
4. `test/release/mise_a_jour_58_checklist_test.dart` ne lit plus la version ni l'état courant du
   dépôt : il garde le document de la 58. `test/release/mise_a_jour_59_checklist_test.dart` prend
   le relais.
5. Les papiers de la 58 reçoivent un bandeau « REMPLACÉE par la 59 », sans réécriture.
6. Actions **VPS ops** `case-messaging-on` / `case-messaging-off` (même forme que
   `scholarship-match-on` / `-off`), et la clé `caseMessaging` au tableau des drapeaux du pack 57
   §5.

### 0.3 L'état à constater

Dans la suite, **`RELEASE`** = le SHA complet (40 caractères) de la tête de `main`, **qui doit
être aussi le commit que sert la production** (révision du 13/11/2026 : `requires-new`). **Ordre
imposé : commit, PR, CI verte, fusion, déploiement de la tête de `main` (🔒), puis relever
`RELEASE`** ; ensuite **plus rien ne se fusionne sur `main` et plus rien ne se déploie** jusqu'à
la fin de l'étape 5 (le workflow Flutter CI partage son groupe de concurrence avec `main`, et le
préflight vérifie les CI du SHA exact et le SHA servi). Si une PR est fusionnée malgré tout :
redéployer la nouvelle tête (🔒, feu vert du propriétaire), puis relever `RELEASE` à nouveau.

```bash
git fetch origin
git rev-parse origin/main        # relever ce SHA complet (40 caractères)
```

```bash
export RELEASE=<SHA>             # coller ici le SHA relevé ci-dessus : jamais un SHA écrit de mémoire
test "$(git rev-parse origin/main)" = "$RELEASE" && echo "RELEASE = tête de main : OK"
PROD=$(curl -fsS https://api.kpbeducation.cloud/api/health/version | jq -r .sha)
test "$PROD" = "${RELEASE:0:${#PROD}}" && echo "production = RELEASE : OK"
```

```bash
git show "$RELEASE:pubspec.yaml" | grep '^version:'        # version: 2.3.1+59
git merge-base --is-ancestor 5332a128 "$RELEASE" && echo "archive de la 58 = ancêtre de RELEASE : OK"
git log --oneline --first-parent 5332a128.."$RELEASE"
#   attendu (relevé du 09/11/2026) : #409 (registre de la 58), puis la ou les PR de la 59
#   (branche claude/build-59 : 7b6804ad, 39fcd758, ce0138d7, 595a1813, c263f322, 0c19e934) et la
#   PR de préparation de la 59, puis la PR de durcissement du 10/11/2026 (branche
#   claude/build-59-durcissement, audit avant l'archive) — puis, relevé du 13/11/2026 :
#   #410 (la 59), #411 (durcissement), #413 (visite guidée), #414 (catalogue de repli),
#   #415 (verrous Postgres), #412 (correctifs sans build), #416 (CI) — puis, relevé du
#   14/11/2026 : #417 (runbook du catalogue), #418 (CI), #419 (cette checklist), #420 (tests
#   Postgres en UTC), #421 (SQL brut indépendant du fuseau) — puis #422 (cette checklist),
#   #423 (tests serveur hors UTC), #424 (visite guidée : plus d'erreur sur un shell démonté,
#   trouvée au simulateur le 14/11/2026 ; app seulement) — puis, relevé du 04/12/2026 : #429
#   (messagerie), #430 à #432 (audit du 22/11/2026), #435 (catalogue des bourses), #436 (bourse UP
#   Mastercard) si elle est fusionnée, et la PR des cours (#437, branche feat/cours-hsk : catalogue
#   « Cours », accès par élève, entrée n8n) — puis, relevé du 08/12/2026 : #438 (envois
#   automatiques), #439 (convertisseur du cours d'anglais), #440 (actions VPS), #427 (pays et
#   indicatifs à l'inscription) et la PR de ce relevé — et rien d'autre.
#   Une PR de plus : la nommer ici et arbitrer avant d'archiver.
git diff --stat 5332a128 "$RELEASE" -- pubspec.lock ios/Runner/Info.plist \
  ios/Runner/PrivacyInfo.xcprivacy android/app/src/main/AndroidManifest.xml android/app/build.gradle \
  ios/Podfile.lock
#   attendu : pubspec.lock et ios/Podfile.lock SEULEMENT, pour just_audio et ses dépendances
#   (sons des quiz des cours, 04/12/2026) ; aucun manifeste ne bouge depuis la 58.
git diff -U0 5332a128 "$RELEASE" -- pubspec.yaml | grep '^[+-]' | grep -v '^+++\|^---' | grep -v '^[+-][[:space:]]*#'
#   exactement trois lignes :
#     -version: 2.3.1+58
#     +version: 2.3.1+59
#     +  just_audio: ^0.10.6
git ls-tree -r --name-only "$RELEASE" | grep -c '^pubspec_overrides.yaml$'   # 0 : le fichier ne doit pas être suivi
git show "$RELEASE:pubspec.lock" | grep -c 'onesignal_flutter'                # 0
```

Si une commande affiche autre chose que l'attendu, **ne pas archiver** : arbitrer d'abord (un
`pubspec_overrides.yaml` local réécrit `pubspec.lock` : voir la checklist de la 56, étape 0).

## 1. Serveur et admin — déjà en production depuis le 13/11/2026 🔒

**Révision du 13/11/2026.** La production a servi le backend de la 58 (`5332a128`) jusqu'au
13/11/2026 ; elle sert depuis `b730a4ef` (déployé par `deploy.yml`, `scope` = `full`, run
43383015342, contrôle de santé vert) : le serveur de la 59, plus #414, #415, #412 et #416.
Mesuré le 13/11/2026 à 07 h 11 UTC : `features.caseMessaging` = `false`, `support.whatsappNumber`
= `null`, `notice` = `null`. **Mise à jour du 14/11/2026** : la production sert `92a5fea1`
(run 43639436240, contrôle de santé vert), soit en plus #417 à #421 ; remesuré à 20 h 54 UTC :
mêmes valeurs (`false`, `null`, `null`). Le contrôle : l'archive de la 58 est un ancêtre de `RELEASE`,
l'écart serveur est celui listé ci-dessous, et **la production sert exactement `RELEASE`**
(§0.3).

```bash
git merge-base --is-ancestor 5332a128 "$RELEASE" && echo "archive de la 58 = ancêtre de RELEASE : OK"
git diff --stat 5332a128 "$RELEASE" -- backend admin docker-compose.yml
#   attendu (relevé du 09/11/2026 sur claude/build-59) : backend/src/modules/cases (routes admin
#   des messages, notification de réponse, alerte e-mail), backend/src/modules/config (clé
#   caseMessaging), backend/src/modules/referrals (statut ineligible, codes d'erreur, phase de la
#   compétition), backend/prisma (un index), admin/app/cases et admin/lib (fil du dossier),
#   docker-compose.yml (relais de KPB_CASE_MESSAGING_ENABLED). La 59 n'en dépend pas à la revue.
#   Durcissement du 10/11/2026 : backend/src/modules/config (support.whatsappNumber, notice),
#   backend/src/modules/cases/dto (un texte trop long est coupé, plus refusé),
#   backend/src/common/throttler-options.ts (300 lectures et 60 écritures par minute et par IP),
#   backend/src/modules/coach et ai (un message n'est plus décompté quand le modèle ne répond
#   pas), backend/src/modules/kayak (plafond gardé à 60), docker-compose.yml (relais de
#   KPB_APP_WHATSAPP_NUMBER, KPB_APP_NOTICE_FR, _EN, _URL).
#   Puis, relevé du 13/11/2026 : backend/src/modules/cases et admin/app/cases, admin/lib (liste des
#   dossiers paginée, plus de dossier en double, #412), backend/src/modules/competition-readiness
#   (verrous, #415), docker-compose.yml (rotation des journaux, #412), scripts d'intégration (#416).
#   Puis, relevé du 14/11/2026 : backend/src/common/sql-time.ts et les services qui écrivent du
#   SQL brut (outbox, budget IA, révisions d'études, envoi des push, suivi et ouverture des
#   bourses, #421), backend/jest.config.js et jest.postgres-utc.js (tests, #420).
#   Puis, relevé du 08/12/2026 : backend/src/modules/notifications, community, cases,
#   scholarships-index et config, backend/src/common (envois automatiques, #438),
#   docker-compose.yml (relais de KPB_NEW_SCHOLARSHIP_PUSH_ENABLED, KPB_DAILY_CONTENT_ENABLED,
#   KPB_COMMUNITY_NEW_POST_PUSH_ENABLED et de leurs réglages, tous à false par défaut, #438),
#   backend/src/cli (convertisseur du cours d'anglais, #439). #440 et #427 ne touchent ni
#   backend ni admin.
git diff --stat 5332a128 "$RELEASE" -- backend/prisma/migrations
#   attendu : trois migrations, 20261109120000_case_message_case_created_idx (déjà appliquée),
#   20261128120000_course_catalog_access et 20261204120000_course_pending_access (les cours).
```

- **Ne déployer aucun autre commit avant la fin du préflight.** `requires-new` exige que la
  production serve **exactement** `RELEASE` : un déploiement à un autre commit fait échouer
  l'étape 5. Si la production ne sert pas `RELEASE` (une PR fusionnée après le déploiement du
  14/11/2026) : `deploy.yml`, `ref` = `RELEASE`, `scope` = `full`, au feu vert du propriétaire,
  **avant** l'archive.
- Le serveur de la 59 ne casse pas la 2.3.0 en vente : une clé de plus dans `features`, un index,
  des routes admin (vérifié par sa revue du 09/11/2026 ; en production depuis le 13/11/2026).
- Trois migrations sont attendues, toutes additives. La première est en production depuis le
  13/11/2026 (un index, `CREATE INDEX IF NOT EXISTS`, sans verrou long sur une table de quelques
  milliers de lignes) : `20261109120000_case_message_case_created_idx`. Les deux autres arrivent
  avec les cours (04/12/2026) : `20261128120000_course_catalog_access` (colonnes et tables du
  catalogue « Cours », tables `Academy*` vides en production) et
  `20261204120000_course_pending_access` (une table neuve). Aucune ne supprime de table, de
  colonne ni de ligne. `deploy.yml` les applique (`prisma migrate deploy`).
- **Les cours rendent un déploiement dû avant l'archive (04/12/2026).** La production ne sert pas
  encore le module « Cours » : fusionner la PR des cours, puis `deploy.yml`, `ref` = tête de
  `main`, `scope` = `full` (🔒, feu vert du propriétaire), puis relever `RELEASE` (§0.3).
  `KPB_COURSES_ENABLED` reste à `false` : tant qu'il est fermé, les routes élève des cours
  répondent 404 et l'app ne montre aucune entrée « Cours ». L'import des cours
  (`npm run courses:import`), leur publication dans l'admin et l'ouverture du drapeau sont des
  décisions d'exploitation (étape 9), jamais une étape du déploiement.
- **Aucune opération serveur obligatoire après le déploiement.** `KPB_CASE_MESSAGING_ENABLED` et
  `KPB_SCHOLARSHIP_MATCH_ENABLED` restent à `false` (défaut de `docker-compose.yml`). Leur ouverture
  est une décision d'exploitation (étape 9), jamais une étape du déploiement.
- Contrôle (fait le 13/11/2026 et le 14/11/2026, à refaire à l'étape 2) :
  `curl -fsS https://api.kpbeducation.cloud/api/config/app | jq '.features.caseMessaging'` →
  `false` (et non plus `null`).
- Les deux leviers du durcissement sont servis à leur valeur neutre :
  `jq '.support.whatsappNumber, .notice'` → `null`, `null`. Le numéro WhatsApp servi se pose par
  l'action **VPS ops** `app-whatsapp-set` (constante `APP_WHATSAPP_NUMBER` de
  `.github/scripts/vps-ops.sh`, relue en PR). L'avis (`KPB_APP_NOTICE_*`) se pose par l'action
  **VPS ops** `app-notice-set` : le texte s'écrit dans les constantes `APP_NOTICE_FR`,
  `APP_NOTICE_EN` et `APP_NOTICE_URL` du même script, par PR ; l'action simule par défaut, refuse
  un texte que Docker Compose abîmerait (`$`, `#`, guillemet en tête, plus de 240 caractères),
  et compare ce que le conteneur lit à ce qui est écrit. Constantes vides = l'avis est retiré.

## 2. Vérifications de départ (5 min)

```bash
curl -fsS https://api.kpbeducation.cloud/api/health/version      # sha : 92a5fea1d919 (relevé du 14/11/2026)
PROD=$(curl -fsS https://api.kpbeducation.cloud/api/health/version | jq -r .sha)
test "$PROD" = "${RELEASE:0:${#PROD}}" && echo "production ($PROD) = RELEASE : OK"
curl -fsS https://api.kpbeducation.cloud/api/health | jq '.push'   # {configured: true, fcm: true, oneSignal: true}
curl -fsS https://api.kpbeducation.cloud/api/config/app \
  | jq '.features | {eef, eefTeaser, eefSpace, eefHelpBubble, eefPrivateSchools, scholarshipMatch, onboardingV2, followPushPrimer, homeNextStep}'
#   attendu : false, true, true, false, false, false, false, true, true
curl -fsS https://api.kpbeducation.cloud/api/config/app \
  | jq '.features | {referralInstallReferrer, referralOnboardingCode, referralLeaderboard, community, assistBridge, caseMessaging}'
#   attendu : false, false, false, false, false, false — caseMessaging vaut false (serveur de la 59,
#   en production depuis le 13/11/2026), jamais null, jamais true à la soumission
```

- **Si la production ne sert pas exactement `RELEASE`** (une PR fusionnée ou un déploiement
  depuis le relevé) : **ne pas continuer** ; le préflight échouera (étape 1).
- **Si `push.fcm` vaut `false`** : **ne pas continuer** (la 59 ne recevrait aucune notification).
- **Si `scholarshipMatch`, `onboardingV2`, `caseMessaging` vaut `true`** (ou l'un des trois
  drapeaux du parrainage, ou `community`, ou `assistBridge`) : **ne pas continuer** ; Actions →
  **VPS ops** → `case-messaging-off`, `referral-leaderboard-off`, `referral-onboarding-code-off`,
  `referral-install-referrer-off`, `community-off`, `assist-bridge-shadow`, `scholarship-match-off`
  ou `onboarding-v2-off` (un retour arrière agit même `dry_run` coché) ; puis relancer la commande.
- **Si `eefSpace` vaut `false`** : la phrase « The "Études en France" space is open » des notes de
  revue est fausse ; prendre la variante du pack 57 §3, point 1, et recompter.
- Sur le Mac, avant l'étape 4 : `flutter --version` (3.44.1), `python3 --version`,
  `xcodebuild -version`. Les constats Xcode 27 des checklists précédentes (licence, cibles des
  Pods à iOS 15.0, `lipo -verify_arch`) valent toujours.

**Copie propre de `RELEASE`** — le préflight de l'AAB et l'archive iOS se font dans cette copie :

```bash
git worktree add ../kpb-release-59 "$RELEASE" && cd ../kpb-release-59
test "$(git rev-parse HEAD)" = "$RELEASE" && git status --porcelain     # rien à afficher
```

## 3. Android — l'AAB signé (≈ 15 min, sans toi) 🔒

1. Actions → **Flutter CI** → *Run workflow* → branche `main`, cocher **`release_android`**. Ne pas
   pousser de tag `v2.3.1`. Vérifier en tête de l'exécution que le commit est bien `RELEASE`.
2. Journal « Verify App Bundle signature » : comparer l'empreinte SHA-256 au **certificat de la clé
   d'importation** de Play Console (Intégrité de l'app).
3. Journal « Run strict Android store-artifact preflight » :
   `Préflight Android OK — 2.3.1 (59), com.karatou.android, SDK 36, …`.
4. Télécharger l'artefact **`app-release-android-aab`** de **cette** exécution.

   **NE PAS importer un AAB plus ancien** : ni celui de la 58 (Flutter CI, run **42491189220**,
   déjà en test interne : il n'en sort pas vers la production), ni celui de la 55 (run
   **37322572087**), ni celui de la 54 (run **36945000021**), ni un AAB de la 56 ou de la 57 : Play
   refuserait un `versionCode` déjà vu, ou enverrait une build sans la 59. Seul l'artefact du run
   de `RELEASE` s'importe (étape 6).
5. *Recommandé* — depuis `../kpb-release-59` :
   ```bash
   BUNDLETOOL_JAR=/chemin/bundletool-all-1.18.1.jar scripts/preflight-android-aab.sh \
     --aab app-release.aab --expected-cert-sha256 "<empreinte SHA-256 de Play Console>"
   # → « Préflight Android OK — 2.3.1 (59), … certificat Play concordant, AD_ID absent. »
   ```

## 4. iOS — l'archive (sur le Mac) 🔒

```bash
cd ../kpb-release-59
test "$(git rev-parse HEAD)" = "$RELEASE" && git status --porcelain     # rien à afficher
flutter pub get && (cd ios && pod install)
git diff --stat ios/Podfile.lock     # rien : #383 l'a aligné sur FCM
```

Si `pod install` modifie encore `ios/Podfile.lock`, ne pas le committer pendant la release (rien
ne fusionne) : noter le diff et le reporter dans une PR après l'archive.

**La clé PostHog : quatre gestes, UN BLOC À LA FOIS** (ne jamais coller deux lignes d'un coup ici).

*1. La saisie — seule dans sa commande.* Coller **la clé et rien d'autre**, puis Entrée une fois.

```bash
read -rs POSTHOG_API_KEY && export POSTHOG_API_KEY      # la vraie clé phc_ du projet (jamais dans le dépôt, jamais collée dans un chat)
```

*2. Le contrôle AVANT la construction — la longueur, jamais la clé.* La comparer à celle de
PostHog (*Project settings*).

```bash
printf '%s' "$POSTHOG_API_KEY" | grep -Eq '^phc_[A-Za-z0-9]{30,60}$' \
  && echo "forme OK (${#POSTHOG_API_KEY} caractères)" \
  || echo "FORME INVALIDE (${#POSTHOG_API_KEY} caractères) : refaire la saisie, ne pas construire"
```

*3. La construction — sans la saisie, sans autre ligne.*

```bash
flutter build ios --release \
  --dart-define=KPB_APP_ENV=prod \
  --dart-define=KPB_WHATSAPP_NUMBER=+33768674292 \
  --dart-define=POSTHOG_API_KEY="$POSTHOG_API_KEY"
grep -E '^FLUTTER_BUILD_(NAME|NUMBER)=' ios/Flutter/Generated.xcconfig   # FLUTTER_BUILD_NAME=2.3.1 / FLUTTER_BUILD_NUMBER=59
```

*4. Le contrôle APRÈS la construction.*

```bash
scripts/preflight-ios-archive.sh --xcconfig ios/Flutter/Generated.xcconfig --posthog-only
# → « POSTHOG_API_KEY : N caractères, une seule clé phc_ au format attendu — OK »
# → « Replis compilés EEF : aucun define KPB_EEF_*_ENABLED à true — OK »
```

- Aucun autre `flutter build` ni `flutter run` ensuite. Aucun define pour la messagerie, le test
  « Mes 10 bourses » ni l'onboarding V2 : leurs drapeaux sont **serveur**.
- Xcode avec un PATH propre :
  `env PATH="/usr/bin:/bin:/usr/sbin:/sbin" /Applications/Xcode.app/Contents/MacOS/Xcode ios/Runner.xcworkspace`
  → *Any iOS Device* → **Product → Archive** (« Successfully submitted symbols » au journal).
- Contrôler l'archive :
  ```bash
  A="<chemin>.xcarchive/Products/Applications/Runner.app"
  scripts/preflight-ios-archive.sh --xcconfig ios/Flutter/Generated.xcconfig --archive-plist "$A/Info.plist"
  strings "$A/Frameworks/App.framework/App" | grep -c '^phc_'     # doit afficher 1
  ls "$A/Frameworks" | grep -ci onesignal                          # 0 : le SDK OneSignal est retiré
  ```
- **Exporter l'IPA, puis la contrôler — obligatoire pour la 59**, comme pour la 58 : Organizer →
  *Distribute App* → *App Store Connect* → **Export**, puis :
  ```bash
  unzip -q Runner.ipa -d ipa
  scripts/preflight-ios-archive.sh --xcconfig ios/Flutter/Generated.xcconfig --app ipa/Payload/Runner.app
  # → « Préflight iOS OK — 2.3.1 (59) »
  ```
  Envoyer **cette** IPA (par Transporter, ou depuis l'Organizer de la **même** archive une fois
  l'IPA exportée contrôlée, comme pour la 58) — seulement avec le feu vert du propriétaire. Pas
  d'envoi direct depuis l'Organizer sans ce contrôle.
- Rejets connus : **90474**, **90101** (contrôlés par le préflight) ; **ITMS-90062** ne se produit pas
  si la version est 2.3.1 (> 2.3.0 en vente).

## 5. Préflight de release (≈ 5 min, lecture seule)

La porte « 24 heures de stabilité » ne passe pas sur ce dépôt (sondes planifiées trop rares :
checklist de la 56, étape 4). Prouver d'abord que les sondes des 24 dernières heures sont en succès :

```bash
gh run list --workflow uptime.yml --event schedule --limit 30 --json createdAt,conclusion,status \
  --jq '[.[] | select(.status == "completed" and .createdAt > (now - 86400 | todate))]
        | {sondes: length, hors_succes: ([.[] | select(.conclusion != "success")] | length)}
        | if .sondes < 3 or .hors_succes > 0
          then error("preuve insuffisante : sondes=\(.sondes), hors_succes=\(.hors_succes)")
          else . end'
# attendu : {sondes: ≈ 5, hors_succes: 0} et aucune erreur. « sondes = 0 » n'est PAS une preuve.
```

Puis lancer le préflight **avec la dérogation** et le couplage **`requires-new`** (la production
sert exactement `RELEASE` : étape 1) :

```bash
gh workflow run release-preflight.yml --ref main \
  -f ref="$RELEASE" -f backend_coupling=requires-new -f require_24h_stability=false
```

- `ref` = `RELEASE` (le SHA complet, pas `main`) ;
- `backend_coupling` = **`requires-new`** (révisé le 13/11/2026) : la production doit servir
  **exactement** `RELEASE`. Le journal dit « backend is on … ✅ ». `tolerates-old` échouerait :
  il refuse une production en avance sur la build, et c'est ce qu'elle était le 13/11/2026 face
  au commit audité `d4d643fa` ;
- `require_24h_stability` = `false`, dérogation journalisée, conservée avec la preuve des sondes.

## 6. Recette sur appareil (TestFlight + Play Internal) 🔒

1. IPA → TestFlight ; AAB → Play Console → **Tests internes** (feu vert du propriétaire pour
   chacun). Installer **la ligne `2.3.1 (59)`** ; Android : `versionCode` 59.
2. **Contre la production** (qui sert `RELEASE`, serveur de la 59 compris : étape 1) : dérouler
   **`docs/device-qa-build59.md`** en entier, lignes « serveur 59 » comprises, sur l'artefact,
   **en release** (jamais un build de debug). D'abord messagerie fermée (dossier sans saisie,
   WhatsApp), puis la fenêtre. Le « temps A » de la première version (la 59 face au serveur de
   la 58) n'est plus jouable depuis le 13/11/2026.
3. La messagerie se joue dans une **fenêtre** : Actions → **VPS ops** →
   `case-messaging-on` (simulation, puis application), un compte admin qui répond, un compte
   élève de test. La compétition se joue en **préproduction** (jamais ouverte en production pour
   la recette), comme « Mes 10 bourses » et la carte invité.
4. Avant de soumettre, **refermer** toute fenêtre de recette (Actions → **VPS ops** →
   `case-messaging-off`, `onboarding-v2-off`, `scholarship-match-off`), puis revérifier l'étape 2 :
   tous les drapeaux fermés à la revue valent `false`.
5. Un ✗ non résolu bloque la soumission.

### 6.1 Conditions de l'audit pour la recette (28/10/2026)

L'audit n'accepte une build qu'après une recette **sur TestFlight, en release**, sur **un iPhone,
dont un iPhone SE**, et **un Android d'entrée de gamme en 360 dp**. Elles valent pour la 59.
Chaque point a sa ligne dans `docs/device-qa-build59.md` :

- **vraie 3G** (pas le simulateur) : durée du bandeau au lancement, du retour de Google et des
  réponses du chat ;
- **vrai mode avion** : bandeau hors ligne global, toasts « Hors ligne » et « Connexion rétablie » ;
- **VoiceOver réel** sur les constats d'accessibilité ;
- **notifications réelles** : la demande d'autorisation, une alerte d'ouverture, le **tap** sur
  une notification, et **la réponse de l'équipe dans un dossier** (« … t'a répondu », fenêtre
  de messagerie ouverte) ;
- **connexion Google** (jamais jouée par l'audit), et **un compte existant sur une installation
  neuve** (« Déjà un compte ? ») ;
- **☰ invité en 1re session**, **« Suivre » puis retour**, tunnel **« Être accompagné »** ;
- **espace parent sans prix**, et **WhatsApp toujours présent** dans le dossier ;
- **HorsLigne-1** (la carte « Études en France » revient après un démarrage hors ligne) et
  **HorsLigne-5** (l'alerte d'ouverture est posée côté serveur, pas seulement le favori).

La recette ne vaut que signée (appareil, OS, build, profil réseau, voie de recette) en bas de la
fiche.

## 7. Consoles

| Quoi | Où | Note |
|---|---|---|
| Data Safety (Play), App Privacy (Apple) | **Pack 57 §4** | Inchangées pour la 59 : les messages de dossier sont déjà déclarés ; aucune donnée, aucun SDK, aucun hôte nouveau (pack 59 §4). Si elles n'ont pas été envoyées avec la 57 ou la 58, les envoyer avec la 59 |
| Questionnaire d'âge, communauté | Pack 57 §4.4 ; `docs/CONSOLE_ANSWERS.md` §3 bis | Inchangés : la messagerie du dossier relie un élève à l'équipe KPB, pas deux élèves |
| XC-06, D5 | Pack 57 §4.3 | Tranchés (18 et 19/10/2026), inchangés |

## 8. Soumettre 🔒

- **App Store** : dans la version **2.3.1**, rattacher la build **`59`** — jamais la 58 ni la 57.
  Si une fiche de version 2.3.1 a déjà été créée pour la 57 ou la 58, y remplacer la build (À
  VALIDER (propriétaire) : l'état de la fiche dans App Store Connect). « Nouveautés » = pack 59
  §2 ; *Notes for Review* = le texte **complet** du pack 59 §3, à coller **seul** (décompte refait
  par `test/release/mise_a_jour_59_checklist_test.dart`). Cocher **« Phased release for automatic
  updates »**.
- **Google Play** : production, notes = pack 59 §2 (bloc Google Play), **déploiement par paliers à
  10 %**. L'AAB importé est celui du run de `RELEASE` ; la 58 reste en test interne.
- Avant d'appuyer : la commande de l'étape 2 (`/config/app`) → `scholarshipMatch=false`,
  `onboardingV2=false`, `eefHelpBubble=false`, `eefPrivateSchools=false`, les trois drapeaux du
  parrainage à `false`, `community=false`, `assistBridge=false`, `caseMessaging=false` (ou absente),
  `eefSpace` conforme au texte des notes de revue.
- **Le jour de l'envoi**, reporter dans `docs/release-ledger.md` le SHA de `RELEASE` et « téléversée
  le … » sur la ligne `59` — après l'étape 5, jamais pendant.

## 9. Déploiement progressif, et ce qui vient après

Détail et seuils : **pack 57 §6**, valable pour la 59 (À VALIDER (propriétaire) pour les seuils).
L'étape 9 de la checklist de la 57 s'applique en lisant « 59 » pour « 57 » ; en bref :

1. **Play 10 %** (48 h au moins) → **50 %** (72 h au moins) → **100 %**, chaque élargissement au feu
   vert du propriétaire, si les critères du pack 57 §6.2 tiennent (plantages, ANR, 5xx,
   `push.fcm=true`, synchro, retours). Sinon : suspendre, couper l'interrupteur en cause, corriger
   dans une 60.
2. **iOS** : publication progressive (phased release) sur sept jours, mêmes critères.
3. **`KPB_RECOMMENDED_APP_VERSION=2.3.1`** (la version marketing, jamais le numéro de build) quand
   Play est à 100 % et la publication iOS terminée. Aucune 57 ni 58 n'étant chez les
   utilisateurs, la valeur 2.3.1 ne vise que la 59.
4. **`KPB_MIN_APP_VERSION`** reste `0.0.0` jusqu'à environ 85 % des comptes actifs en 2.3.1
   (`GET /admin/app-builds`), jamais pendant un palier.
5. **Aucun déploiement serveur dû pour la 59** : le serveur de la 59 est en production depuis le
   13/11/2026 (étape 1). Tout déploiement ultérieur suit son propre feu vert.
6. **Messagerie du dossier** : `KPB_CASE_MESSAGING_ENABLED=true` par Actions → **VPS ops** →
   `case-messaging-on` (simulation, puis application), **seulement quand l'équipe est prête à
   répondre depuis l'administration** (décision c du §0.1 : qui, quel délai). Un message laissé
   sans réponse vaut pire que le renvoi vers WhatsApp, qui reste affiché. Retour arrière :
   `case-messaging-off`. Seule la 59 lit la clé. Date : À VALIDER (propriétaire).
7. **Carte invité et test « Mes 10 bourses »** : `KPB_SCHOLARSHIP_MATCH_ENABLED=true` par
   `scholarship-match-on`, seulement après la validation juridique de la collecte de la
   nationalité (consentement explicite, décision c du 18/10/2026, textes validés le 19/10/2026)
   et les autres conditions de l'étape 4 du pack 57 §5 (couverture d'au moins 90 %, recette en
   préproduction). Sans lui, la carte invité de la 59 n'apparaît pas.
8. **Drapeaux fermés à la revue** (`community`, `assistBridge`, parrainage), puis onboarding V2,
   mode d'ouverture : dans l'ordre du pack 57 §5, après l'approbation, chacun par son action
   **VPS ops** (simulation, puis application). Une nouvelle compétition suit
   `docs/reglement-competition-ambassadeurs-TEMPLATE.md` et le runbook de la campagne. Dates : À
   VALIDER (propriétaire).
9. **`roll-omnes-fall-2027`** : seulement quand la 2.3.1 est installée chez la **majorité** des
   comptes actifs (`docs/runbook-rentrees-partenaires.md`).
10. Ne jamais poser `KPB_EEF_ENABLED=true`. Aucun tag `v2.3.1` poussé pendant la release.
