# Build 60 — pack de soumission : les textes à coller

> **À quoi sert ce fichier.** Les textes de la `2.3.2 (60)` pour l'App Store et Google Play, et ce
> qui change par rapport à la 59, qui est en vente. Le pack `docs/release-57-store-pack.md`
> **reste la référence** pour tout ce que ce fichier ne remplace pas : déclarations Play Data
> Safety et Apple App Privacy (§4), tableau des drapeaux (§5), critères des paliers (§6.2). Les
> packs 58 et 59 sont remplacés par celui-ci. L'ordre des opérations est dans
> `docs/mise-a-jour-60-checklist.md` ; la recette dans `docs/device-qa-build60.md`.
>
> **Rien de ce qui suit ne s'envoie sans le feu vert explicite du propriétaire.**

---

## 1. Ce que la 60 ajoute à la 59

Écart entre l'archive de la 59 (`8912c535`) et `main` au 26/12/2026 (`7d2638be`) : quatorze PR,
**aucun fichier natif** (`ios/`, `android/`), aucun actif, aucune dépendance. S'y ajoutent les deux PR
de la 60 : la préparation (#459) et la finition (#460), qui n'en touchent pas non plus.

| PR | Ce que ça change pour l'élève | Où |
|---|---|---|
| #449 | **Quiz des fiches pays** : États-Unis, Royaume-Uni, Canada, Émirats arabes unis. Avant le verdict, l'app compare la nationalité (ou le pays de résidence pour le Canada) à la liste des refus annoncés ; plus de « éligible » quand le visa serait refusé d'avance | App + serveur |
| #455 | **Simulateur d'éligibilité et son PDF** : même contrôle, destination par destination | App |
| #452 | **« Mes suivis »** : plus d'« Ouverture estimée » avec un mois déjà passé | App |
| #447 | **Connexion** : la session survit aux coupures de réseau ; un message si la connexion Google n'aboutit pas ; prénoms avec emoji | App + serveur |
| #448, #451, #453, #457 | Textes des fiches pays et des bourses (Hongrie, Royaume-Uni, onze pays, ALU, AUC, Ashesi, puis Canada et Émirats) | Serveur : **déjà en ligne pour la 59**, à ne pas annoncer comme une nouveauté. #448 corrige aussi le catalogue de secours compilé |
| #446, #450, #454, #456 | Suivi des demandes, rappels d'échéance | Serveur et administration : **rien dans l'app** |
| #441, #442 | Documents de la 59 | Aucun |
| #459, préparation de la 60 | **Six corrections** (`docs/device-qa-build60.md`, §2) : montants en euros lisibles dans le PDF du simulateur, « Niveau d'anglais », résultats à l'écran dès « Évaluer », « Suivre » et résultats bien annoncés par VoiceOver et TalkBack, enregistrement d'écran arrêté pendant le choix du pays | App |
| #460, finition de la 60 (avec #458) | **Dix corrections** (même fiche, n° 6 à 10 et n° 13 à 17) : « États-Unis » trouve la fiche USA ; « Mes suivis » garde ses dates hors ligne et range les bourses clôturées à la fin ; « Déconnexion… » à la place d'un écran vidé ; bourses suivies jamais mélangées entre deux comptes ; filtre de langue juste ; plus de fausse série du bac dans le CV et le bilan ; l'accord donné à KPB Intelligence depuis le menu des outils est gardé, et l'outil s'ouvre ; petits textes | App |

Si autre chose entre avant l'archive (checklist 60, §0.1 : le défaut n° 18 des outils d'IA, la vidéo
en tête des fiches bourses de la #428), le nommer ici et relire le §2.

---

## 2. Notes de version

Tout a été vu à l'écran, au simulateur iPhone, le 26/12/2026 (`docs/device-qa-build60.md`), sauf le
message de l'échec Google, couvert par un test automatique seulement. À VALIDER (propriétaire).
Les dix corrections de la finition n'y sont pas annoncées : de petits défauts, sans fonction nouvelle.

L'app est en français seulement : les notes anglaises décrivent les écrans sans citer de libellé
anglais, qui n'existe pas à l'écran. Le nom du bouton du simulateur y reste donc en français.

**App Store — FR**
```
Nouveautés :
• Visa étudiant : le quiz des fiches pays et le simulateur d'éligibilité vérifient maintenant si ta nationalité ou ton pays de résidence est concerné par un refus de visa annoncé (États-Unis, Royaume-Uni, Canada, Émirats arabes unis). Plus de « Éligible » quand ta demande serait refusée d'avance, et un lien vers la page officielle.
• Ton choix reste sur ton téléphone. Le PDF du simulateur n'écrit ni ta nationalité, ni ton pays de résidence.
• Mes suivis : quand l'ouverture estimée d'une bourse est passée, l'app affiche sa clôture estimée ou « Date à confirmer ».
• Connexion : tu restes connecté quand le réseau coupe, et l'app te le dit si la connexion avec Google n'a pas abouti.
• Simulateur : les montants en euros se lisent dans le PDF, et les résultats s'affichent dès que tu touches « Évaluer mon éligibilité ».
```

**App Store — EN**
```
What's new:
• Student visa: the quiz on country pages and the eligibility simulator now check whether your nationality or country of residence is affected by an announced visa refusal (United States, United Kingdom, Canada, United Arab Emirates). No more "eligible" result when your application would be refused from the start, plus a link to the official page.
• Your choice stays on your phone. The simulator's PDF shows neither your nationality nor your country of residence.
• Followed scholarships: once an estimated opening has passed, the app shows the estimated closing date or "date to be confirmed".
• Sign-in: you stay signed in when the network drops, and the app tells you when Google sign-in did not go through.
• Simulator: euro amounts are readable in the PDF, and results show as soon as you tap "Évaluer mon éligibilité".
```

**Google Play — FR (500 caractères au plus)**
```
• Visa étudiant : le quiz des fiches pays et le simulateur vérifient si ta nationalité ou ton pays de résidence est concerné par un refus annoncé (États-Unis, Royaume-Uni, Canada, Émirats arabes unis). Ton choix reste sur ton téléphone.
• Mes suivis : ouverture estimée passée ? L'app affiche la clôture estimée ou « Date à confirmer ».
• Connexion : tu restes connecté quand le réseau coupe, et l'app te le dit si Google n'a pas abouti.
• Simulateur : montants en euros lisibles dans le PDF.
```
Décompte : **492 caractères**.

**Google Play — EN (500 caractères au plus)**
```
• Student visa: the country quiz and the simulator check whether your nationality or country of residence is affected by an announced refusal (US, UK, Canada, UAE). Your choice stays on your phone.
• Followed scholarships: estimated opening passed? The app shows the estimated closing date or "date to be confirmed".
• Sign-in: you stay signed in when the network drops, and the app tells you if Google sign-in failed.
• Simulator: euro amounts readable in the PDF.
```
Décompte : **465 caractères**.

Ne pas annoncer la lecture des résultats par VoiceOver et TalkBack (n° 3) ni l'enregistrement
d'écran (n° 11) : ces deux défauts n'ont jamais été sur une version en vente.

Ne pas écrire « ☰ » dans App Store Connect : le caractère a été refusé pour la 59 (dire « menu
principal »).

---

## 3. « Notes for Review » Apple — le texte COMPLET (guideline 2.3.1)

À coller **seul**, en anglais. La base est le texte **réellement envoyé** pour la 59 le
11/12/2026, et accepté par Apple : 3 849 caractères, avec le paragraphe « COURSES ». Ce n'est pas
celui du pack 59 §3, écrit avant l'ouverture des cours. Ce qui change :

- **NEW IN THIS VERSION** : le contrôle des refus de visa étudiant et ce que devient le choix de
  l'élève (reste sur l'appareil, ni gardé, ni envoyé, ni écrit dans le PDF) ;
- **SIGN-IN** : la phrase sur le code du compte de démonstration, plus claire ;
- **REMOTELY ACTIVATED FEATURES** : `features.newScholarshipAlerts` et `features.dailyContent`
  ajoutés (servis depuis #438, fermés, jamais déclarés jusqu'ici), ainsi que l'avis de l'accueil ;
- quelques mots retirés ailleurs pour garder la marge, sans changer le sens.

<!-- notes-for-review: chars=3946 bytes=3947 reserve=0 -->

```
SIGN-IN
This app has no password: sign-in is Google OAuth or a one-time code sent by email. Demo account: appreview@kpbeducation.com; its code is the fixed review code given in the Sign-in fields above. Most of the app works without an account ("Explorer sans compte" on the welcome screen); an account is needed for the Scholarships tab, to follow a scholarship and to open a case.

LANGUAGE
The interface is French only in this version; the English store listing is a translation.

COURSES (flag courses, ON at review time)
Video lessons with quizzes: Chinese HSK, English, CSCA. HSK 1 and English 1-2 are free with an account. The other courses are reserved for students our team guides for the Chinese Government (CSC) scholarship; the team grants access free of charge. Access is never sold on its own; a reserved course only offers to contact a counsellor. The demo account has access to every course.

NO IN-APP PURCHASE
There is no in-app purchase, subscription or checkout in the app or the backend, and no card details are requested. Paid KPB guidance packages are human services; no price is shown in the app: the button opens WhatsApp to ask a counsellor, and payment is arranged outside the app. "Pass Karatou" is a "coming soon" screen with no price; its free waiting-list button records only the account id, a timestamp and the consent notice shown.

AI FEATURES
Six features call a third-party LLM (OpenRouter and Groq, United States): the assistant "KPB Intelligence", the orientation questionnaire and four writing tools. All six sit behind an explicit, timestamped in-app AI consent enforced server-side; a declared minor also needs a guardian's recorded consent. Answers are indicative. The app never adds the student's name to a prompt. Prompts are not used for provider training.

USER-GENERATED CONTENT
None reachable at review time: a student writes only to the KPB advisor of their own case, which a parent reads only if the student shares it. The community below is declared in the age rating and privacy answers.

AGE
Accounts require 16+. Under 18, a guardian's name, contact and consent are required before the profile can be completed.

NEW IN THIS VERSION
The country-page quiz and the eligibility simulator now check announced student-visa refusals (USA, UK, Canada, UAE). The nationality or country of residence picked there serves only this result: it stays on the device and is never stored, sent or written in the simulator's PDF. The result links to the official government page and warns that the list may be incomplete. Also: clearer estimated dates in "Mes suivis"; sessions survive network drops.

REMOTELY ACTIVATED FEATURES (guideline 2.3.1)
Switched from our server (api.kpbeducation.cloud/api/config/app). The "Études en France" space is open (flag eefSpace). OFF at review time: features.scholarshipMatch, a scholarship eligibility test showing up to 10 scholarships; features.onboardingV2, a shorter sign-up flow; features.eefHelpBubble and features.eefPrivateSchools, WhatsApp help inside the space; features.referralOnboardingCode and features.referralLeaderboard, a referral-code step and a referral contest for ambassadors registered by our team (organiser KPB Global L.L.C-FZ, rules linked, Apple not a sponsor); features.community, a moderated student Q&A (filter, report, block, rules, no private messages); features.assistBridge, features.newScholarshipAlerts and features.dailyContent, three optional notification types; features.caseMessaging, a student's messages to the KPB team inside their own case. None adds a permission, SDK or host on iOS. Also remote: an "update available" banner and a notice on Home.

NOT AFFILIATED WITH ANY GOVERNMENT. KPB Education is a private guidance service, not affiliated with Campus France or any French administration, and does not process applications. The demo account is a test account: its declarations are excluded from our advisors' call lists.
```

**Décompte** : **3 946 caractères** (3 947 octets en UTF-8), soit **54 caractères sous la limite** de
4 000. `test/release/mise_a_jour_60_checklist_test.dart` refait ce calcul et exige au moins 50
caractères de marge : une phrase ajoutée oblige à en raccourcir une autre.

**À vérifier le jour même, avant de coller** :
1. le compte de démonstration se connecte avec le code fixe, et « Cours » lui montre tous les
   cours ouverts ;
2. `courses` et `eefSpace` valent `true` ; les onze clés dites « OFF » valent `false` (checklist
   60, étape 2). Une clé ouverte pendant la revue rend le texte faux : le réécrire et le recompter
   avant de soumettre ;
3. la version est toujours en français seulement ;
4. « it stays on the device and is never stored, sent… » : l'enregistrement d'écran est toujours
   éteint dans les réglages du projet PostHog, comme depuis le 26/12/2026 (Nouveau-13 de la recette).
   S'il a été rallumé : l'app l'arrête pendant ce choix, mais cela n'a été vu qu'au simulateur. Jouer
   alors l'essai sur un vrai téléphone, ou l'éteindre à nouveau.

**Jamais ouvrir sans l'avoir déclaré** : `publicImpactStats` (une page de statistiques dans
« Outils ») et `successLab` (un atelier de préparation dans l'onglet Bourses) existent dans l'app,
sont fermés, et ne figurent pas dans ces notes. Ils n'étaient pas non plus dans celles de la 59.

---

## 4. Déclarations de confidentialité

**Inchangées** : pack 57 §4. La nationalité et le pays de résidence choisis dans le quiz ou le
simulateur restent sur le téléphone : aucun code ne les enregistre, ne les envoie ni ne les passe à
la mesure d'audience, et l'enregistrement d'écran PostHog s'arrête pendant ce choix. Il n'y a donc
rien de plus à déclarer comme donnée collectée. La politique de confidentialité le dit dans l'app et
sur le web (`web/public/confidentialite.html`, en ligne depuis le 26/12/2026). Aucun SDK, aucun
hôte, aucune permission nouvelle.

**Réglé le 26/12/2026** : l'enregistrement d'écran est coupé dans PostHog, pour toutes les versions
(`docs/device-qa-build60.md`, §2, n° 12). La mesure d'audience, elle, continue : les déclarations
restent celles du pack 57.

Classification par âge : « réseaux sociaux » reste à « non » (communauté fermée). À revoir avant
d'ouvrir `community`.

---

## 5. Drapeaux à la soumission

| Valeur | Clés |
|---|---|
| `true` | `courses`, `eefSpace`, `eefTeaser`, `followPushPrimer`, `followOpeningAlert`, les blocs de l'accueil (`home…`) |
| `false` | `scholarshipMatch`, `onboardingV2`, `eefHelpBubble`, `eefPrivateSchools`, `referralOnboardingCode`, `referralLeaderboard`, `community`, `assistBridge`, `newScholarshipAlerts`, `dailyContent`, `caseMessaging`, plus `referralInstallReferrer`, `publicImpactStats`, `successLab` et `eef` |

**Le concours des ambassadeurs** (25/01 → 07/02/2027) ouvre `referralOnboardingCode` et
`referralLeaderboard`. Deux façons de faire, à décider : la revue de la 60 est finie avant le
25/01/2027, ou les notes ci-dessus sont réécrites (« ON at review time », règlement en ligne,
organisateur, Apple non sponsor) et recomptées avant de soumettre.

---

## 6. Ce que ce pack ne tranche pas

| Point | Qui | Où |
|---|---|---|
| Les notes de version (§2) | À VALIDER (propriétaire), **avant la soumission** | §2 |
| Le défaut n° 18 (outils d'IA qui redemandent en boucle quand l'accord n'a pas pu partir) : corrigé dans la 60, ou laissé à une 61 | À VALIDER (propriétaire), **avant l'archive** | checklist 60, §0.1 |
| Google Play : 100 % d'emblée comme la 59, ou par paliers | À VALIDER (propriétaire), **avant la soumission** | checklist 60, §8 |
| Tout ce que seul un vrai téléphone prouve (notifications, vraie 3G, VoiceOver écouté, connexion Google) | Pas encore joué | `docs/device-qa-build60.md` |
