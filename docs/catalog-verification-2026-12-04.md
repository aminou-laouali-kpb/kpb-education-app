# Relecture de la bourse UP Mastercard — 04/12/2026

> Complément de la relecture mensuelle du 30/11/2026
> (`docs/catalog-verification-2026-11-30.md`), qui avait laissé cette seule
> fiche de côté. Preuves : `docs/evidence/catalog-2026-12-04/G1.json`.
>
> Déclencheur : le contrôle planifié `catalog-freshness.yml` est rouge depuis le
> 02/12 pour `up_mastercard_scholars_2027` (lue le 31/10, plafond de 30 jours).

## Méthode

- Les quatre pages `www.up.ac.za` de la fiche ont été ouvertes dans un
  navigateur et lues en texte affiché, le 04/12/2026 entre 07:30 et 07:46 UTC.
  Elles se sont chargées normalement, sans page de contrôle anti-robot.
- Le formulaire undergraduate 2027 (PDF hébergé sur
  `drupalwebprod-files.up.ac.za`, lié depuis « How to apply ») a été relu sur
  ses trois premières pages ; son `VersionId` est le même qu'en octobre. Le
  formulaire postgraduate n'a pas été rouvert (même `VersionId` qu'en octobre).
- Un premier essai de lecture automatisée par un proxy « furtif » a renvoyé les
  pages : ce résultat a été **écarté** et ne sert de preuve à rien ici, cette
  voie contournant le blocage du site. Seule la lecture au navigateur compte.

## Résultat

| Fiche | Verdict | Détail |
|---|---|---|
| `up_mastercard_scholars_2027` | **corrigée** (libellé) | une étape reformulée ; `checkedAt` = 04/12/2026 07:46 UTC |

- Cycle : toujours `closed`. La page publie « Undergraduate: 31 August 2026
  Postgraduate: 30 September 2026 » et les formulaires nommés 2027. **Aucun
  cycle 2028 n'est publié.**
- Avantages, critères, pièces, contact (`mcfsp@up.ac.za`, +27 (0)12 420 4297),
  entretien : conformes aux pages.
- **Corrigé** : l'étape 1 attribuait à « la page officielle » la date du
  30 juin 2026 pour postuler à UP. La page « How to apply » dit 30 septembre
  2026 (clôture de la bourse) ; le 30 juin vient du formulaire undergraduate
  2027, point 6 (« Apply by 30 June 2026 for admission into a faculty »). La
  date est gardée, sa source est corrigée.
- Désaccord du 31/10 entre `application-instructions` et les formulaires 2027
  (Honours, facultés) : inchangé, toujours à trancher auprès de
  `mcfsp@up.ac.za` si un élève vise un Honours.

## Ce qui n'a pas été fait

- Les critères d'éligibilité structurés n'ont pas été relus.
- Les 35 autres fiches n'ont pas été rouvertes (relues le 30/11).
