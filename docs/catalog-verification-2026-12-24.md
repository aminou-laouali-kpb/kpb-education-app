# Relecture de Stipendium Hungaricum et des fiches à publier — 24 et 25/12/2026

> Complément de la relecture mensuelle du 30/11/2026
> (`docs/catalog-verification-2026-11-30.md`). Preuves :
> `docs/evidence/catalog-2026-12-24/G1.json` (Hongrie) et `G2.json` (UWC
> Burkina Faso).
>
> Déclencheur : la fiche servie disait encore « prévision », avec une clôture
> estimée au 15 janvier 2027, alors que l'appel est ouvert depuis le 15 décembre.

## Méthode

- Le portail de candidature `apply.stipendiumhungaricum.hu` a été lu
  directement, sans page de contrôle anti-robot, le 24/12/2026 jusqu'à
  22:17 UTC : page d'accueil, avis du 22/12, appel licence-master, liste des
  pièces, annuaire des organismes d'envoi.
- `stipendiumhungaricum.hu` (`/about/`, `/apply/`, `/partners/`) répond 404 :
  coupure annoncée par l'avis, du 23/12/2026 au 04/01/2027. Les sources de la
  fiche passent donc sur le portail.
- Une copie de l'appel hébergée par l'université ELTE porte l'ancienne date et
  l'ancienne liste de pays : **écartée**.

## Résultat

| Fiche | Verdict | Détail |
|---|---|---|
| `stipendium_hungaricum_2027_forecast` | **corrigée** | cycle ouvert et confirmé, clôture au 01/02/2027 à 14 h (13:00 UTC), pays et âge ajoutés |

- L'identifiant technique garde son suffixe `_forecast` : c'est la clé de la
  fiche en base et des favoris des élèves. Le changer créerait une seconde
  fiche.
- **Pays.** La bourse est réservée aux citoyens des 98 partenaires de l'appel.
  Bénin, Cameroun, Centrafrique, Congo (Brazzaville), Côte d'Ivoire, Gabon, Guinée,
  Mauritanie, Niger, Sénégal et Togo n'y sont pas : la fiche le dit, et la
  règle structurée (`eligibility.v1.ts`) l'écarte pour ces nationalités.
- **Nomination.** Obligatoire, et non « lorsque cette étape s'applique ».
- **Âge.** 18 ans au 31/08/2027, sauf études de danse.
- Montants (43 700 HUF par mois, 40 000 HUF pour le logement) : inchangés.
- **Allocation.** En première année, il faut suivre le cours de hongrois ; un
  échec à l'examen la ramène à 30 000 HUF par mois.
- **Pièces.** Relevés de notes exigés avant la clôture. Diplôme, langue et
  passeport peuvent suivre jusqu'au 01/08/2027, avec une déclaration signée.
- L'appel (section 2.1) dit que la candidature est sans frais et « highly
  suggest not to apply through any agencies » : la fiche le dit. À garder en
  tête avant toute offre d'accompagnement payante sur cette bourse.

## Ce qui reste ouvert

- **Mali** : absent de l'appel, présent dans l'annuaire des partenaires. La
  règle structurée n'est pas certifiée tant que ce point n'est pas tranché.
- Les 98 codes viennent de la section 2.1 de l'appel ; le Kosovo y figure mais
  reste hors de la liste de pays de l'app (décision du propriétaire).
- La comparaison ligne à ligne avec l'appel 2026-2027 n'a pas été faite
  (ancien PDF introuvable).
- Les autres fiches n'ont pas été rouvertes (relues le 30/11 ; UP Mastercard
  le 04/12), sauf les 8 ci-dessous.

## Les 8 autres fiches de cette publication, relues le 25/12/2026

Elles avaient été corrigées le 30/11 sans jamais être publiées.

| Fiche | Verdict | Détail |
|---|---|---|
| `uwc_burkina_faso_2027_forecast` | **suspendue** | communiqué du comité, publié le 12/12/2026 ; voir plus bas |
| `uwc_tanzania_2027_forecast` | conforme | 1er décembre 2026 au 8 janvier 2027 |
| `taiwan_icdf_2027` | conforme | 1er décembre 2026 au 15 mars 2027 ; guide « v2 » du 08/12 non comparé |
| `york_pise_2027_forecast` | conforme | 27 janvier, puis 4 février 2027 |
| `erasmus_mundus_joint_masters_2027` | conforme | aucune date commune |
| `eiffel_excellence_master_2027` | conforme sur les dates | 6 janvier 2027 ; à ajouter : charte signée par le candidat |
| `cmu_africa_mastercard_2027` | conforme sur les dates | 15 janvier 2027 ; seuls les frais du Duolingo étaient pris en charge, avant le 15 décembre |
| `daad_epos_2027` | non relisible | sites du DAAD hors ligne depuis une cyberattaque le 17/12 (`daad-interim.de`) ; à relire en janvier |

**UWC Burkina Faso.** Le comité suspend « l'ensemble de ses activités au
Burkina Faso, y compris le processus de recrutement des boursiers au titre de la
campagne 2027 ». La page « How to apply », modifiée le 03/12, affiche encore les
anciennes dates : le communiqué, plus récent, prime. Le dépôt passe la fiche en
`suspended`, fenêtre arrêtée au 12/12 : une fois écrite en base, elle sort des
listes et ne déclenche plus de rappel, comme UCT. Ce texte n'a pas encore été
validé par le propriétaire : `publish-catalog` est lancé avec
`hold=uwc_burkina_faso_2027_forecast`. Après son accord, relancer sans `hold`.
