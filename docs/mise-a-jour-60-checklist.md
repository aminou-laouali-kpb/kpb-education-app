# Mise à jour 2.3.2 (60) — la checklist du 26/12/2026

> **Ce que ce fichier est.** L'ordre exact des opérations pour construire, vérifier, essayer,
> soumettre et publier la `2.3.2 (60)`, avec les commandes. Il **succède** à
> `docs/mise-a-jour-59-checklist.md` : la 59 est en vente. Les textes à coller sont dans
> `docs/release-60-store-pack.md` ; la recette sur téléphone dans `docs/device-qa-build60.md` ;
> l'historique dans `docs/release-ledger.md`.
>
> **État de départ — relevé du 28/12/2026.** **2.3.1 en vente** sur l'App Store (depuis le
> 11/12/2026) et sur Google Play. Archive de la 59 : `8912c535`. La production sert `951d4618`
> (#460) ; `main` y ajoute les ajouts du 28/12 (#461), qui apportent cette ligne. La 60 : le visa
> étudiant dans le quiz et le simulateur, « Mes suivis », la connexion, les cours rangés par matière,
> la note de l'application. **Une bibliothèque de plus**, `in_app_review` (la fenêtre de note d'Apple
> et de Google) ; aucune autorisation nouvelle.
>
> **🔒 = étape de distribution ou de production.** Déploiement, AAB importé, IPA envoyée,
> soumission, ouverture d'un drapeau : **aucune ne se fait sans le feu vert explicite du
> propriétaire, donné pour cette étape.** Le reste (lire, comparer, lancer un préflight en lecture
> seule) se fait librement.
>
> **Les commandes se collent telles quelles.** Aucune ne contient de commentaire : dans le Terminal
> du Mac, un `#` placé après une commande devient un mot de cette commande, et la vérification peut
> se taire à tort. Pour un document plus ancien, taper d'abord `setopt interactivecomments`.
> Une vérification réussie **affiche « … : OK »** : si rien ne s'affiche, elle a échoué, on s'arrête.
>
> **Ce que la mise à jour ne fait PAS** : ouvrir un drapeau fermé (messagerie, « Mes 10 bourses »,
> onboarding V2, communauté, parrainage), relever `KPB_MIN_APP_VERSION`, envoyer une notification
> de masse, lancer `roll-omnes-fall-2027`.

## Le chemin en dix gestes

1. Prendre les décisions du §0.1.
2. ~~Fusionner les trois PR de la 60 (§0.2)~~ : fait. Rien de plus, sauf décision contraire.
3. 🔒 Déployer la tête de `main` (§1).
4. Relever `RELEASE` (§0.3), et ne plus rien fusionner ni déployer jusqu'au geste 7.
5. 🔒 Construire l'AAB Android par la CI (§3).
6. 🔒 Construire l'archive iOS sur le Mac (§4).
7. Lancer le préflight (§5).
8. 🔒 Envoyer aux testeurs, essayer sur de vrais téléphones (§6).
9. 🔒 Soumettre aux deux boutiques (§8).
10. Suivre la publication, puis proposer la mise à jour dans l'app (§9).

## Ce qui change par rapport à la checklist de la 59

- **Version attendue : `2.3.2 (60)`.** La 2.3.1 est en vente : App Store Connect refuse une version
  qui ne lui est pas strictement supérieure (ITMS-90062).
- **Couplage backend : `requires-new`**, comme la 59 : la production doit servir **exactement**
  `RELEASE` au moment du préflight. L'app marche aussi avec un serveur plus ancien (sans la clé
  `studentVisaRestrictions`, elle garde les listes compilées ; le chat garde quatre phrases en
  anglais, défaut n° 19). Si déployer juste avant l'archive ne
  convient pas, `tolerates-old` passe aussi : la production doit alors être **en retard** sur
  `RELEASE`, jamais en avance.
- **Une seule dépendance entre**, `in_app_review` : une ligne dans `pubspec.yaml`, ses lignes dans
  `pubspec.lock` et `ios/Podfile.lock`. `android/`, `assets/` et le reste de `ios/` sont ceux de la 59
  (§0.3).
- **Les cours sont ouverts** (`courses=true`), et les notes de revue le disent.
- **Quatre listes de refus de visa** à relire le jour de l'envoi (§8) : elles changent sans prévenir.
- **Un calendrier** : le concours des ambassadeurs ouvre deux drapeaux le 25/01/2027 (§0.1, e).

## 0. Ce qui doit être vrai avant d'archiver

### 0.1 Décisions à avoir prises AVANT d'archiver

| | Décision | Ce que ça change |
|---|---|---|
| **a** | ~~Les dix-neuf défauts de `docs/device-qa-build60.md`, §2~~ : **réglés**. Dix-huit corrigés (§0.2), dont les n° 17 à 19, l'accord donné à KPB Intelligence qui se perdait, ou n'arrivait pas au serveur ; et le n° 12 sans build, l'enregistrement d'écran étant coupé dans PostHog depuis le 26/12/2026 pour toutes les versions | Rien à faire |
| **b** | ~~Trois bugs du compte, du profil et du filtre de langue ([#458](https://github.com/aminou-laouali-kpb/kpb-education-app/pull/458))~~ : **réglé**, dans la finition, #460 (§0.2) ; essayés au simulateur le 27/12/2026 | Rien à faire : #460 contient #458 en entier, qui se ferme sans être fusionnée |
| **c** | ~~Rappel de York (#456), textes Canada et Émirats (#457)~~ : **réglé**, en ligne depuis le 26/12/2026 | Rien à faire |
| **d** | **Notes de version** | Texte de console, ne bloque pas l'archive : pack 60 §2 |
| **e** | **Le concours des ambassadeurs** ouvre `referralOnboardingCode` et `referralLeaderboard` le 25/01/2027 | Les notes de revue les disent fermés. Finir la revue avant cette date, ou réécrire et recompter les notes (pack 60 §5) |
| **f** | **Google Play** : 100 % d'emblée comme la 59, ou paliers 10 % → 50 % → 100 % | Ne bloque pas l'archive (§8) |
| **g** | **Vidéo en tête des fiches bourses** ([#428](https://github.com/aminou-laouali-kpb/kpb-education-app/pull/428), ouverte depuis le 19/11/2026) : dans la 60, ou plus tard | Elle change un écran : elle n'arrive aux élèves qu'avec une build. Jamais essayée à l'écran, et sa base est ancienne. **Par défaut : pas dans la 60** ; si oui, l'essayer et compléter les notes |

### 0.2 Les trois PR de la 60 (avant de relever `RELEASE`)

**La préparation, #459** : fusionnée le 26/12/2026 (`1ba82354`).

1. `pubspec.yaml` : `version: 2.3.2+60`.
2. `scripts/preflight-ios-archive.sh` : `EXPECTED_BUILD="60"`, `EXPECTED_VERSION="2.3.2"` ;
   `scripts/preflight-android-aab.sh` : `EXPECTED_VERSION_NAME="2.3.2"`, `EXPECTED_VERSION_CODE="60"`.
3. `docs/release-ledger.md` : « Version marketing EN VENTE : `2.3.1` » ; la `59` passe sous
   **Consommés** ; la `60` sous **Courant**, à l'état « avant l'archive » (marqueur `<RELEASE>`).
4. `test/release/mise_a_jour_60_checklist_test.dart` prend le relais de celui de la 59, qui ne
   garde plus que son propre document.
5. Les trois papiers de la 59 reçoivent un bandeau « TERMINÉE », sans réécriture.
6. Les corrections n° 1 à 5 et n° 11 de `docs/device-qa-build60.md`, avec leurs tests.

**La finition, #460** : écrite et fusionnée le 27/12/2026, à la demande du propriétaire ; c'est le
commit de `main` qui apporte cette ligne. Elle ne touche ni `ios/`, ni `android/`, ni les
dépendances. Sur le serveur, elle ne change que quatre phrases du chat (n° 19).

1. Les trois corrections de #458 (n° 13 à 15), reprises telles quelles.
2. Les corrections n° 6 à 10 et n° 16 à 19, avec leurs tests.
3. Ces papiers, remis à jour.

**Les ajouts, #461** : demandés par le propriétaire le 28/12/2026.

1. « Cours » : par matière, puis par cours, puis par module ; le menu des outils dit « Cours ».
2. La note : une ligne dans le profil, et la demande du téléphone après un moment réussi (drapeau
   serveur `storeReviewPrompt`, ouvert ; `KPB_STORE_REVIEW_PROMPT_ENABLED=false` l'éteint).
3. Les budgets conseillés du simulateur : Allemagne, Canada, Royaume-Uni.
4. Administration : la page « Utilisation », des totaux sans aucun nom.

### 0.3 L'état à constater

**`RELEASE`** = le SHA complet (40 caractères) de la tête de `main`, **qui est aussi le commit que
sert la production**. **Ordre imposé : commit, PR, CI verte, fusion, déploiement de la tête de
`main` (🔒), puis relever `RELEASE`.** Ensuite, **plus rien ne se fusionne sur `main` et plus rien ne se
déploie** jusqu'à la fin de l'étape 5 : une fusion annule la CI en cours sur `main` (y compris la
construction de l'AAB) et rend le SHA servi différent. Si une PR est fusionnée malgré tout :
redéployer la nouvelle tête (🔒), puis relever `RELEASE` à nouveau.

**Où taper.** Dans le dossier du projet, celui qui contient `pubspec.yaml` : taper `cd` et une
espace, glisser le dossier dans la fenêtre du Terminal, puis Entrée. La copie propre
`kpb-release-60` (étape 2) se créera à côté de ce dossier.

```bash
git fetch origin
git rev-parse origin/main
```

Coller ce SHA complet à la place de `<SHA>` ci-dessous, jamais un SHA écrit de mémoire. Ces deux
réglages ne valent que pour la fenêtre où on les tape : **dans une nouvelle fenêtre du Terminal, les
refaire** (sans eux, il répond « RELEASE: parameter not set »). Le second dit à `gh` où est le
dépôt, qui a changé de propriétaire en décembre 2026.

```bash
export RELEASE=<SHA>
export GH_REPO=aminou-laouali-kpb/kpb-education-app
```

```bash
printf '%s' "$RELEASE" | grep -Eq '^[0-9a-f]{40}$' && echo "RELEASE a 40 caractères : OK"
test "$(git rev-parse origin/main)" = "${RELEASE:?}" && echo "RELEASE = tête de main : OK"
PROD=$(curl -fsS https://api.kpbeducation.cloud/api/health/version | jq -r .sha)
test -n "$PROD" && test "$PROD" = "${RELEASE:0:${#PROD}}" && echo "production = RELEASE : OK"
```

Se fier à `/api/health/version`, pas à la page « Deployments » de GitHub : elle affiche la tête de
`main` au moment du lancement, pas le commit réellement déployé.

```bash
test "$(git show "${RELEASE:?}:pubspec.yaml" | grep '^version:')" = "version: 2.3.2+60" && echo "version 2.3.2+60 : OK"
git merge-base --is-ancestor 8912c535 "${RELEASE:?}" && echo "archive de la 59 = ancêtre de RELEASE : OK"
git diff --quiet 8912c535 "${RELEASE:?}" -- android assets ios ':(exclude)ios/Podfile.lock' && echo "rien de natif, aucun actif : OK"
git diff -U0 8912c535 "${RELEASE:?}" -- pubspec.lock ios/Podfile.lock | grep '^[+-]' | grep -v '^+++\|^---' | grep -c '^-'
git diff -U0 8912c535 "${RELEASE:?}" -- pubspec.lock | grep '^+  [a-z]'
```

Attendu : deux « OK », puis `0` (aucune ligne retirée), puis `in_app_review:` et
`in_app_review_platform_interface:`, et rien d'autre.

```bash
git --no-pager log --oneline --first-parent 8912c535.."${RELEASE:?}"
```

Attendu, dix-sept PR au 28/12/2026 : #441, #442 (documents de la 59), #446 (suivi des demandes),
#447 (session et réseau), #448, #451, #453, #457 (textes des pays et des bourses), #450, #454, #456
(rappels d'échéance), #449 (quiz), #455 (simulateur), #452 (« Mes suivis »), #459 (préparation de la
60, avec six corrections), #460 (sa finition, qui porte aussi #458) et #461 (les ajouts). Puis, selon la décision **g**
du §0.1 : #428 — et rien d'autre. Une PR de plus : la nommer ici et arbitrer avant d'archiver.

```bash
git diff -U0 8912c535 "${RELEASE:?}" -- pubspec.yaml | grep '^[+-]' | grep -v '^+++\|^---' | grep -v '^[+-][[:space:]]*#'
```

Attendu, exactement trois lignes :

```text
+  in_app_review: ^2.0.12
-version: 2.3.1+59
+version: 2.3.2+60
```

```bash
git grep -q . "${RELEASE:?}" -- pubspec_overrides.yaml; test $? -eq 1 && echo "aucune surcharge de paquets : OK"
git grep -q onesignal_flutter "${RELEASE:?}" -- pubspec.lock; test $? -eq 1 && echo "plus de OneSignal dans l'app : OK"
```

Si une commande affiche autre chose que l'attendu, **ne pas archiver** : arbitrer d'abord.

## 1. Serveur et administration 🔒

La production sert `951d4618` (#460) depuis le 27/12/2026. Les ajouts (#461) apportent au serveur la
clé `storeReviewPrompt` et une lecture de plus pour l'administration, et à l'administration la page
« Utilisation ». Pour les élèves en 59, rien ne change. Ce déploiement aligne aussi le commit servi
sur `RELEASE`, ce que le préflight `requires-new` exige.

```bash
git fetch origin
PROD=$(curl -fsS https://api.kpbeducation.cloud/api/health/version | jq -r .sha)
echo "la production sert : $PROD"
git --no-pager diff --stat "$PROD" origin/main -- backend admin docker-compose.yml web
```

Attendu avant le déploiement : `app-builds`, `app-config`, un commentaire du schéma, la page
`utilisation` et ses textes, `docker-compose.yml`. Après : rien. D'autres fichiers s'affichent : une
autre PR est entrée, la lire avant de déployer.

```bash
git --no-pager diff --stat 8912c535 origin/main -- backend/prisma/migrations
```

Attendu : une migration, `20261222120000_case_contact_tracking` (additive, appliquée le 24/12/2026).

1. 🔒 Actions → **Deploy backend (VPS)** : `ref` = la tête de `main`, `scope` = `full`, `run_seed`
   **décoché**. Contrôle de santé vert à la fin.
2. Relever `RELEASE` et comparer avec la production (§0.3).

- **Ne déployer aucun autre commit avant la fin du préflight.**
- La 59 en vente continue de marcher avec ce serveur : c'est celui qu'elle utilise déjà.

## 2. Vérifications de départ (5 min)

```bash
PROD=$(curl -fsS https://api.kpbeducation.cloud/api/health/version | jq -r .sha)
test -n "$PROD" && test "$PROD" = "${RELEASE:0:${#PROD}}" && echo "production ($PROD) = RELEASE : OK"
curl -fsS https://api.kpbeducation.cloud/api/health | jq -c '.push'
```

Attendu : la ligne « OK », puis `configured`, `fcm` et `oneSignal` à `true`.

```bash
curl -fsS https://api.kpbeducation.cloud/api/config/app \
  | jq '.features | {courses, storeReviewPrompt, eefSpace, eefTeaser, followPushPrimer, followOpeningAlert, homeNextStep}'
```

Attendu : tout à `true`.

```bash
curl -fsS https://api.kpbeducation.cloud/api/config/app \
  | jq '.features | {scholarshipMatch, onboardingV2, eefHelpBubble, eefPrivateSchools, community, assistBridge, caseMessaging, newScholarshipAlerts, dailyContent, referralInstallReferrer, referralOnboardingCode, referralLeaderboard, publicImpactStats, successLab, eef}'
```

Attendu : tout à `false`.

```bash
curl -fsS https://api.kpbeducation.cloud/api/config/app \
  | jq -c '.studentVisaRestrictions[] | {destinationId, pays: (.countries | length), lastVerifiedAt, endsAt}'
```

Attendu au 26/12/2026 : `usa` 38, `gbr` 4, `can` 3 (fin annoncée 2027-02-25), `are` 2.

- **Si la production ne sert pas exactement `RELEASE`** : **ne pas continuer** (étape 1).
- **Si `push.fcm` vaut `false`** : **ne pas continuer**, la 60 ne recevrait aucune notification.
- **Si une clé attendue à `false` vaut `true`** : **ne pas continuer.** Actions → **VPS ops** →
  l'action de fermeture correspondante (`case-messaging-off`, `referral-leaderboard-off`,
  `referral-onboarding-code-off`, `referral-install-referrer-off`, `community-off`,
  `assist-bridge-shadow`, `scholarship-match-off`, `onboarding-v2-off`, `eef-bubble-off`,
  `eef-private-schools-off`, `new-scholarship-push-off`, `daily-content-off`), ou réécrire les
  notes de revue si l'ouverture est voulue.
- Sur le Mac, avant l'étape 4 : `flutter --version` (3.44.1), `python3 --version`,
  `xcodebuild -version` (27.3 le 26/12/2026).

**Copie propre de `RELEASE`** — le préflight de l'AAB et l'archive iOS se font dans cette copie :

```bash
git worktree add ../kpb-release-60 "${RELEASE:?}" && cd ../kpb-release-60
test -n "$RELEASE" && test "$(git rev-parse HEAD)" = "$RELEASE" && test -z "$(git status --porcelain)" && echo "copie propre de RELEASE : OK"
```

## 3. Android — l'AAB signé 🔒

1. Actions → **Flutter CI** → *Run workflow* → branche `main`, cocher **`release_android`**. Ne pas
   pousser de tag `v2.3.2`. Vérifier en tête de l'exécution que le commit est bien `RELEASE`.
2. Journal « Verify App Bundle signature » : comparer l'empreinte SHA-256 au **certificat de la clé
   d'importation** de Play Console (Intégrité de l'app).
3. Journal « Run strict Android store-artifact preflight » :
   `Préflight Android OK — 2.3.2 (60), com.karatou.android, SDK 36, …`.
4. Télécharger l'artefact **`app-release-android-aab`** de **cette** exécution.

   **NE PAS importer un AAB plus ancien** : ni celui de la 59 (Flutter CI, run **47913254544**, déjà
   en vente), ni celui de la 58 (run **42491189220**), ni celui de la 55 (run **37322572087**), ni
   celui de la 54 (run **36945000021**), ni un AAB de la 56 ou de la 57. Seul l'artefact du run de
   `RELEASE` s'importe (étape 6).
5. *Recommandé* — depuis `kpb-release-60`, le même contrôle sur le fichier téléchargé. Il demande
   Java et `bundletool-all-1.18.1.jar`, à prendre sur
   <https://github.com/google/bundletool/releases/tag/1.18.1> (la version de la CI). Remplacer les
   trois valeurs entre `< >` :
   ```bash
   BUNDLETOOL_JAR="<chemin de bundletool-all-1.18.1.jar>" scripts/preflight-android-aab.sh \
     --aab "<chemin de app-release.aab>" \
     --expected-cert-sha256 "<empreinte SHA-256 de Play Console>"
   ```
   Attendu : « Préflight Android OK — 2.3.2 (60), … certificat Play concordant, AD_ID absent. »

## 4. iOS — l'archive (sur le Mac) 🔒

```bash
cd ../kpb-release-60
test -n "$RELEASE" && test "$(git rev-parse HEAD)" = "$RELEASE" && test -z "$(git status --porcelain)" && echo "copie propre de RELEASE : OK"
```

```bash
flutter pub get && (cd ios && pod install)
git diff --quiet ios/Podfile.lock && echo "Podfile.lock inchangé : OK"
```

Si `pod install` modifie `ios/Podfile.lock`, ne pas le committer pendant la release : noter le diff
et le reporter dans une PR après l'archive.

**La clé PostHog : quatre gestes, UN BLOC À LA FOIS** (ne jamais coller deux lignes d'un coup ici).

*1. La saisie — seule dans sa commande.* Coller **la clé et rien d'autre**, puis Entrée une fois.
C'est la vraie clé `phc_` du projet : jamais dans le dépôt, jamais dans un chat. Rien ne s'affiche
pendant la saisie, c'est normal.

```bash
read -rs POSTHOG_API_KEY && export POSTHOG_API_KEY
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
```

*4. Le contrôle APRÈS la construction.*

```bash
grep -E '^FLUTTER_BUILD_(NAME|NUMBER)=' ios/Flutter/Generated.xcconfig
scripts/preflight-ios-archive.sh --xcconfig ios/Flutter/Generated.xcconfig --posthog-only
```

Attendu : `FLUTTER_BUILD_NAME=2.3.2` et `FLUTTER_BUILD_NUMBER=60`, puis « POSTHOG_API_KEY :
N caractères, une seule clé phc_ au format attendu — OK » et « Replis compilés EEF : aucun define
KPB_EEF_*_ENABLED à true — OK ».

- `flutter build ios` réécrit `ios/Runner.xcodeproj/project.pbxproj` et le schéma `Runner` : c'est
  normal avec cette version de Flutter, et cela ne se committe pas.
- Aucun autre `flutter build` ni `flutter run` ensuite. Aucun autre `--dart-define` : les drapeaux
  sont **serveur**.
- Ouvrir Xcode avec un PATH propre :
  ```bash
  env PATH="/usr/bin:/bin:/usr/sbin:/sbin" /Applications/Xcode.app/Contents/MacOS/Xcode ios/Runner.xcworkspace
  ```
  puis *Any iOS Device* → **Product → Archive** (« Successfully submitted symbols » au journal).
  Cette fenêtre du Terminal reste occupée tant que Xcode est ouvert : pour la suite, en ouvrir une
  autre et y taper `cd` vers `kpb-release-60`.
- Contrôler l'archive. D'abord son chemin :
  ```bash
  A="<chemin>.xcarchive/Products/Applications/Runner.app"
  ```
  puis :
  ```bash
  scripts/preflight-ios-archive.sh --xcconfig ios/Flutter/Generated.xcconfig --archive-plist "${A:?}/Info.plist"
  strings "${A:?}/Frameworks/App.framework/App" | grep -c '^phc_'
  ls "${A:?}/Frameworks" | grep -ci onesignal
  ```
  Attendu : le préflight dit OK, puis `1` (la clé PostHog y est), puis `0` (plus de OneSignal).
- **Exporter l'IPA, puis la contrôler — obligatoire** : Organizer → *Distribute App* → *App Store
  Connect* → **Export**. Donner le chemin du fichier `.ipa` exporté :
  ```bash
  IPA="<chemin du fichier .ipa exporté>"
  ```
  puis, depuis `kpb-release-60` :
  ```bash
  D=$(mktemp -d) && unzip -q "${IPA:?}" -d "$D"
  scripts/preflight-ios-archive.sh --xcconfig ios/Flutter/Generated.xcconfig --app "${D:?}/Payload/Runner.app"
  ```
  Attendu : « Préflight iOS OK — 2.3.2 (60) ».
  Envoyer **cette** IPA (Transporter, ou l'Organizer de la **même** archive), seulement avec le feu
  vert du propriétaire. Pas d'envoi direct depuis l'Organizer sans ce contrôle.
- Rejets connus : **90474**, **90101** (contrôlés par le préflight) ; **ITMS-90062** ne se produit
  pas avec 2.3.2.

## 5. Préflight de release (≈ 5 min, lecture seule)

Il échoue si l'une de ces preuves manque. Les regarder d'abord :

**a. Les quatre CI de `RELEASE` sont vertes** (backend, administration, Flutter, garde-fous) :

```bash
gh run list --commit "${RELEASE:?}" --json name,conclusion --jq '.[] | "\(.name) : \(.conclusion)"'
```

Attendu : `success` partout. **« Flutter CI : failure » peut venir de GitHub et non du code** : si le
seul travail en échec est « Compile iOS », avec « The job was not acquired by Runner », aucun Mac
n'était libre (vu les 25 et 26/12/2026 sur `main`). Prendre le numéro de l'exécution, la relancer
avec `gh run rerun <databaseId> --failed`, et attendre le vert :

```bash
gh run list --workflow flutter-ci.yml --commit "${RELEASE:?}" --json databaseId,event,conclusion
```

**b. Le dernier contrôle de la sauvegarde est un succès de moins de 8 heures :**

```bash
gh run list --workflow backup-readiness.yml --limit 1 --json databaseId,conclusion,updatedAt
```

**c. Les sondes des 24 dernières heures sont toutes en succès :**

```bash
gh run list --workflow uptime.yml --event schedule --limit 30 --json createdAt,conclusion,status \
  --jq '[.[] | select(.status == "completed" and .createdAt > (now - 86400 | todate))]
        | {sondes: length, hors_succes: ([.[] | select(.conclusion != "success")] | length)}
        | if .sondes < 3 or .hors_succes > 0
          then error("preuve insuffisante : sondes=\(.sondes), hors_succes=\(.hors_succes)")
          else . end'
```

Attendu : `sondes` à 3 ou plus, `hors_succes` à 0, et aucune erreur. « sondes = 0 » n'est PAS une
preuve.

- **b** : ce contrôle tourne seul, en pratique vers 6 h, 14 h et 23 h UTC, et **n'a pas de bouton
  de lancement**. Lancer le préflight dans les heures qui suivent un succès. Il a échoué les 23 et
  24/12/2026 vers 23 h UTC (serveur injoignable depuis GitHub pendant quelques minutes) : dans ce
  cas, attendre le suivant, ou relancer l'exécution avec `gh run rerun <databaseId>` (pas encore
  essayé).
- L'exercice de restauration date du 09/12/2026 ; il vaut 90 jours, donc jusqu'au 09/03/2027.
- La porte « 24 heures de stabilité » ne passe pas sur ce dépôt (elle exige 80 sondes, GitHub en
  lance quatre ou cinq par jour) : la preuve **c** la remplace, avec la dérogation ci-dessous.

```bash
gh workflow run release-preflight.yml --ref main \
  -f ref="${RELEASE:?}" -f backend_coupling=requires-new -f require_24h_stability=false
```

Le journal doit dire « backend is on … ✅ ». Garder l'adresse de l'exécution pour le registre.

## 6. Recette sur téléphone (TestFlight + Play Internal) 🔒

1. IPA → TestFlight ; AAB → Play Console → **Tests internes** (feu vert pour chacun). Installer **la
   ligne `2.3.2 (60)`** ; Android : `versionCode` 60.
2. Dérouler **`docs/device-qa-build60.md`**, §3 et §4, sur l'artefact, **en release**, contre la
   production. Appareils : **un iPhone SE** et **un Android d'entrée de gamme en 360 dp**.
3. Ce que seul un vrai téléphone prouve, et que le simulateur n'a pas pu montrer : **notifications
   réelles** (réception et tap), **vraie 3G**, **vrai mode avion**, **VoiceOver et TalkBack
   écoutés**, **connexion Google**, **une mise à jour par-dessus la 59** (le compte et les suivis
   restent).
4. Aucune fenêtre de drapeau à ouvrir pour la 60 : `storeReviewPrompt` est déjà ouvert. Apple
   n'affiche jamais la fenêtre de note dans TestFlight, et Google seulement pour une app installée
   depuis Play : seule la ligne du profil s'y vérifie.
5. Un ✗ non résolu bloque la soumission, sauf un défaut que le propriétaire a choisi de laisser
   (§0.1, a), et sauf Push-2 et Push-3 sur iPhone : ils ne peuvent pas réussir tant que la clé d'Apple
   (APNs) n'est pas posée dans la console Firebase. La recette ne vaut que signée en bas de la fiche.

## 7. Consoles

| Quoi | Où | Note |
|---|---|---|
| Data Safety (Play), App Privacy (Apple) | Pack 60 §4 | Inchangées : la nationalité et le pays choisis dans le quiz et le simulateur ne quittent pas le téléphone, et l'enregistrement d'écran, coupé dans PostHog depuis le 26/12/2026, s'arrête de toute façon pendant ce choix |
| Classification par âge | Pack 60 §4 | « Réseaux sociaux » reste à « non » tant que `community` est fermé |
| Captures d'écran | App Store Connect, Play Console | À refaire seulement si l'une d'elles montre le quiz d'une fiche pays, le simulateur ou « Mes suivis » (pas vérifié) |

## 8. Soumettre 🔒

**Le jour même, avant d'appuyer :**

- relancer les commandes de l'étape 2 : `courses=true`, `eefSpace=true`, `scholarshipMatch=false`,
  `onboardingV2=false`, `eefHelpBubble=false`, `eefPrivateSchools=false`, `community=false`,
  `assistBridge=false`, `caseMessaging=false`, `newScholarshipAlerts=false`, `dailyContent=false`,
  et les trois drapeaux du parrainage à `false` ;
- **relire les quatre listes de refus de visa** sur leurs pages officielles (`sourceUrl` de
  `/config/app` : États-Unis, Royaume-Uni, Canada, Émirats). Une liste changée se corrige **côté
  serveur**, sans nouvelle build : par une PR sur
  `backend/src/modules/config/student-visa-restrictions.ts` puis un déploiement, ou par les
  variables `KPB_US_VISA_…`, `KPB_UK_VISA_…`, `KPB_CANADA_VISA_…` et `KPB_UAE_VISA_…` du serveur
  (format dans `.env.example` ; aucune action **VPS ops** ne les pose) ;
- se connecter avec le **compte de démonstration** (code fixe) et ouvrir « Cours ».

**App Store** : créer la version **2.3.2**, rattacher la build **`60`** — jamais la 59.
« Nouveautés » = pack 60 §2 ; *Notes for Review* = le texte **complet** du pack 60 §3, à coller
**seul**. Sortie automatique après validation, et **« Phased release for automatic updates »**
cochée, comme pour la 59.

**Google Play** : production, AAB du run de `RELEASE`, notes = pack 60 §2 (bloc Google Play). La
publication gérée est **désactivée** : la version part dès que Google l'accepte. Pourcentage de
départ : décision **f** du §0.1.

**Le jour de l'envoi**, reporter dans `docs/release-ledger.md` le SHA de `RELEASE` et « téléversée
le … » sur la ligne `60` — après l'étape 5, jamais pendant.

## 9. Après la soumission

1. **Surveiller** : plantages (Crashlytics, Android vitals), erreurs du serveur, `push.fcm=true`,
   retours des élèves. Critères et seuils : pack 57 §6.2. Un critère tombe : suspendre dans la
   console, corriger dans une 61.
2. **Au registre**, la ligne « Version marketing EN VENTE » passe à `2.3.2` **avec la préparation de
   la 61**, pas avant : `test/release/build_number_test.dart` exige que `pubspec.yaml` porte une
   version strictement supérieure à celle en vente.
3. **Proposer la mise à jour dans l'app** quand Play est à 100 % et la publication iOS terminée :
   une PR met `RECOMMENDED_APP_VERSION="2.3.2"` dans `.github/scripts/vps-ops.sh`, puis Actions →
   **VPS ops** → `recommended-version-set` (simulation, puis application). **Ce geste n'a jamais été
   fait pour la 59** : aujourd'hui, l'app ne propose aucune mise à jour à ceux qui sont encore en
   2.3.0.
4. **`KPB_MIN_APP_VERSION`** reste `0.0.0` (pack 57 §6.4).
5. **Vers le 25/02/2027** : la mesure canadienne annonce sa fin. La date passée **ne lève rien toute
   seule** : vérifier la page officielle, puis mettre la liste à jour côté serveur.
6. **Le concours** (25/01 → 07/02/2027) : ses drapeaux ne s'ouvrent pas pendant une revue, sauf
   notes réécrites (§0.1, e).
7. **`roll-omnes-fall-2027`** : seulement quand la 2.3.1 ou plus récente est chez la **majorité** des
   comptes actifs (`docs/runbook-rentrees-partenaires.md`).
8. Ne jamais poser `KPB_EEF_ENABLED=true`. Aucun tag `v2.3.2` poussé pendant la release.
9. Supprimer la copie propre une fois la version en vente : `git worktree remove ../kpb-release-60`.
