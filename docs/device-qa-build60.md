# Fiche de recette — build 60

> **Pour qui.** Le propriétaire, ou un testeur désigné, avec la **build soumise** `2.3.2 (60)`
> installée depuis TestFlight et Play Internal, **en release**, contre la production.
>
> **Ce qu'il y a dedans.** §1 : ce qui a déjà été vu au simulateur. §2 : les dix-neuf défauts
> trouvés et ce qu'ils sont devenus ; **aucun ne reste à trancher avant l'archive**. §3 : les
> nouveautés à vérifier sur un vrai téléphone. §4 : ce qui marchait dans la 59 et doit encore
> marcher. §5 : les contrôles des boutiques.
>
> **Appareils.** Un **iPhone SE** et un **Android d'entrée de gamme en 360 dp** (360 × 640, 2 Go).
> Une vraie 3G (réglage « 3G seulement », ou *Network Link Conditioner* sur « 3G »), le vrai mode
> avion, la taille de texte à 1.0 puis 1.5, VoiceOver et TalkBack.
>
> **Comptes.** Un invité sur une installation neuve ; un compte existant avec des bourses suivies et
> un dossier ; un compte Google ; un téléphone qui a la **59** installée, pour la mise à jour.
>
> Cocher ☐ → ☑, ou ✗ avec ce qu'on a vu. Un « attendu » qui se révèle faux se corrige ici : on ne
> plie pas la recette à la build.

## 1. Vu au simulateur les 26 et 27/12/2026

iPhone 17e simulé, iOS 26.5, construit en mode développement, contre un serveur local réglé comme la
production (mêmes drapeaux, mêmes quatre listes de visa). **Ce n'est pas la build des boutiques, et
ce n'est pas une preuve sur téléphone.**

### Premier passage, le 26/12 : le code de `main`

| Quoi | Résultat |
|---|---|
| **Quiz des fiches pays** | États-Unis : Sénégal refusé, Ghana accepté. Royaume-Uni : Cameroun refusé, Niger accepté, la page officielle gov.uk s'ouvre. Canada : qui vit en Ouganda refusé, « Fin annoncée de la mesure : 25/02/2027 ». Émirats : RD Congo refusé. Maroc : aucune question sur la nationalité |
| **Simulateur d'éligibilité** | Sans nationalité : États-Unis, Royaume-Uni et Émirats « à vérifier », jamais « Éligible ». Nationalité sénégalaise : États-Unis refusés. Vit en Ouganda : États-Unis et Canada refusés. La nationalité est vide à la réouverture, rien n'en reste sur l'appareil |
| **PDF du simulateur** | Mêmes verdicts qu'à l'écran ; ni nationalité ni pays écrits |
| **« Mes suivis »** | Dates ouvertes, estimées, passées et « Date à confirmer » justes, identiques à l'onglet Bourses ; tri par date limite ; « Ne plus suivre » puis « Annuler » |
| **Réseau coupé 92 secondes**, session expirée pendant la coupure | L'élève reste connecté ; au retour, tout revient seul en 2 secondes |
| **Installation neuve** | Visite guidée, « Explorer sans compte », connexion par code reçu par e-mail, déconnexion |
| **Autres écrans** | Accueil, Dossiers, Outils KPB, Cours, « Études en France » |

### Second passage, le 26/12 : les corrections n° 1 à 5 et n° 11

| Défaut | Vu |
|---|---|
| n° 1 et 2 | PDF partagé depuis le simulateur : « 900 € / mois », « Budget suffisant (900 € pour 900 €/mois recommandés). », « Niveau d'anglais intermédiaire ». Toujours ni nationalité ni pays de résidence |
| n° 3 | Un arrêt par destination, ses boutons à part. Lu dans l'arbre d'accessibilité : la voix n'a pas été écoutée. La barre du score, lue « 80 » sans explication, a été rendue muette ensuite : vérifié par un test automatique seulement |
| n° 4 | « Évaluer », clavier ouvert : le résumé et la première destination arrivent en haut de l'écran |
| n° 5 | « Suivre » et « Suivie » : un interrupteur actif, éteint ou allumé |
| n° 11 | L'app envoyait ses enregistrements à un faux serveur PostHog, sur le Mac. Ailleurs dans l'app, images et appuis arrivent. Dans le simulateur et sur le résultat du quiz du Royaume-Uni : rien, même quand PostHog se relance tout seul parce que ses réglages arrivent tard. L'enregistrement reprend en sortant. Pour un élève qui a refusé la mesure, rien n'est parti, ni pendant ni après |

### Troisième passage, le 27/12 : la PR #458 et les défauts n° 6 à 10

Même simulateur, avec une copie locale du catalogue public et deux comptes de test sur le même
téléphone.

| Défaut | Vu |
|---|---|
| n° 6 | « etats unis » trouve la fiche USA |
| n° 7 | Déconnexion ralentie à six secondes : « Déconnexion… » jusqu'à l'écran d'entrée, depuis une app relancée comme juste après une connexion. Ce second cas montrait un accueil vidé : trouvé pendant cet essai, corrigé, revu |
| n° 8 et 9 | Réseau coupé sur une page jamais ouverte en ligne : « 7 éléments sauvegardés », cinq bourses avec leurs dates, « Hors ligne — données gardées sur ton téléphone » et « Sans réseau, 2 bourses suivies ne peuvent pas s'afficher. ». Réseau revenu : les sept, la date limite la plus proche en tête, les bourses clôturées à la fin |
| n° 10 | « 1er févr. », « Clôture estimée : janv. 2027 », et « RD Congo » dans le refus des Émirats. Le nouveau titre de la demande de notifications n'a été vérifié que par un test automatique |
| n° 13 | « Mes suivis » du premier compte ouvert, réponse du serveur retenue, déconnexion, connexion du second compte : il ne voit que sa bourse. La réponse du premier, arrivée ensuite, n'y change rien |
| n° 14 | Un profil déjà abîmé (« 12 - 14/20 » à la place de la série du bac) : le CV en PDF n'imprime plus de série, et la valeur fausse a disparu de la base à la modification suivante du profil |
| n° 15 | Filtre « Allemand » : sept formations, toutes en Allemagne. Filtre « Espagnol » : aucune, comme dans le catalogue |
| n° 16 | Bilan en PDF d'une élève en Bachelor 3 : plus de ligne « Série du bac » ; toujours ni nationalité ni pays de résidence. **Essai refait plus bas** : son profil portait « S1 », une série absente de la liste de l'app, déjà effacée avant la correction |

### Retouches après relecture, le 27/12

Une relecture du code a trouvé trois manques dans ces corrections. Corrigés, puis revus dans le même
simulateur.

| Défaut | Ce qui manquait | Vu ensuite |
|---|---|---|
| n° 7 | L'attente « Déconnexion… » durait tant que le serveur de connexion ne répondait pas | Serveur de connexion muet pendant vingt secondes : « Déconnexion… », puis l'écran d'entrée trois secondes après l'appel, sans attendre la réponse |
| n° 8 | Première ouverture avec un réseau lent, aucune bourse suivie connue du téléphone : un total, et rien dessous | Une bourse suivie dont la date est passée, que seul le serveur connaît encore : « 1 élément sauvegardé » et deux cartes grises, lues « Chargement… », puis la bourse |
| n° 16 | La série du profil passait dans le bilan tant que l'élève ne touchait pas au niveau | Profil en Bachelor 3 avec la série D : pas de ligne « Série du bac » dans le bilan ; la série reste dans le profil |

### Quatrième passage, le 27/12 : le défaut n° 17

Même simulateur, avec un compte qui n'avait jamais donné son accord à KPB Intelligence.

| Geste, depuis le menu des outils | Vu |
|---|---|
| CV, puis « J'active KPB Intelligence » | Le CV s'ouvre aussitôt ; l'accord est enregistré sur le serveur, avec son heure |
| Lettre de motivation, juste après | Elle s'ouvre sans redemander |
| Simulateur d'entretien, puis « Plus tard » (accord effacé avant) | Retour à l'accueil ; rien n'est enregistré ni envoyé |
| Simulateur d'entretien de nouveau, puis « J'active KPB Intelligence » | La demande revient, l'accord s'enregistre, le simulateur s'ouvre |
| Relecture IA, après avoir relancé l'app | Elle s'ouvre sans redemander |

### Cinquième passage, le 27/12 : le défaut n° 18

Simulateur iPhone 17 (iOS 26.5), un compte sans accord, un faux service d'IA local. L'envoi de
l'accord est coupé à la main, comme si le réseau lâchait au moment du « oui ».

| Geste | Vu |
|---|---|
| ☰ → CV, puis « J'active KPB Intelligence », envoi coupé | Le CV s'ouvre ; le serveur n'a pas l'accord |
| « Améliorer avec l'IA », envoi toujours coupé | « Erreur IA — vérifie ta connexion » ; l'accord a été retenté une fois, rien n'est parti à l'IA |
| Le même bouton, réseau rétabli | L'accord arrive avec l'heure du « oui », puis une seule demande ; le résumé s'affiche, sans reposer la question |
| Relecture IA, accord effacé du serveur avant | La question revient ; après « J'active KPB Intelligence », une seule nouvelle demande, et la relecture s'affiche |

Lettre de motivation et Simulateur d'entretien : vus par les tests automatiques seulement, comme le
délai dépassé et l'app qui se croit encore hors ligne.

### Sixième passage, le 27/12 : le défaut n° 19

Même genre de simulateur et de compte, avec le serveur corrigé.

| Geste, dans le chat KPB Intelligence | Vu |
|---|---|
| Accueil → KPB Intelligence, « J'active KPB Intelligence », puis un message ; envoi de l'accord coupé | « Impossible de joindre KPB Intelligence pour le moment. » ; l'accord a été retenté une fois, rien n'est parti à l'IA |
| Un message, réseau rétabli | L'accord arrive avec l'heure du « oui », puis le message ; la réponse s'affiche |
| Un message, accord effacé du serveur avant | « KPB Intelligence n'a pas encore reçu ton accord. Vérifie ta connexion, ferme complètement l'app, puis rouvre-la et réessaie. » |
| App fermée complètement, puis rouverte, comme la phrase le demande | La question revient ; après « J'active KPB Intelligence », le chat répond |

Les phrases de la conversation introuvable et de la date de naissance absente ont été lues dans la
réponse du serveur, pas à l'écran ; celle de l'accord du parent, dans un test automatique.

## 2. Défauts trouvés : tous réglés

Tous sont **compilés**, sauf le n° 12, un réglage de PostHog, et les phrases du n° 19, qui viennent du
serveur : après l'archive, il faut une 61. Les n° 1 à 10 ont été vus à l'écran ; le
n° 11 vient de la relecture du code ; le n° 12 est apparu en vérifiant la correction du n° 11. Les
n° 13 à 15 sont ceux de la PR #458, le n° 16 vient de la relecture du bilan en PDF, le n° 17 est
apparu pendant l'essai du 27/12/2026, le n° 18 à la relecture de sa correction, et le n° 19 pendant
l'essai du n° 18.

| N° | Défaut | Dans la 59 en vente ? | État |
|---|---|---|---|
| 1 | **PDF du simulateur : « € », « ≥ » et « ≈ » s'imprimaient comme des cases noires barrées** | Oui | **Corrigé** : le PDF utilise Inter, la police de l'app ; « ≥ » et « ≈ », qu'elle n'a pas, sont dits en mots |
| 2 | **« Niveau de anglais »** au lieu de « Niveau d'anglais », à l'écran et dans le PDF | Oui | **Corrigé** |
| 3 | **VoiceOver et TalkBack lisaient tous les résultats du simulateur d'une traite** : un seul arrêt de 3 012 caractères. Venait de #455 | **Non** : serait venu avec la 60 | **Corrigé** : un arrêt par destination, sans le score lu comme un nombre |
| 4 | **« Évaluer » semblait ne rien faire** : les résultats s'affichaient plus bas, hors de l'écran | Oui | **Corrigé** : l'écran va jusqu'aux résultats |
| 5 | **Le bouton « Suivre » était annoncé comme désactivé** par les lecteurs d'écran | Oui | **Corrigé** |
| 6 | La recherche trouve « USA », pas « États-Unis » | Oui | **Corrigé** : un pays se trouve aussi par son nom usuel, avec ou sans accents ; le titre affiché reste « USA » |
| 7 | À la déconnexion, le formulaire « Créons ton profil » apparaît environ une seconde. Juste après une connexion, c'est l'accueil, vidé de son profil, qui restait à l'écran | Oui, d'après le code | **Corrigé** : « Déconnexion… » jusqu'à la fermeture de la session, environ six secondes au plus si le serveur ne répond pas |
| 8 | Hors ligne, « Mes suivis » annonce 8 éléments et en montre 6, sans dates ni explication | Oui | **Corrigé** : les dates s'affichent, et l'app dit combien de bourses manquent. Réseau lent : l'attente se voit |
| 9 | Le tri « Date limite » place les bourses clôturées en premier | Oui | **Corrigé** : elles sont à la fin |
| 10 | Petits textes : « RD Congo » et « République démocratique du Congo » selon l'écran ; « 1 févr. » au lieu de « 1er févr. » ; « Clôture estimée janv. 2027 » sans deux-points ; « On te prévient dès qu'elle ouvre » pour une bourse déjà ouverte | Oui, sauf la clôture estimée (nouvelle) | **Corrigé** : « RD Congo » partout, « 1er févr. », « Clôture estimée : janv. 2027 », « On te prévient au bon moment » |
| 11 | **L'enregistrement d'écran PostHog continuait pendant le choix du pays** : textes masqués, mais endroit des appuis et couleurs visibles. On pouvait parfois en déduire la nationalité choisie, ou le refus. Or l'app, la page web et les notes pour Apple disent ce choix « ni envoyé, ni enregistré » | **Non** : serait venu avec la 60 | **Corrigé** (`lib/app/core/observability/unrecorded_screen.dart`) : l'enregistrement s'arrête dans tout le simulateur, et sur le résultat du quiz des quatre destinations concernées. Si PostHog se relance de lui-même, l'app le recoupe en un dixième de seconde. Reste sur iPhone : trois appuis très rapides au même endroit envoient leur position, comme partout dans l'app |
| 12 | **Bibliothèque PostHog à mettre à jour** : l'app a la 5.32.0, et la 5.36.4 corrige le placement des masques dans les enregistrements d'écran. Vu au simulateur, pas vérifié sur un vrai téléphone | **Oui** : même bibliothèque, mêmes réglages | **Réglé sans build le 26/12/2026** : l'enregistrement d'écran est coupé dans les réglages du projet PostHog, ce qui vaut pour toutes les versions. Ne pas le rallumer avant que l'app installée chez les élèves ait la 5.36.4 |
| 13 | **« Mes suivis » pouvait montrer à un compte les bourses du compte précédent**, sur le même téléphone, quand la réponse du serveur arrivait après la déconnexion (#458) | Oui | **Corrigé** : une réponse d'une session terminée est jetée |
| 14 | **La tranche de notes prenait la place de la série du bac** dans le profil, puis dans le CV (#458) | Oui | **Corrigé** : ce qui n'est pas une série est ignoré, et s'efface du serveur à la modification suivante du profil |
| 15 | **Filtre de langue trop large** : « Anglais » gardait des formations en français, « Espagnol » en gardait en chinois (#458) | Oui | **Corrigé** |
| 16 | **Le bilan en PDF du simulateur imprimait la série du bac** d'un élève déjà en études supérieures, alors que la question ne lui est pas posée | Oui, d'après le code | **Corrigé**, que la série vienne du profil ou de l'écran |
| 17 | **Menu des outils : l'accord donné à KPB Intelligence se perd.** L'élève touche CV, Lettre de motivation, Simulateur d'entretien ou Relecture IA, puis « J'active KPB Intelligence » : il revient à l'accueil, l'outil ne s'ouvre pas, rien n'est enregistré, et la demande revient à chaque essai. Celui qui a déjà donné son accord ailleurs (bulle KPB Intelligence, dossier, « Études en France ») n'est pas concerné | **Oui** : même code | **Corrigé** : l'accord s'enregistre et l'outil s'ouvre. L'app vérifiait que la ligne touchée existait encore, or le menu se ferme avant que la demande s'affiche |
| 18 | **Accord donné à KPB Intelligence, mais pas arrivé au serveur : l'outil redemande en boucle.** Si l'envoi de l'accord échoue (réseau trop lent au moment du « oui »), l'outil s'ouvre quand même. Au moment de générer, le serveur refuse, et l'app renvoyait la même demande sans s'arrêter : 61 en vingt secondes dans un essai automatique, jusqu'à la limite du serveur, puis « Trop de demandes d'affilée. ». CV, Lettre de motivation et Simulateur d'entretien, d'où qu'on les ouvre ; Relecture IA, elle, s'arrêtait sans rien dire | **Oui** : même code | **Corrigé** : l'accord en attente part d'abord, puis la demande, répétée une seule fois. S'il ne part pas, l'app dit de vérifier la connexion, et rien n'est demandé à l'IA |
| 19 | **Chat KPB Intelligence : une phrase en anglais quand le serveur n'a pas l'accord.** L'élève écrit, et la bulle répond « AI processing consent required. ». Trois autres refus étaient en anglais aussi : date de naissance absente, accord du parent absent, conversation introuvable | **Oui** : ces phrases viennent du serveur | **Corrigé** : le serveur les dit en français, avec quoi faire (en anglais pour un profil en anglais). La 59 les affichera aussi, dès le déploiement (checklist 60, §1). Et dans la 60, un accord en attente part avant le message, comme dans les outils |

## 3. Nouveautés de la 60 — à vérifier sur téléphone

| # | À vérifier | Attendu | iPhone | Android |
|---|---|---|---|---|
| Nouveau-1 | **Mise à jour par-dessus la 59** : installer la 59, se connecter, suivre une bourse, puis installer la 60 | On reste connecté ; bourses suivies, dossier et réglages sont là | ☐ | ☐ |
| Nouveau-2 | **Quiz États-Unis** (Pays → États-Unis → quiz) : répondre, choisir Sénégal, puis Ghana | Sénégal : « États-Unis : visa étudiant refusé », sans « éligible » ; Ghana : le verdict normal, et la ligne « Nationalité choisie : Ghana » | ☐ | ☐ |
| Nouveau-3 | **Quiz Canada**, avec un profil qui vit au Niger, puis « Choisir un autre pays » → Ouganda | Niger : verdict normal ; Ouganda : refus, avec la fin annoncée au 25/02/2027 | ☐ | ☐ |
| Nouveau-4 | **Page officielle** depuis un refus | Elle s'ouvre dans le navigateur : bon pays, bonne langue | ☐ | ☐ |
| Nouveau-5 | **« Parler à un conseiller »** depuis un refus | WhatsApp s'ouvre sur la ligne KPB ; le message nomme la destination, **jamais** la nationalité | ☐ | ☐ |
| Nouveau-6 | **Simulateur** : « Évaluer » sans nationalité, puis avec | Les résultats arrivent à l'écran. Sans : « Nationalité à vérifier » pour les destinations concernées ; avec : les refus en tête, le compte juste | ☐ | ☐ |
| Nouveau-7 | **PDF du simulateur** : le partager, l'ouvrir dans une autre app | Mêmes verdicts, ni nationalité ni pays écrits ; les montants en euros se lisent | ☐ | ☐ |
| Nouveau-8 | **Ton choix reste sur ton téléphone** : fermer l'app, la rouvrir, revenir au simulateur | La nationalité est vide | ☐ | ☐ |
| Nouveau-9 | **« Mes suivis »** avec une bourse dont l'ouverture estimée est passée | « Clôture estimée : … » ou « Date à confirmer », jamais « Ouverture estimée » avec un mois passé | ☐ | ☐ |
| Nouveau-10 | **Coupure de réseau de plusieurs minutes**, app ouverte puis en arrière-plan, compte connecté | On reste connecté, sans message d'erreur en boucle ; les données reviennent au retour du réseau | ☐ | ☐ |
| Nouveau-11 | **Connexion Google, réseau coupé juste après le choix du compte** | « Connexion Google impossible. Réessaie. » ; un second essai, réseau revenu, aboutit | ☐ | ☐ |
| Nouveau-12 | **Prénom avec un emoji** (profil) | L'accueil, le profil et le dossier s'affichent normalement | ☐ | ☐ |
| Nouveau-13 | **Enregistrement d'écran** (n° 11 et 12) : dans PostHog, réglages du projet, vérifier que « Record user sessions » est toujours éteint. S'il a été rallumé : « Analyse d'usage » allumée, faire le quiz jusqu'au refus, puis le simulateur avec une nationalité, puis ouvrir la session dans PostHog | Éteint : rien d'autre à essayer. Rallumé : rien n'y montre la liste des pays, le résultat du quiz ni le simulateur | ☐ | ☐ |
| Nouveau-14 | **« Mes suivis » hors ligne** : ouvrir l'app en ligne, couper le réseau, puis ouvrir « Mes suivis » | « Hors ligne — données gardées sur ton téléphone » ; les bourses avec leurs dates ; s'il en manque, une phrase dit combien. Tri « Date limite » : les clôturées à la fin | ☐ | ☐ |
| Nouveau-15 | **Recherche** depuis l'accueil : « États-Unis », puis « etats unis » | La fiche « USA » sort dans les deux cas | ☐ | ☐ |
| Nouveau-16 | **Déconnexion en vraie 3G**, juste après s'être connecté, puis après avoir relancé l'app | « Déconnexion… » moins de dix secondes, puis l'écran d'entrée ; jamais « Créons ton profil » ni un accueil sans prénom | ☐ | ☐ |
| Nouveau-17 | **Filtre de langue** : Universités → Filtres → Langue → « Anglais », puis « Allemand » | Seulement des formations dans cette langue, au moins en partie | ☐ | ☐ |
| Nouveau-18 | **CV et bilan du simulateur en PDF**, avec un profil à partir de la deuxième année | Aucune série du bac fausse dans le CV ; pas de ligne « Série du bac » dans le bilan | ☐ | ☐ |
| Nouveau-19 | **Menu des outils, avec un compte qui n'a jamais donné son accord à KPB Intelligence** : ☰ → CV → « J'active KPB Intelligence » ; revenir, puis ☰ → Lettre de motivation | Le CV s'ouvre dès l'accord ; la lettre s'ouvre sans redemander | ☐ | ☐ |
| Nouveau-20 | **Accord donné sans réseau**, avec un compte qui n'a jamais donné son accord : ☰ → CV ; passer en mode avion, puis « J'active KPB Intelligence » ; « Améliorer avec l'IA » ; couper le mode avion, et de nouveau « Améliorer avec l'IA » ; enfin, un message dans le chat KPB Intelligence | Un message de connexion, une fois, et l'écran reste utilisable ; puis le résumé, et la réponse du chat, sans que la question revienne | ☐ | ☐ |
| Nouveau-21 | **Cours** : ☰ → Cours → Chinois · HSK → HSK 1 → un module, puis revenir | Les matières, puis les cours, puis les modules, puis la vidéo du module choisi ; au retour, l'avancement est à jour et « Reprendre » mène à la bonne leçon | ☐ | ☐ |
| Nouveau-22 | **« Noter l'application »** (Profil → Accès rapide, et profil invité) | La fiche de KPB s'ouvre dans l'App Store ou Google Play, prête à noter | ☐ | ☐ |

## 4. Ce qui marchait dans la 59 et doit encore marcher

| # | À vérifier | Attendu | iPhone | Android |
|---|---|---|---|---|
| Socle-1 | **Démarrage à froid en vraie 3G** (Android 360 dp, 2 Go) | Écran de démarrage, puis l'accueil ; pas d'écran blanc, aucun faux bandeau « connexion au serveur impossible ». Noter la durée | ☐ | ☐ |
| Socle-2 | **Écran d'entrée**, iPhone SE et 360 dp, à 1.0 puis 1.5 | Les trois actions visibles sans défiler ; Confidentialité et Conditions atteignables | ☐ | ☐ |
| Socle-3 | **Invité en première visite** : « Explorer sans compte », puis le menu des outils, puis « Suivre » | Le menu s'ouvre au premier appui ; « Suivre » propose « Créer mon compte gratuit », jamais « Erreur de connexion » | ☐ | ☐ |
| Socle-4 | **Connexion Google** en vraie 3G, sur un compte existant et une installation neuve | Le compte existant revient (profil, bourses, dossiers) ; aucun second compte | ☐ | ☐ |
| Socle-5 | **Code reçu par e-mail**, réseau coupé juste après la saisie | Un message de réseau, jamais « Code invalide » ; au retour du réseau, la connexion aboutit | ☐ | ☐ |
| Socle-6 | **« Suivre » puis retour** depuis une fiche bourse | « Suivie » ; pas d'écran noir ; la bourse est dans « Mes suivis » | ☐ | ☐ |
| Socle-7 | **« Être accompagné »** depuis une fiche bourse | Le parcours va jusqu'à l'envoi ; « Voir » ouvre le dossier créé | ☐ | ☐ |
| Socle-8 | **Dossier** : écrire au conseiller | Pas de champ de saisie ; WhatsApp s'ouvre avec la référence du dossier | ☐ | ☐ |
| Socle-9 | **KPB Intelligence** en vraie 3G | La réponse arrive ; noter la durée. Invité : l'écran qui propose de créer un compte | ☐ | ☐ |
| Socle-10 | **Cours** : HSK 1 (gratuit), puis un cours réservé | La vidéo se lit, le quiz a du son, la reprise revient à la bonne leçon ; cours réservé : une explication, puis « En parler à un conseiller », aucun prix | ☐ | ☐ |
| Socle-11 | **Verrou biométrique** (Profil → Biométrie) | L'empreinte ou le visage déverrouille ; une annulation laisse réessayer, personne n'est enfermé | ☐ | ☐ |
| Socle-12 | **Déconnexion, puis un autre compte** : ouvrir « Mes suivis », se déconnecter aussitôt, se connecter avec le second compte, rouvrir « Mes suivis » | Rien du premier compte n'apparaît | ☐ | ☐ |
| Socle-13 | **Taille de texte 1.5** : accueil, liste et fiche des bourses, « Mes suivis », quiz et simulateur | Aucun texte coupé, aucun bouton hors de l'écran | ☐ | ☐ |
| HorsLigne-1 | **Démarrage en mode avion**, compte déjà synchronisé, puis retour du réseau | L'accueil s'affiche, avec le bandeau hors ligne ; tout revient sans relancer l'app | ☐ | ☐ |
| HorsLigne-2 | **Bourses hors ligne** | « Hors ligne — données du … » ; une fiche déjà vue s'ouvre | ☐ | ☐ |
| HorsLigne-3 | **« Suivre » hors ligne** | « Suivie » ; au retour du réseau, la bourse est suivie avec son alerte d'ouverture | ☐ | ☐ |
| Push-1 | **Autorisation** au premier « Suivre » | L'explication, puis la demande du téléphone ; jamais au démarrage | ☐ | ☐ |
| Push-2 | **Réception réelle**, app fermée | La notification arrive. **Sur iPhone, elle n'arrivera pas tant que la clé d'Apple (APNs) n'est pas posée dans Firebase** : le noter, ce n'est pas un défaut de la build | ☐ | ☐ |
| Push-3 | **Appui sur la notification**, app fermée puis en arrière-plan | La fiche concernée s'ouvre, pas l'accueil. Sur iPhone, même réserve que Push-2 | ☐ | ☐ |
| Push-4 | **Déconnexion** | Plus aucune notification sur ce téléphone pour ce compte | ☐ | ☐ |
| Lecteur-1 | **VoiceOver et TalkBack écoutés** : écran d'entrée, menu des outils, fiche bourse, « Suivre » | Chaque bouton est lu avec son nom, et comme utilisable | ☐ | ☐ |
| Lecteur-2 | **VoiceOver et TalkBack écoutés** : quiz et résultats du simulateur | Un arrêt par destination ; le refus et la page officielle sont lus | ☐ | ☐ |

## 5. Contrôles des boutiques

| # | À vérifier | Attendu | iPhone | Android |
|---|---|---|---|---|
| Boutique-1 | **C'est la build soumise** | TestFlight : **2.3.2 (60)** ; Android : `adb shell dumpsys package com.karatou.android \| grep versionCode` → 60 | ☐ | ☐ |
| Boutique-2 | **Aucune permission nouvelle** | Seule demande du téléphone : les notifications, au premier « Suivre » | ☐ | ☐ |
| Boutique-3 | **Les notes de revue disent la vérité** | Relire le pack 60 §3 point par point contre ce qu'on a vu | ☐ | ☐ |
| Boutique-4 | **Compte de démonstration** | Il se connecte avec le code fixe ; « Cours » lui montre tous les cours ouverts | ☐ | ☐ |
| Boutique-5 | **Politique de confidentialité dans l'app** | Elle dit que la nationalité et le pays choisis dans le quiz et le simulateur ne sont ni envoyés, ni enregistrés | ☐ | ☐ |

## 6. Ce que le simulateur n'a pas pu montrer

- Les notifications, la vraie 3G, la lecture à voix haute, la connexion Google et son message
  d'échec (couvert par un test automatique seulement).
- L'onglet Universités : seuls la liste et le filtre de langue ont été essayés.
- Android : aucun essai n'y a été fait.
- Le PDF ouvert dans une autre app : la feuille de partage s'ouvre, l'essai s'est arrêté là.
- Les enregistrements tels que PostHog les montre : seul un faux serveur les a reçus, pour voir ce
  qui part du téléphone. Ils sont coupés depuis le 26/12/2026.

## Signature

| Appareil | Système | Build | Réseau | Testeur | Date | Verdict |
|---|---|---|---|---|---|---|
|  |  |  |  |  |  |  |
|  |  |  |  |  |  |  |
