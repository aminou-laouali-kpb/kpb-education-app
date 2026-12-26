# Fiche de recette — build 60

> **Pour qui.** Le propriétaire, ou un testeur désigné, avec la **build soumise** `2.3.2 (60)`
> installée depuis TestFlight et Play Internal, **en release**, contre la production.
>
> **Ce qu'il y a dedans.** §1 : ce qui a déjà été vu au simulateur. §2 : les douze défauts trouvés,
> six corrigés et six à trancher avant l'archive. §3 : les nouveautés à vérifier sur un vrai
> téléphone. §4 : ce qui marchait dans la 59 et doit encore marcher. §5 : les contrôles des
> boutiques.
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

## 1. Vu au simulateur le 26/12/2026

iPhone 17e simulé, iOS 26.5, construit en mode développement, contre un serveur local réglé comme la
production (mêmes drapeaux, mêmes quatre listes de visa). **Ce n'est pas la build des boutiques, et
ce n'est pas une preuve sur téléphone.**

### Premier passage : le code de `main`

| Quoi | Résultat |
|---|---|
| **Quiz des fiches pays** | États-Unis : Sénégal refusé, Ghana accepté. Royaume-Uni : Cameroun refusé, Niger accepté, la page officielle gov.uk s'ouvre. Canada : qui vit en Ouganda refusé, « Fin annoncée de la mesure : 25/02/2027 ». Émirats : RD Congo refusé. Maroc : aucune question sur la nationalité |
| **Simulateur d'éligibilité** | Sans nationalité : États-Unis, Royaume-Uni et Émirats « à vérifier », jamais « Éligible ». Nationalité sénégalaise : États-Unis refusés. Vit en Ouganda : États-Unis et Canada refusés. La nationalité est vide à la réouverture, rien n'en reste sur l'appareil |
| **PDF du simulateur** | Mêmes verdicts qu'à l'écran ; ni nationalité ni pays écrits |
| **« Mes suivis »** | Dates ouvertes, estimées, passées et « Date à confirmer » justes, identiques à l'onglet Bourses ; tri par date limite ; « Ne plus suivre » puis « Annuler » |
| **Réseau coupé 92 secondes**, session expirée pendant la coupure | L'élève reste connecté ; au retour, tout revient seul en 2 secondes |
| **Installation neuve** | Visite guidée, « Explorer sans compte », connexion par code reçu par e-mail, déconnexion |
| **Autres écrans** | Accueil, Dossiers, Outils KPB, Cours, « Études en France » |

### Second passage : les six corrections du §2

| Défaut | Vu |
|---|---|
| n° 1 et 2 | PDF partagé depuis le simulateur : « 900 € / mois », « Budget suffisant (900 € pour 900 €/mois recommandés). », « Niveau d'anglais intermédiaire ». Toujours ni nationalité ni pays de résidence |
| n° 3 | Un arrêt par destination, ses boutons à part. Lu dans l'arbre d'accessibilité : la voix n'a pas été écoutée. La barre du score, lue « 80 » sans explication, a été rendue muette ensuite : vérifié par un test automatique seulement |
| n° 4 | « Évaluer », clavier ouvert : le résumé et la première destination arrivent en haut de l'écran |
| n° 5 | « Suivre » et « Suivie » : un interrupteur actif, éteint ou allumé |
| n° 11 | L'app envoyait ses enregistrements à un faux serveur PostHog, sur le Mac. Ailleurs dans l'app, images et appuis arrivent. Dans le simulateur et sur le résultat du quiz du Royaume-Uni : rien, même quand PostHog se relance tout seul parce que ses réglages arrivent tard. L'enregistrement reprend en sortant. Pour un élève qui a refusé la mesure, rien n'est parti, ni pendant ni après |

## 2. Défauts trouvés : six corrigés, six à trancher AVANT l'archive

Tous sont **compilés** : après l'archive, il faut une 61. Les n° 1 à 10 ont été vus à l'écran ; le
n° 11 vient de la relecture du code ; le n° 12 est apparu en vérifiant la correction du n° 11.

| N° | Défaut | Dans la 59 en vente ? | État |
|---|---|---|---|
| 1 | **PDF du simulateur : « € », « ≥ » et « ≈ » s'imprimaient comme des cases noires barrées** | Oui | **Corrigé** : le PDF utilise Inter, la police de l'app ; « ≥ » et « ≈ », qu'elle n'a pas, sont dits en mots |
| 2 | **« Niveau de anglais »** au lieu de « Niveau d'anglais », à l'écran et dans le PDF | Oui | **Corrigé** |
| 3 | **VoiceOver et TalkBack lisaient tous les résultats du simulateur d'une traite** : un seul arrêt de 3 012 caractères. Venait de #455 | **Non** : serait venu avec la 60 | **Corrigé** : un arrêt par destination, sans le score lu comme un nombre |
| 4 | **« Évaluer » semblait ne rien faire** : les résultats s'affichaient plus bas, hors de l'écran | Oui | **Corrigé** : l'écran va jusqu'aux résultats |
| 5 | **Le bouton « Suivre » était annoncé comme désactivé** par les lecteurs d'écran | Oui | **Corrigé** |
| 6 | La recherche trouve « USA », pas « États-Unis » | Oui | À décider |
| 7 | À la déconnexion, le formulaire « Créons ton profil » apparaît environ une seconde | Pas vérifié | À décider |
| 8 | Hors ligne, « Mes suivis » annonce 8 éléments et en montre 6, sans dates ni explication | Oui | À décider |
| 9 | Le tri « Date limite » place les bourses clôturées en premier | Oui | À décider |
| 10 | Petits textes : « RD Congo » et « République démocratique du Congo » selon l'écran ; « 1 févr. » au lieu de « 1er févr. » ; « Clôture estimée janv. 2027 » sans deux-points ; « On te prévient dès qu'elle ouvre » pour une bourse déjà ouverte | Oui, sauf la clôture estimée (nouvelle) | À décider |
| 11 | **L'enregistrement d'écran PostHog continuait pendant le choix du pays** : textes masqués, mais endroit des appuis et couleurs visibles. On pouvait parfois en déduire la nationalité choisie, ou le refus. Or l'app, la page web et les notes pour Apple disent ce choix « ni envoyé, ni enregistré » | **Non** : serait venu avec la 60 | **Corrigé** (`lib/app/core/observability/unrecorded_screen.dart`) : l'enregistrement s'arrête dans tout le simulateur, et sur le résultat du quiz des quatre destinations concernées. Si PostHog se relance de lui-même, l'app le recoupe en un dixième de seconde. Reste sur iPhone : trois appuis très rapides au même endroit envoient leur position, comme partout dans l'app |
| 12 | **Bibliothèque PostHog à mettre à jour** : l'app a la 5.32.0, et la 5.36.4 corrige le placement des masques dans les enregistrements d'écran. Vu au simulateur, pas vérifié sur un vrai téléphone | **Oui** : même bibliothèque, mêmes réglages | **À décider, en premier.** Sans build : couper l'enregistrement dans les réglages du projet PostHog, ce qui vaut pour toutes les versions. Avec une build : mettre à jour la bibliothèque, un changement natif à réessayer en entier |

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
| Nouveau-9 | **« Mes suivis »** avec une bourse dont l'ouverture estimée est passée | « Clôture estimée … » ou « Date à confirmer », jamais « Ouverture estimée » avec un mois passé | ☐ | ☐ |
| Nouveau-10 | **Coupure de réseau de plusieurs minutes**, app ouverte puis en arrière-plan, compte connecté | On reste connecté, sans message d'erreur en boucle ; les données reviennent au retour du réseau | ☐ | ☐ |
| Nouveau-11 | **Connexion Google, réseau coupé juste après le choix du compte** | « Connexion Google impossible. Réessaie. » ; un second essai, réseau revenu, aboutit | ☐ | ☐ |
| Nouveau-12 | **Prénom avec un emoji** (profil) | L'accueil, le profil et le dossier s'affichent normalement | ☐ | ☐ |
| Nouveau-13 | **Enregistrement d'écran** (n° 11) : « Analyse d'usage » allumée, faire le quiz jusqu'au refus, puis le simulateur avec une nationalité, puis ouvrir la session dans PostHog. Sans objet si l'enregistrement y est coupé (n° 12) | Rien n'y montre la liste des pays, le résultat du quiz ni le simulateur | ☐ | ☐ |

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
| Socle-10 | **Cours** : HSK 1 (gratuit), puis un cours réservé | La vidéo se lit, le quiz a du son, la reprise revient à la bonne leçon ; cours réservé : « En parler à un conseiller », aucun prix | ☐ | ☐ |
| Socle-11 | **Verrou biométrique** (Profil → Biométrie) | L'empreinte ou le visage déverrouille ; une annulation laisse réessayer, personne n'est enfermé | ☐ | ☐ |
| Socle-12 | **Déconnexion, puis un autre compte** | Rien du premier compte n'apparaît | ☐ | ☐ |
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
- L'onglet Universités : la base d'essai n'en contenait aucune.
- Android : aucun essai n'y a été fait.
- Le PDF ouvert dans une autre app : la feuille de partage s'ouvre, l'essai s'est arrêté là.
- Les enregistrements tels que PostHog les montre : seul un faux serveur les a reçus, pour voir ce
  qui part du téléphone.

## Signature

| Appareil | Système | Build | Réseau | Testeur | Date | Verdict |
|---|---|---|---|---|---|---|
|  |  |  |  |  |  |  |
|  |  |  |  |  |  |  |
