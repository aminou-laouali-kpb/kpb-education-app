# Relecture mensuelle des 36 bourses aux sources officielles — 01/01/2027

> Journal de ce qui a été **réellement lu** le 01/01/2027, et de ce qui ne l'a
> pas été. Les rapports bruts des huit relecteurs (une entrée par fiche, une
> citation par source) sont versionnés dans
> `docs/evidence/catalog-2027-01-01/G1.json` … `G8.json`. Méthode :
> `docs/catalog-verification-sop.md` (« La relecture mensuelle des bourses »),
> identique à la vague du 30/11.
>
> Déclencheur : le contrôle à l'horloge du jour était rouge depuis le 30/12
> (issue #463 : 30 fiches relues le 30/11 au-delà du plafond de 30 jours, et
> UWC Kenya ouverte après sa clôture du 31/12).

## Méthode

- Les 110 pages sources ont été téléchargées à 17:50 UTC avec `curl`
  (User-Agent de navigateur) ; PDF convertis par `pdftotext`. 91 pages se
  lisent directement.
- **Aucun navigateur n'a été utilisé cette fois** : les pages qui refusent
  `curl` (Chevening, daad.de, www.up.ac.za, deux pages AUC) n'ont pas été
  contournées. Elles sont comptées comme non relues (voir plus bas).
- Huit relecteurs indépendants ont relu chacun quatre fiches, en lecture seule
  sur le dépôt, avec le droit de retélécharger une page une fois en `curl`
  simple et de suivre les liens du site officiel quand il a déménagé.
- **189 citations**, toutes retrouvées mot pour mot (espaces, guillemets et
  casse normalisés) dans les pages enregistrées. Aucune ne vient de `WebFetch`.
- `checkedAt` de chaque fiche = l'heure réelle de fin de lecture de sa fiche
  (`date -u`), entre 17:54 et 17:59 UTC. Pour le lot G4, l'heure a été prise
  une seule fois, après la lecture des quatre fiches (17:56:17). Aucune date
  n'a été posée sur une fiche non relue.
- Les corrections ont été appliquées par un seul rédacteur, chacune justifiée
  par une citation de la page.

## Résultat

| Verdict | Fiches |
|---|---|
| inchangées (`confirmed`) | 19 |
| corrigées (`needs_changes`) | 13 |
| **non relues — `checkedAt` inchangé** | **4** |

### Fiches NON relues (gardent leur ancienne date)

| Fiche | Cause | Date gardée | Péremption |
|---|---|---|---|
| `chevening_2027` | `curl` échoue (HTTP/2 coupé, puis réponse vide en HTTP/1.1) | 30/11/2026 18:04 | **déjà périmée** |
| `daad_helmut_schmidt_2027` | daad.de et static.daad.de répondent 403 à `curl` | 30/11/2026 18:04 | **déjà périmée** |
| `daad_epos_2027` | idem | 30/11/2026 18:08 | **déjà périmée** |
| `up_mastercard_scholars_2027` | blocage Cloudflare (403) sur tout `www.up.ac.za` | 04/12/2026 07:46 | **04/01/2027 07:46 UTC** |

Le 30/11, Chevening et les pages DAAD avaient été ouvertes dans un navigateur
(Chromium) ; cette fois, cette lecture n'a pas été autorisée et rien n'a été
contourné. **Tant que ces fiches ne sont pas relues dans un navigateur
ordinaire, le test `reste importable à la date du jour` et le contrôle de
fraîcheur restent rouges** (pour elles seules : en leur donnant une date
fraîche à titre d'essai, toute la suite du catalogue passe, 1 034 tests).

**AUC** (`auc_excellence_2027`) : trois sources sur cinq sont relues et
inchangées (cycle Fall 2027 ouvert, 1er février et 1er juin 2027), mais la
présentation et la page des frais répondent 403. Le constructeur de fiches ne
porte qu'une date par fiche : AUC **garde sa date du 25/12/2026** (valable
jusqu'au 25/01/2027).

## Exceptions à la règle « cinq sources lues »

- **`brunei_government_scholarship_2027_forecast`** : le site du ministère
  a été refondu. L'ancienne page `pages/online-bdgs.aspx` ne renvoie plus
  qu'une coquille ; les nouvelles pages `/scholarships/government` et
  `/scholarships/applications` sont rendues par le fichier JavaScript officiel
  du site (`/wp-content/themes/mfa-static/dist/assets/index-Bsh2CAsn.js`),
  téléchargé en `curl` simple. Le texte de l'appel (dates, âge, anglais, pièces)
  y a été lu mot pour mot : c'est le texte que la page affiche. Les montants
  des avantages (500 BND par mois, 150 BND de repas, 600 BND de livres, vols)
  **ne sont plus publiés** sur la nouvelle page : ils restent dans la fiche mais
  ne sont pas revérifiés ce mois-ci. Le ministère signale une panne temporaire
  du portail de candidature ; la fiche le dit.
- **`kazakhstan_foreign_students_2027_forecast`** : `studyin.kz/admission`
  reste une application JavaScript (exception connue depuis le 24/10).
- **`australia_awards_africa_2028_forecast`** : le portail OASIS répond
  toujours 503 ; la source `application` reste la page officielle « apply ».
- **`taiwan_icdf_2027`** : le lien du guide 2027 v1 renvoie « page does not
  exist » ; la page programme publie le guide **v3**, qui devient la source
  `eligibility`.

## Corrections appliquées

| Fiche | Correction | Preuve |
|---|---|---|
| `brunei_government_scholarship_2027_forecast` | passe **`open`**, dates **confirmées** : 15/12/2026 → 15/02/2027 (`20:59:59Z`, aucune heure publiée) ; nom « 2027–2028 », libellés, description (établissements, candidature séparée, panne du portail), critère « test d'aptitude médicale », pièces (copies certifiées de l'acte de naissance et du passeport, plus de « deux références »), nouvelles URL | « Applications open 15 December 2026 », « Applications close 15 February 2027 », « Pass Medical Fitness Test » |
| `uwc_kenya_entry_2027` | libellé : l'entrée 2028 est annoncée (ouverture le 1er juillet 2027, pièces du 1er au 31 décembre 2027) | « Entry 2028 application window will open from 1st July 2027. » |
| `uwc_burkina_faso_2027_forecast` | âge : fenêtre de naissance publiée (1er septembre 2009 – 31 août 2011) au lieu de « 16 à 18 ans » ; critère structuré aligné (16 ans au moins, moins de 18 ans au 31/08/2027) | « Applicants eligible for 2027 selection must be born between September 1st 2009 to August 31st 2011 » |
| `turkiye_scholarships_2027_forecast` | diplôme « avant août 2027 » ; ajout : pas de bourse de Master en sciences de la santé | « (before August) », « Türkiye Scholarships does not award scholarships in the field of health sciences. » |
| `taiwan_icdf_2027` | source `eligibility` : guide 2027 v3 | « 2027 TaiwanICDF Scholarship Application Guidebook_v3.pdf » |
| `york_pise_2027_forecast` | ajout de la définition du candidat du secondaire (moins de 21 ans au 31 décembre de l'année d'admission, etc.) | « You are less than 21 years old by the end of the calendar year in which you are admitted to the University » |
| `gates_cambridge_2027` | fonds de développement académique jusqu'à 5 000 £ ; exclusions à jour (PhD à temps partiel en pilote, PGDip retiré de la liste) ; libellé : la date du 8 décembre est passée | « from up to £750 to up to £5,000 », « pilot a scheme … part-time doctoral degree (PhD) » |
| `cmu_africa_mastercard_2027` | libellé et étape 2 : l'échéance anticipée du 15/12 est passée, reste le 15/01/2027 avec un score DET, IELTS ou TOEFL valide | « Any application received after the early application deadline will only be considered if submitted with valid DET/IELTS/TOEFL. » |
| `knight_hennessy_2027` | ajout : sanctions OFAC (24/08/2026), candidatures depuis l'Iran non traitées | « Stanford is currently unable to file or process applications … » |
| `rhodes_southern_africa_2027` | libellé : réouverture annoncée en 2027 pour une entrée à Oxford en 2028 (« vers juin » n'était publié nulle part) | « notified when applications reopen in 2027, for entry to University of Oxford in 2028 » |
| `eiffel_excellence_master_2027` | critère : résider actuellement à l'étranger (volet Master) | « seuls les candidats résidant actuellement à l'étranger sont éligibles » |
| `uct_international_refugee_2027` | libellé et description datés du 01/01/2027 ; la fenêtre projetée est passée sans appel | « The call for applications for 2026 will not open, due to funding constraints. » |

## Propositions non appliquées

- **AUC, exemption d'anglais** : la page undergraduate dit que l'université ne
  dispense personne « solely on the basis of citizenship or graduation from an
  English-medium secondary school ». L'exemple de la fiche (quatre dernières
  années en anglais dans un pays anglophone) vient sans doute de la page des
  exigences de langue, qui répond 403 : à trancher à la prochaine lecture.
- **UCT, `estimatedCloseAt`** (21:59 → 20:59:59) : estimation d'un cycle
  suspendu, sans effet pour l'élève.
- **Doctorat** (Kazakhstan, Heydar Aliyev, TaiwanICDF, Türkiye–IsDB ouvrent
  aussi le doctorat) : choix éditorial, non modifié.
- **Stipendium Hungaricum** : le Kosovo est pays partenaire mais n'a pas de
  code pays dans le dépôt.

## Après fusion

Déployer le backend, puis lancer `publish-catalog` (VPS ops, `dry_run=false`) :
le déploiement ne publie pas les données.
