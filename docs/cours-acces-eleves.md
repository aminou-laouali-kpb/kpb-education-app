# Cours : donner et retirer l'accès aux élèves

> Écrit le 04/12/2026 avec le code de la branche `feat/cours-hsk`. Rien de ce qui suit n'est en
> production tant que la PR des cours n'est pas fusionnée et déployée.

## Les règles

| Cours | Accès à l'import | Qui ouvre |
|---|---|---|
| HSK 1 | gratuit (tout élève connecté) | personne : déjà ouvert |
| HSK 2, 3, 4 | réservé | l'équipe, élève par élève |
| CSCA | réservé | l'équipe, élève par élève |
| Anglais 1 et 2 | gratuit | personne : déjà ouvert |
| Anglais 3 et suivants | réservé | l'équipe, élève par élève |

- Un cours peut être **ouvert à tous** ou **réservé** à tout moment : administration → Cours →
  choisir le cours → « Ouvrir à tous » / « Réserver ». Un réimport des leçons ne défait pas ce
  choix.
- Un cours réservé n'envoie **aucune leçon** (donc aucun lien YouTube) à un élève qui n'a pas
  l'accès : le verrou est côté serveur.
- L'accès n'est **jamais vendu dans l'app** (règle Apple 3.1.1) : pas de prix, pas de bouton
  d'achat. L'élève qui n'a pas l'accès voit « Réservé » et peut écrire à un conseiller.

## Voie 1 — dans l'administration

Administration → **Cours** → « Accès par élève ».

1. Taper le prénom, le nom ou l'e-mail de l'élève (deux lettres suffisent ; chaque mot tapé doit
   se retrouver dans le nom ou l'e-mail). 25 résultats au plus.
2. Cliquer sur l'élève : la liste des cours réservés s'affiche, avec « Donner l'accès » ou
   « Retirer » pour chacun.

On peut aussi partir d'un cours : choisir le cours, saisir l'e-mail de l'élève, « Donner
l'accès ». **Si aucune inscription n'existe avec cette adresse**, l'accès est mis **en attente** :
il s'ouvre tout seul dès que l'élève crée son compte avec la même adresse et ouvre « Cours ». Les
accès en attente sont listés sous le cours et peuvent être annulés.

Rôles autorisés : Responsable de contenu, Admin, Super admin.

## Voie 2 — formulaire Google → n8n → serveur

Le serveur expose une entrée réservée à n8n :

```text
POST https://api.kpbeducation.cloud/api/integrations/course-access
En-tête : x-kpb-webhook-secret: <le secret>
Corps (JSON) :
{
  "email": "eleve@example.com",
  "courses": ["hsk-2", "csca-maths"],
  "action": "grant",
  "reason": "Candidat CSC 2027"
}
```

- `courses` : les identifiants des cours tels qu'ils apparaissent dans l'administration
  (colonne « Cours », la ligne grise sous le titre : `hsk-2`, `hsk-3`, `csca-maths`, …). Un
  identifiant inconnu fait refuser toute la demande (erreur 400), rien n'est écrit.
- `action` : `grant` (par défaut) ou `revoke`.
- `reason` et `expiresAt` (date ISO) sont facultatifs.

Réponse :

```json
{
  "email": "eleve@example.com",
  "accountFound": true,
  "results": [
    { "course": "hsk-2", "status": "granted" },
    { "course": "csca-maths", "status": "pending" }
  ]
}
```

| `status` | Sens |
|---|---|
| `granted` | le compte existe, l'accès est ouvert |
| `pending` | aucun compte avec cette adresse : accès en attente, ouvert à la première connexion |
| `already_free` | le cours est ouvert à tous, rien à faire |
| `revoked` | accès (ou accès en attente) retiré |
| `nothing_to_revoke` | il n'y avait rien à retirer |

### Mise en place (une fois)

1. **Créer le secret** (au moins 32 caractères aléatoires) et le poser sur le serveur dans
   `KPB_COURSE_ACCESS_WEBHOOK_SECRET`, puis recréer l'API. Tant que la variable est vide ou trop
   courte, l'entrée répond 404 : elle est fermée.
2. **Formulaire Google** : une question « Adresse e-mail utilisée dans l'app Karatou » (réponse
   courte, validation « adresse e-mail ») et une question à cases à cocher « Cours demandés ».
   Le formulaire reste **interne à l'équipe** : quiconque peut le remplir peut ouvrir un cours.
3. **n8n** : déclencheur « Google Sheets — nouvelle ligne » (la feuille des réponses du
   formulaire), puis un nœud « HTTP Request » vers l'URL ci-dessus, méthode POST, corps JSON,
   en-tête `x-kpb-webhook-secret` lu depuis un identifiant n8n (jamais écrit en clair dans le
   workflow). Faire correspondre chaque case du formulaire à l'identifiant du cours.
4. **Essai** : remplir le formulaire avec une adresse de test, vérifier dans l'administration
   (Cours → le cours) que l'accès apparaît, signé `webhook:n8n`, puis le retirer.

### Sécurité

- Le secret voyage dans un en-tête, jamais dans l'URL ; il est comparé à temps constant.
- Mauvais secret : 401, rien n'est écrit. L'entrée est limitée comme toute écriture (60 appels
  par minute et par adresse IP).
- L'entrée ne lit rien : elle ne dit pas si une adresse a un compte au-delà du champ
  `accountFound` de la réponse, que seul n8n reçoit.
- Changer le secret : poser la nouvelle valeur sur le serveur, recréer l'API, mettre à jour
  l'identifiant dans n8n.

## Mettre des cours en ligne sans nouvelle version de l'app

Les leçons et leurs liens YouTube vivent sur le serveur. Pour ajouter ou compléter un cours :

```bash
npm run courses:import -- <fichier.json>                          # aperçu, n'écrit rien
npm run courses:import -- <fichier.json> --apply                  # écrit
npm run courses:import -- <fichier.json> --apply --allow-missing-videos
```

- Sans `--allow-missing-videos`, une leçon sans lien YouTube fait refuser tout le fichier.
- Avec, les leçons sans lien sont enregistrées mais **jamais montrées** aux élèves : la carte du
  cours affiche « N leçons à venir ». Quand le lien arrive, réimporter : la leçon apparaît.
- Un fichier qui oublie un lien déjà en ligne **ne retire pas** la vidéo.
- Un cours nouveau arrive en brouillon : le publier (ou l'annoncer « bientôt ») dans
  l'administration.
- Une famille de cours nouvelle (au-delà de HSK, CSCA, anglais) s'affiche dans l'app déjà
  publiée si son titre est ajouté dans `backend/src/modules/courses/courses.labels.ts` :
  déploiement du serveur seulement.

### Le cours d'anglais

Le dossier du cours d'anglais tient son manifest dans un autre format. Une commande le
convertit, sans rien écrire sur le serveur :

```bash
npm run courses:adapt-english -- "<dossier du cours>/manifest.json" anglais.app.json
npm run courses:import -- anglais.app.json --allow-missing-videos            # aperçu
npm run courses:import -- anglais.app.json --allow-missing-videos --apply    # écrit
```

- Les six modules deviennent six cours de la famille « Anglais » : `anglais-1-fondations`,
  `anglais-2-intermediaire`, `anglais-3-academique`, `anglais-4-duolingo`, `anglais-5-toefl`,
  `anglais-6-ielts`.
- À leur création, les deux premiers sont ouverts à tous et les quatre autres réservés. Les
  champs `requiresPass` et `isFreePreview` du manifest ne sont pas repris : l'accès se règle par
  cours, dans l'administration.
- Le lien YouTube se colle dans `youtubeUrl` du manifest du cours (adresse complète ou
  identifiant). Champ vide : la leçon est « à venir ». Adresse illisible : la conversion refuse
  tout le fichier.
- Chaque fois que des liens sont ajoutés : reconvertir puis réimporter. Les leçons apparaissent
  dans l'app sans nouvelle version.
- Essai du 04/12/2026 sur une base jetable : 6 cours, 117 leçons créées, aucune vidéo en ligne
  (les 117 liens sont encore vides).

## Ouvrir ou fermer « Cours » dans l'app

L'entrée « Cours » de l'app et les routes des cours sont fermées tant que `KPB_COURSES_ENABLED`
ne vaut pas `true`. Depuis GitHub : Actions → **VPS ops** → `courses-on` (simulation d'abord,
puis décocher « dry_run » pour appliquer) ; `courses-off` referme tout de suite. À ouvrir
seulement après l'import des cours et la publication de HSK 1 dans l'administration.

L'import lui-même se lance encore sur le serveur (`npm run courses:import`) : le fichier d'un
cours pèse une dizaine de Mo (sons des quiz compris) et n'est pas dans le dépôt.
