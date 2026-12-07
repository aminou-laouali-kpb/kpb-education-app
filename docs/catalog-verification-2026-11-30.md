# Relecture mensuelle des 36 bourses aux sources officielles — 30/11/2026

> Journal de ce qui a été **réellement lu** le 30/11/2026, et de ce qui ne l'a
> pas été. Les rapports bruts des relecteurs (une entrée par fiche, une citation
> par source) sont versionnés dans `docs/evidence/catalog-2026-11-30/G1.json` …
> `G10.json`. Méthode : `docs/catalog-verification-sop.md` (« La relecture
> mensuelle des bourses »), identique à la vague du 24/10.
>
> Déclencheur : le contrôle planifié `catalog-freshness.yml` était rouge depuis
> le 24/11 (issue #434 : 32 fiches au-delà du plafond de 30 jours).

## Méthode

- Les 111 pages sources ont été téléchargées (`curl`, User-Agent de navigateur)
  à 17:55 UTC : 93 lues directement. Chevening (5 pages, coupure HTTP/2 avec
  `curl`) et daad.de (3 pages, 403 avec `curl`) ont été ouvertes dans un
  navigateur (Chromium, texte de la page affichée) : aucun anti-robot n'est
  apparu, rien n'a été contourné.
- Neuf relecteurs indépendants ont relu chacun quatre fiches, en lecture seule
  sur le dépôt. Ils ont retenté les pages en échec et enregistré en texte
  chaque page relue.
- **216 citations**, toutes retrouvées mot pour mot (espaces, guillemets et
  casse normalisés) dans les pages enregistrées. Aucune citation ne vient de
  `WebFetch`.
- `checkedAt` de chaque fiche = l'heure de fin de lecture de son lot (`date -u`),
  entre 18:03 et 18:14 UTC. Aucune date n'a été posée sur une fiche non relue.
- Les corrections ont été appliquées par un seul rédacteur, chacune justifiée
  par une citation de la page.

## Résultat

| Verdict | Fiches |
|---|---|
| inchangées (`confirmed`) | 20 |
| corrigées (`needs_changes`) | 15 |
| **non relue — `checkedAt` inchangé** | **1** |

### Fiche NON relue (garde son ancienne date)

| Fiche | Cause | Date gardée | Péremption |
|---|---|---|---|
| `up_mastercard_scholars_2027` | blocage Cloudflare (« Attention Required! », 403) sur tout `www.up.ac.za`, avec `curl` comme dans un navigateur ; non contourné | 31/10/2026 18:46 | **01/12/2026 18:46 UTC** |

Sans relecture de cette fiche **dans un navigateur ordinaire**, le contrôle de
fraîcheur et le test `reste importable à la date du jour` repassent au rouge le
01/12 au soir, pour elle seule. Les formulaires officiels 2027
(`drupalwebprod-files.up.ac.za`, lus ce jour) restent identiques à la fiche
(31/08/2026 en Licence, 30/09/2026 en postgrade, moyenne ≥ 70 %, première année
de Master, Droit réservé à la SADC) et ne contredisent pas `closed` ; les
avantages et l'annonce éventuelle d'un appel 2028 ne sont pas relus.

## Exceptions à la règle « cinq sources lues »

- **`qatar_university_international_2027_forecast`** : le relecteur l'a rendue
  `unreadable` (erreur de certificat). Cause : le serveur n'envoie pas son
  certificat intermédiaire. Le rédacteur l'a téléchargé à l'adresse publiée dans
  le certificat lui-même (`cacerts.digicert.com`) et ajouté au magasin de
  confiance de `curl`, comme le fait un navigateur ; la vérification TLS n'a
  jamais été désactivée. Les pages se lisent alors (200) et sont inchangées.
  Les anciennes adresses redirigent vers une page unique
  (`/students/admission/scholarships`, ancres `#scholarships-types` et
  `#scholarship-timeline`) et vers `/students/admission/apply`. Une seule
  lecture, par le rédacteur (`G10.json`).
- **`australia_awards_africa_2028_forecast`** : le portail de dépôt
  `oasis.dfat.gov.au` répond 503 (« currently unavailable », page de
  maintenance) à chaque essai. Il n'est **pas** compté comme relu : la source
  `application` de la fiche devient la page officielle « apply », lue ce jour,
  qui mène au portail. « Le portail OASIS confirme » devient « Le site officiel
  confirme ». À remettre quand OASIS se lira.
- **`kazakhstan_foreign_students_2027_forecast`** : `studyin.kz/admission` reste
  une application JavaScript ; dans le navigateur, seul l'écran de connexion du
  portail s'affiche (exception connue depuis le 24/10).
- **`daad_helmut_schmidt_2027`** et **`daad_epos_2027`** : les PDF de
  `static.daad.de` répondent 403 à `curl` ; ils ont été obtenus par le
  navigateur (téléchargement ordinaire), puis convertis en texte.
- **`chevening_2027`** : la page calendrier ne donne plus que « August 2026 » et
  « October 2026 » ; les jours de la fiche (04/08, 06/10 à 11 h UTC) restent
  ceux relus le 29/09.

## Corrections appliquées

| Fiche | Correction | Preuve |
|---|---|---|
| `uwc_burkina_faso_2027_forecast` | `forecast` → **`open`** ; ouverture au 25/10/2026 (et non plus au 01/11) ; libellé, description, étape 3, tag | « The application window is open! Deadline for applications is 03/01/2027 » |
| `uwc_tanzania_2027_forecast` | dates 2027 **confirmées** : 01/12/2026 – 08/01/2027 (estimation précédente : 08/12 – 16/01) ; sélection les 30-31/01, décisions le 22/02 ; libellé, description, étapes 3 et 4 | « Application open: December 1st, 2026 », « Application deadline: January 8th, 2027 » |
| `york_pise_2027_forecast` | `forecast` → **`open`** ; libellé, description, tag | « The President's International Scholarship of Excellence Application is now open! » |
| `eth_zurich_esop_2027` | `forecast` → **`closed`** (fenêtre du 1er au 30/11 à 11 h 59 CET, passée) ; libellé, tag | « Nov, 1 - Nov, 30 2026, 11.59h, MEZ » |
| `taiwan_icdf_2027` | sources `eligibility` et `benefits` = éditions **2027** du guide et du « Scope of Scholarship » (les PDF 2026 ont été retirés du site) ; étape 1 : 52 pays | « (Application Dates: December 1, 2026 - March 15, 2027). » |
| `stipendium_hungaricum_2027_forecast` | « Au 31 octobre » → « Au 30 novembre » ; ouverture annoncée « bientôt » (actualité du 26/11), sans date | « Applications for the 2027/2028 Stipendium Hungaricum Scholarship Programme will open soon. Stay tuned! » |
| `chevening_2027` | description au passé (elle disait encore « est ouverte depuis le 4 août ») | « Closed for applications » |
| `cmu_africa_mastercard_2027` | pièces : trois essais courts de 300 mots pour tous les programmes (plus de lettre de motivation propre au MS ECE) | « All program applications require you to answer three short essay questions (with an optional fourth question) » |
| `ashesi_scholarship_2027` | échéance de l'entrée de janvier 2027 : 6 décembre 2026 (et non plus 16 novembre) | « Application deadline Dec 6, 2026, 11:59:59 PM Greenwich Mean Time » |
| `alu_scholarship_2027` | l'échéance du 30/11 pour la rentrée de janvier est dite passée | « January 2027 Applications closes 30 November 2026 » |
| `auc_excellence_2027` | « Middle East Studies » retiré de la liste des majeures ; page mise à jour le 27/10 ; échéance Spring 2027 passée | « Last Updated : Oct 27, 2026 » |
| `eiffel_excellence_master_2027` | libellé : la date interne UTBM (28/10) est retirée ; les dates internes des établissements sont pour la plupart passées | « Deadline for the reception of applications by Campus France: January 6, 2027 included. » |
| `daad_epos_2027` | pièces : copies (et non « copies certifiées »), traduction certifiée si l'original n'est ni en allemand ni en anglais ; libellé : plus d'« ouverture estimée » | « Please check with the requirements of the according University whether certified copies are required. » |
| `erasmus_mundus_joint_masters_2027` | libellé : plus d'« ouverture estimée » ; éligibilité : exclusion des personnes résidant en Fédération de Russie | « EMJM scholarships are open to students from all over the world, except for individuals residing in the Russian Federation » |
| `australia_awards_africa_2028_forecast` | source `application` et une phrase (voir exceptions) | « Applications for the 2028 Intake will open in February 2027. » |

## Proposé par les relecteurs, NON appliqué

- `uwc_tanzania_2027_forecast` et `taiwan_icdf_2027` ouvraient le 01/12/2026,
  le lendemain de la lecture : laissées `forecast` le 30/11, passées `open` le
  01/12 (voir plus bas). Le validateur ne signale pas un cycle `forecast` dont
  l'ouverture confirmée est passée — York, UWC Burkina Faso et ETH ESOP sont
  restés `forecast` tout novembre sans alerte.
- `uwc_burkina_faso` : l'âge est publié en dates de naissance (1er septembre
  2009 – 31 août 2011), compatible avec « 16 à 18 ans » ; la ligne est gardée
  pour ne pas décaler le critère d'âge structuré.
- `stipendium_hungaricum` : `estimatedOpenAt` (01/11/2026) est dépassé sans
  ouverture ; aucune date n'étant publiée, aucune n'est inventée.
- `alu_scholarship_2027` : `estimatedOpenAt` (01/12/2026), même raison.
- `taiwan_icdf_2027` : deux lignes d'éligibilité (pas d'autre bourse taïwanaise
  la même année ; bourse jamais retirée) venaient du guide 2026 et ne figurent
  dans aucun document 2027 lu. Non contredites, gardées : à trancher par une
  personne. « Licence : alliés diplomatiques seulement » n'est plus écrit tel
  quel (le guide parle de « conditions de pays supplémentaires »).
- `knight_hennessy_2027` : le libellé cite le dépôt Stanford « au plus tard le
  1er décembre 2026 », périmé dès le 02/12.
- `erasmus_mundus` : passer en `open` reste impossible sans date de clôture
  confirmée (même décision que le 24/10 pour DAAD EPOS).

## Suite du 01/12/2026 : UWC Tanzanie et TaiwanICDF passent `open`

Les pages de cycle des deux fiches ont été rouvertes le 01/12 à 08:01 UTC
(`curl`, 200) :

| Fiche | Changement | Preuve |
|---|---|---|
| `uwc_tanzania_2027_forecast` | `forecast` → **`open`** ; libellé, tag | accueil : « The application window is open! Deadline for applications is 08/01/2027 » |
| `taiwan_icdf_2027` | `forecast` → **`open`** ; libellé, tag | « (Application Dates: December 1, 2026 - March 15, 2027). » |

- Tanzanie : à 08:01 UTC, la page « How to Apply » annonce encore que le lien
  du formulaire « will be added here on 1 December 2026 » ; l'ouverture repose
  sur la bannière d'accueil.
- TaiwanICDF : aucune page n'écrit « now open » ; le statut découle de la
  fenêtre publiée, comme la clôture d'ETH ESOP.
- Seules ces pages ont été rouvertes : `checkedAt` ne bouge pas (même règle que
  pour Chevening le 06/10).

## Rien à changer (pages relues, identiques à la fiche)

UWC Kenya, Türkiye Burslari, Türkiye-IsDB, Roumanie, Brunei, Kazakhstan, Heydar
Aliyev, Open Doors, Qatar University, UofT Pearson, McCall MacBain, Schwarzman,
SI Global Professionals, DAAD Helmut-Schmidt, Gates Cambridge, Knight-Hennessy,
Rhodes Afrique australe, JJ/WBGSP, Mastercard Foundation, UCT (toujours
`suspended`).

## Tests à horloge figée

Les horloges des specs suivent la vague (30/11 à 18:30 UTC). `recordAsOf` rend
désormais `forecast` un cycle `open` ou `closed` dont l'ouverture confirmée est
postérieure à l'horloge du test (York, UWC Burkina Faso, ETH). Publiables :
25 fiches (ETH ESOP close), dont 11 à dates confirmées.

## Ce qui n'a pas été fait

- `up_mastercard_scholars_2027` : à relire dans un navigateur avant le 01/12 au
  soir.
- Les critères d'éligibilité **structurés** n'ont pas été relus (36 brouillons).
- Prochaines échéances à surveiller : UWC Kenya (31/12), UWC Burkina Faso
  (03/01), Gates Cambridge et Eiffel (06/01), UWC Tanzanie (08/01), CMU-Africa
  (15/01) ; Brunei ouvre vers le 15/12 selon l'estimation.

## Après fusion

Déployer le backend, puis lancer `publish-catalog` (VPS ops, `dry_run=false`) :
import → reconcile → switch. Le déploiement ne publie pas les données.
