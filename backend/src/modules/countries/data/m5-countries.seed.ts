import type { CountryQuizDefinition, QuizQuestion } from '../country-quiz.types';

export interface M5CountrySeed {
  id: string;
  code: string;
  flagEmoji: string;
  displayOrder: number;
  nameFr: string;
  nameEn: string;
  taglineFr: string;
  taglineEn: string;
  /// La PROCHAINE rentrée du pays (« Septembre 2027 » depuis la reconduction
  /// OMNES du 16/10/2026). Les seeds ne créent que les pays manquants :
  /// modifier ce fichier ne touche pas la production. Pour y porter un texte :
  /// country-copy-fix.ts — docs/runbook-rentrees-partenaires.md, « Textes des
  /// fiches pays ».
  nextIntakeLabelFr: string;
  nextIntakeLabelEn: string;
  mainLanguageFr: string;
  mainLanguageEn: string;
  whyStudyFr: string;
  whyStudyEn: string;
  marketingDescriptionFr: string;
  marketingDescriptionEn: string;
  whyStudyBulletsFr: string[];
  whyStudyBulletsEn: string[];
  howItWorksFr: string;
  howItWorksEn: string;
  costsOverviewFr: string;
  costsOverviewEn: string;
  languageSectionFr: string;
  languageSectionEn: string;
  partnerSchoolsFr: string;
  partnerSchoolsEn: string;
  scholarshipsSectionFr: string;
  scholarshipsSectionEn: string;
  whatsAppPrefillFr: string;
  whatsAppPrefillEn: string;
  mvpNoteFr: string;
  mvpNoteEn: string;
  tuitionRangeFr: string;
  tuitionRangeEn: string;
  livingCostRangeFr: string;
  livingCostRangeEn: string;
  visaOverviewFr: string;
  visaOverviewEn: string;
  admissionDifficultyFr: string;
  admissionDifficultyEn: string;
  popularFieldIds: string[];
  /// Data-trust signal: ISO date these country facts were last verified, and
  /// the official source they were checked against (drives the VerifiedBadge +
  /// "official source" link). Optional so non-verified rows stay "À confirmer".
  lastVerifiedAt?: string;
  sourceUrl?: string;
  quiz: CountryQuizDefinition;
}

function q(
  id: string,
  textFr: string,
  textEn: string,
  options: [string, string, string][],
): QuizQuestion {
  return {
    id,
    textFr,
    textEn,
    type: 'single_select',
    options: options.map(([value, labelFr, labelEn]) => ({
      value,
      labelFr,
      labelEn,
    })),
  };
}

const levelQuestion = q(
  'q1_level',
  "Quel est ton niveau d'études actuel ?",
  'What is your current level of study?',
  [
    ['terminale', 'Terminale (lycée)', 'Final year of high school'],
    ['bachelor', 'Bachelor / Licence', 'Bachelor / undergraduate'],
    ['master', 'Master', 'Master / graduate'],
  ],
);

const diplomaQuestion = q(
  'q2_diploma',
  'As-tu (ou auras-tu cette année) le baccalauréat ?',
  'Do you have (or will you get this year) a high-school diploma?',
  [
    ['yes_obtained', "Oui, je l'ai déjà", 'Yes, I already have it'],
    ['yes_this_year', 'Je le passe cette année', 'I am taking it this year'],
    ['no', 'Non / autre diplôme', 'No / other qualification'],
  ],
);

const englishQuestion = q(
  'q3_english_level',
  "Quel est ton niveau d'anglais ?",
  'What is your English level?',
  [
    ['advanced', 'B2 ou plus (certifié)', 'B2 or above (certified)'],
    ['intermediate', 'B1 / scolaire', 'B1 / school level'],
    ['basic', 'Faible', 'Basic'],
  ],
);

const budgetQuestion = q(
  'q4_budget',
  'Quel budget annuel peux-tu mobiliser (scolarité) ?',
  'What annual tuition budget can you mobilize?',
  [
    ['low', 'Moins de 5 000 €', 'Less than €5,000'],
    ['medium', '5 000 à 10 000 €', '€5,000 to €10,000'],
    ['high', '10 000 à 20 000 €', '€10,000 to €20,000'],
    ['very_high', 'Plus de 20 000 €', 'More than €20,000'],
  ],
);

function defaultVerdicts(
  countryNameFr: string,
  countryNameEn: string,
  alternatives: string[] = ['mar', 'tur'],
  /// « en Canada » est faux : on passe « au Canada », « au Royaume-Uni »…
  lieuFr = `en ${countryNameFr}`,
  lieuEn = `in ${countryNameEn}`,
): CountryQuizDefinition['verdicts'] {
  return {
    eligible: {
      titleFr: '🎉 Tu es éligible !',
      titleEn: '🎉 You are eligible!',
      messageFr: `Excellent profil pour étudier ${lieuFr}. Lance ta demande d'accompagnement avec KPB.`,
      messageEn: `Strong profile to study ${lieuEn}. Start your support request with KPB.`,
      ctaFr: `Demander un accompagnement ${countryNameFr}`,
      ctaEn: `Request ${countryNameEn} support`,
    },
    eligible_with_conditions: {
      titleFr: '🟡 Éligible sous conditions',
      titleEn: '🟡 Eligible with conditions',
      messageFr:
        'Tu peux avancer vers ce pays mais quelques points sont à optimiser. Un conseiller KPB t\'explique comment.',
      messageEn:
        'You can pursue this destination but a few points need work. A KPB advisor will guide you.',
      ctaFr: 'Discuter avec un conseiller',
      ctaEn: 'Talk to an advisor',
    },
    not_eligible: {
      titleFr: '💡 Pas le bon moment, mais on a des alternatives',
      titleEn: '💡 Not the right fit yet — alternatives available',
      messageFr:
        'Le profil exigé n\'est pas encore là, mais d\'autres destinations KPB pourraient te convenir.',
      messageEn:
        'The required profile is not there yet, but other KPB destinations may suit you.',
      ctaFr: 'Voir d\'autres destinations',
      ctaEn: 'See other destinations',
      alternativeCountryIds: alternatives,
    },
  };
}

export const M5_COUNTRY_SEEDS: M5CountrySeed[] = [
  {
    id: 'fra',
    code: 'FRA',
    lastVerifiedAt: '2026-12-24',
    sourceUrl: 'https://www.campusfrance.org/fr/procedure-etudes-en-france',
    flagEmoji: '🇫🇷',
    displayOrder: 1,
    nameFr: 'France',
    nameEn: 'France',
    taglineFr: "Étudier au cœur de l'Europe, dans des écoles privées d'excellence",
    taglineEn: 'Study in Europe through excellent private schools',
    nextIntakeLabelFr: 'Septembre 2027',
    nextIntakeLabelEn: 'September 2027',
    mainLanguageFr: 'Français',
    mainLanguageEn: 'French',
    whyStudyFr:
      'La France combine excellence académique, coût maîtrisé et diaspora africaine forte.',
    whyStudyEn:
      'France combines academic excellence, manageable costs and a strong African diaspora.',
    marketingDescriptionFr:
      "KPB t'accompagne de deux façons : vers les universités publiques par la procédure Études en France, et vers les écoles privées partenaires (OMNES, ICN, Schiller, IGENSIA).",
    marketingDescriptionEn:
      'KPB supports you two ways: public universities through the Études en France procedure, and partner private schools (OMNES, ICN, Schiller, IGENSIA).',
    whyStudyBulletsFr: [
      "352 800 étudiants étrangers à la rentrée 2025, dont 98 800 d'Afrique subsaharienne",
      'Écoles privées du catalogue KPB : 6 690 à 17 250 € par an',
      'Coût de la vie ~ 1 000 € / mois',
      "Après une licence professionnelle ou un diplôme reconnu au niveau master : 1 an sur place pour chercher un emploi ou créer ton entreprise. Un diplôme d'école privée n'y donne pas toujours droit",
    ],
    whyStudyBulletsEn: [
      '352,800 international students in autumn 2025, including 98,800 from sub-Saharan Africa',
      'Private schools in the KPB catalogue: €6,690 to €17,250 a year',
      'Living costs ~ €1,000/month',
      "After a professional bachelor's or a degree officially recognised at master's level: one year in France to look for a job or start a business. A private school diploma does not always qualify",
    ],
    howItWorksFr:
      "Choisis ta voie : université publique ou école privée · Université publique : candidate par la procédure Études en France si elle couvre ton pays de résidence, sinon renseigne-toi à l'ambassade de France. Les dates limites dépendent du pays ; pour la 1re année de licence en 2027, la clôture générale était le 15 décembre 2026 · École privée : obtiens d'abord ton admission · Fais valider ton dossier Études en France avant le visa si ton pays de résidence est concerné, même pour une école privée · Demande ton visa long séjour étudiant avec ta preuve de ressources · Prépare ton logement et ton arrivée avec KPB",
    howItWorksEn:
      "Choose your route: public university or private school · Public university: apply through the Études en France procedure if it covers your country of residence, otherwise ask the French embassy. Deadlines depend on the country; for the first year of a bachelor's in 2027, the general deadline was 15 December 2026 · Private school: get your admission first · Have your Études en France file validated before the visa if your country of residence is covered, even for a private school · Apply for your long-stay student visa with your proof of funds · Prepare your housing and arrival with KPB",
    costsOverviewFr:
      'Université publique en 2026-2027 : 2 902 € par an en licence, 3 950 € en master. Écoles privées du catalogue KPB : 6 690 à 17 250 € par an. Vie : 800 à 1 200 € par mois. Ressources à prouver pour le visa : au moins 891,80 € par mois, soit environ 10 700 € pour un an.',
    costsOverviewEn:
      "Public university in 2026-2027: €2,902 a year for a bachelor's, €3,950 for a master's. Private schools in the KPB catalogue: €6,690 to €17,250 a year. Living: €800 to €1,200 a month. Funds to show for the visa: at least €891.80 a month, about €10,700 for a year.",
    languageSectionFr:
      "La plupart des formations en français demandent le niveau B2 (DELF, DALF ou TCF). Selon ton pays et ton parcours scolaire, le test n'est pas toujours exigé. Pour une formation en anglais, chaque école fixe son test et son score.",
    languageSectionEn:
      'Most French-taught programmes ask for level B2 (DELF, DALF or TCF). Depending on your country and schooling, the test is not always required. For English-taught programmes, each school sets its own test and score.',
    partnerSchoolsFr:
      'OMNES Education (ECE, ESCE, INSEEC, Sup de Pub, HEIP), ICN, Schiller Paris, IGENSIA Education (IGENSIA School of Business, IGENSIA Tech, IGENSIA RH, American Business College). Certaines formations ouvrent aussi en rentrée décalée, de janvier à mars.',
    partnerSchoolsEn:
      'OMNES Education (ECE, ESCE, INSEEC, Sup de Pub, HEIP), ICN, Schiller Paris, IGENSIA Education (IGENSIA School of Business, IGENSIA Tech, IGENSIA RH, American Business College). Some programmes also offer a January–March intake.',
    scholarshipsSectionFr:
      'Bourses partielles possibles via partenaires et dispositifs locaux. KPB t\'aide à identifier les options.',
    scholarshipsSectionEn:
      'Partial scholarships may be available via partners. KPB helps you identify options.',
    whatsAppPrefillFr:
      'Bonjour KPB, je souhaite étudier en France (écoles privées). Pouvez-vous m\'accompagner ?',
    whatsAppPrefillEn:
      'Hello KPB, I want to study in France (private schools). Can you support me?',
    // Plus de note : la carte « Universités publiques » (Études en France)
    // s'affiche sous l'en-tête du pays depuis la build 58.
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '2 902 – 17 250 € / an',
    tuitionRangeEn: '€2,902 – 17,250 / year',
    livingCostRangeFr: '800 – 1 200 € / mois',
    livingCostRangeEn: '€800 – 1,200 / month',
    visaOverviewFr:
      "Visa long séjour étudiant, à demander après ton admission.\n\nTu dois prouver au moins 891,80 € de ressources par mois, soit environ 10 700 € pour un an. C'était 615 € avant août 2026. Ce minimum suit le salaire minimum français (SMIC) : vérifie le montant du jour avant de déposer ta demande.",
    visaOverviewEn:
      'Long-stay student visa, to request after your admission.\n\nYou must show at least €891.80 of resources a month, about €10,700 for a year. It was €615 before August 2026. This amount follows the French minimum wage: check the current figure before you apply.',
    admissionDifficultyFr: 'Moyenne',
    admissionDifficultyEn: 'Medium',
    popularFieldIds: ['business', 'computer_science', 'engineering'],
    quiz: {
      questions: [
        levelQuestion,
        diplomaQuestion,
        q(
          'q3_grades',
          'Quelle est ta moyenne générale estimée ?',
          'What is your estimated GPA?',
          [
            ['excellent', 'Plus de 14/20', 'Above 14/20'],
            ['good', 'Entre 12 et 14/20', '12 to 14/20'],
            ['average', 'Entre 10 et 12/20', '10 to 12/20'],
            ['below', 'Moins de 10/20', 'Below 10/20'],
          ],
        ),
        budgetQuestion,
        q(
          'q5_french_level',
          'Quel est ton niveau de français ?',
          'What is your French level?',
          [
            ['native', 'Natif / langue maternelle', 'Native'],
            ['fluent', 'Courant (B2/C1)', 'Fluent (B2/C1)'],
            ['intermediate', 'Intermédiaire (B1)', 'Intermediate (B1)'],
            ['basic', 'Scolaire / faible', 'Basic'],
          ],
        ),
        q(
          'q6_visa_history',
          'As-tu déjà eu un refus de visa Schengen ?',
          'Have you had a Schengen visa refusal?',
          [
            ['no', 'Non', 'No'],
            ['yes_recent', 'Oui, il y a moins de 2 ans', 'Yes, less than 2 years ago'],
            ['yes_old', 'Oui, il y a plus de 2 ans', 'Yes, more than 2 years ago'],
          ],
        ),
        q(
          'q7_financial_proof',
          'Peux-tu prouver environ 10 700 € de ressources pour un an ?',
          'Can you show about €10,700 of funds for one year?',
          [
            ['yes_self', "Oui, j'ai les fonds", 'Yes, I have the funds'],
            ['yes_family', 'Oui, via ma famille', 'Yes, via my family'],
            ['yes_garant_france', 'Oui, garant en France', 'Yes, sponsor in France'],
            ['no', 'Non, c\'est compliqué', 'No, it is difficult'],
          ],
        ),
      ],
      verdicts: defaultVerdicts('France', 'France', ['mar', 'tur']),
    },
  },
  {
    id: 'deu',
    code: 'DEU',
    lastVerifiedAt: '2026-12-24',
    sourceUrl: 'https://dakar.diplo.de/sn-fr/service/visa/national/studium',
    flagEmoji: '🇩🇪',
    displayOrder: 2,
    nameFr: 'Allemagne',
    nameEn: 'Germany',
    taglineFr:
      'Universités publiques le plus souvent sans frais de scolarité + parcours langue KPB',
    taglineEn:
      'Public universities that mostly charge no tuition + KPB language track',
    nextIntakeLabelFr: 'Septembre 2027',
    nextIntakeLabelEn: 'September 2027',
    mainLanguageFr: 'Allemand (+ anglais pour certains programmes)',
    mainLanguageEn: 'German (+ English for some programs)',
    whyStudyFr:
      'Excellence en ingénierie, et des universités publiques le plus souvent sans frais de scolarité.',
    whyStudyEn:
      'Engineering excellence, and public universities that mostly charge no tuition.',
    marketingDescriptionFr:
      'KPB propose un parcours langue 40 semaines (A1→C1) + admission universitaire + visa + logement.',
    marketingDescriptionEn:
      'KPB offers a 40-week language track (A1→C1) + university admission + visa + housing.',
    whyStudyBulletsFr: [
      'Public : en général pas de frais de scolarité, seulement 70 à 430 € de contribution par semestre',
      "Exceptions : 1 500 € par semestre dans le Bade-Wurtemberg, et parfois plusieurs milliers d'euros en Bavière, dont la TU de Munich",
      'Excellence ingénierie & informatique',
      "Après un diplôme obtenu en Allemagne : jusqu'à 18 mois pour chercher un emploi",
    ],
    whyStudyBulletsEn: [
      'Public: usually no tuition, only a €70 to €430 contribution per semester',
      'Exceptions: €1,500 per semester in Baden-Württemberg, and sometimes several thousand euros in Bavaria, including TU Munich',
      'Engineering & IT excellence',
      'After a German degree: up to 18 months to look for a job',
    ],
    howItWorksFr:
      "Vérifie si ton diplôme donne un accès direct à l'université : selon ton pays, il faut parfois une année préparatoire (Studienkolleg), un examen ou des études déjà commencées chez toi · Atteins le niveau de langue demandé, avec le parcours langue KPB si besoin · Obtiens ton admission à l'université · Prépare ta preuve de ressources, le plus souvent un compte bloqué · Fais vérifier ton dossier en ligne, puis demande ton visa national · Prépare ton arrivée",
    howItWorksEn:
      'Check whether your diploma gives direct access to university: depending on your country, you may need a preparatory year (Studienkolleg), an exam or some university study at home first · Reach the required language level, with the KPB language track if needed · Get your university admission · Prepare your proof of funds, usually a blocked account · Have your file checked online, then apply for your national visa · Prepare your arrival',
    costsOverviewFr:
      "Université publique : en général pas de frais de scolarité, 70 à 430 € de contribution par semestre. Bade-Wurtemberg : 1 500 € par semestre. TU de Munich, à partir de l'hiver 2027-2028 : 2 300 ou 3 400 € par semestre en licence, 4 600 ou 6 800 € en master. Écoles privées du catalogue KPB : jusqu'à 20 000 € par an. Compte bloqué : 11 904 €. Parcours langue KPB : 9 500 €.",
    costsOverviewEn:
      "Public university: usually no tuition, a €70 to €430 contribution per semester. Baden-Württemberg: €1,500 per semester. TU Munich, from winter 2027-2028: €2,300 or €3,400 per semester for a bachelor's, €4,600 or €6,800 for a master's. Private schools in the KPB catalogue: up to €20,000 a year. Blocked account: €11,904. KPB language track: €9,500.",
    languageSectionFr:
      "Il faut en général au moins le niveau B2 dans la langue des cours, en allemand ou en anglais. L'université peut demander plus, souvent le C1 en allemand.",
    languageSectionEn:
      'You usually need at least level B2 in the language of instruction, German or English. The university may ask for more, often C1 in German.',
    partnerSchoolsFr: 'ICN Berlin, Schiller Heidelberg, universités publiques partenaires.',
    partnerSchoolsEn: 'ICN Berlin, Schiller Heidelberg, partner public universities.',
    scholarshipsSectionFr:
      "Les bourses du DAAD, l'office allemand d'échanges universitaires, visent surtout le master, le doctorat et la recherche : ne compte pas dessus pour financer une licence.",
    scholarshipsSectionEn:
      "Scholarships from DAAD, the German Academic Exchange Service, mainly target master's, PhD and research: do not rely on them to fund a bachelor's degree.",
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier en Allemagne. Pouvez-vous m\'aider ?',
    whatsAppPrefillEn: 'Hello KPB, I want to study in Germany. Can you help?',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '722 – 20 000 € / an',
    tuitionRangeEn: '€722 – 20,000 / year',
    livingCostRangeFr: '900 – 1 200 € / mois',
    livingCostRangeEn: '€900 – 1,200 / month',
    visaOverviewFr:
      "Visa national pour études.\n\nTu dois prouver au moins 11 904 € pour la première année (992 € par mois), le plus souvent sur un compte bloqué : tu y déposes la somme avant de partir et tu en retires une part chaque mois. Elle ne couvre pas les frais de scolarité.\n\nLe dossier se dépose d'abord en ligne, sur le portail consulaire allemand. Le rendez-vous à l'ambassade est gratuit : ne l'achète à personne.",
    visaOverviewEn:
      'National visa for studies.\n\nYou must show at least €11,904 for the first year (€992 a month), usually in a blocked account: you deposit the money before you leave and withdraw part of it each month. It does not cover tuition.\n\nYou first submit your file online, on the German consular portal. The embassy appointment is free: never buy one.',
    admissionDifficultyFr: 'Moyenne',
    admissionDifficultyEn: 'Medium',
    popularFieldIds: ['engineering', 'computer_science'],
    quiz: {
      questions: [
        levelQuestion,
        q(
          'q2_german_level',
          "Quel est ton niveau d'allemand ?",
          'What is your German level?',
          [
            ['advanced', 'B2 ou plus', 'B2 or above'],
            ['intermediate', 'B1 / scolaire', 'B1 / school'],
            ['beginner', 'Débutant', 'Beginner'],
            ['none', 'Aucune notion', 'None'],
          ],
        ),
        englishQuestion,
        q(
          'q4_language_track',
          'Es-tu prêt(e) à suivre un programme intensif de langue allemande ?',
          'Are you ready for an intensive German language program?',
          [
            ['yes_full', 'Oui, 40 semaines', 'Yes, 40 weeks'],
            ['yes_partial', 'Oui, version courte', 'Yes, shorter track'],
            ['no_only_english', 'Non, anglais uniquement', 'No, English only'],
          ],
        ),
        q(
          'q5_blocked_account',
          'Peux-tu mobiliser ~12 000 € pour un compte bloqué visa ?',
          'Can you mobilize ~€12,000 for a blocked account?',
          [
            ['yes_easily', 'Oui, sans problème', 'Yes, easily'],
            ['yes_difficult', 'Oui, mais tendu', 'Yes, but tight'],
            ['no', 'Non', 'No'],
          ],
        ),
        q(
          'q6_field',
          'Quel domaine veux-tu étudier ?',
          'Which field do you want to study?',
          [
            ['engineering', 'Ingénierie / Informatique', 'Engineering / IT'],
            ['sciences', 'Sciences', 'Sciences'],
            ['business', 'Business', 'Business'],
            ['other', 'Autre', 'Other'],
          ],
        ),
      ],
      verdicts: defaultVerdicts('Allemagne', 'Germany'),
    },
  },
  {
    id: 'usa',
    code: 'USA',
    lastVerifiedAt: '2026-12-24',
    sourceUrl: 'https://educationusa.state.gov/',
    flagEmoji: '🇺🇸',
    displayOrder: 3,
    nameFr: 'USA',
    nameEn: 'USA',
    taglineFr: 'Le plus grand écosystème universitaire anglophone',
    taglineEn: 'The largest English-speaking university ecosystem',
    nextIntakeLabelFr: 'Août 2027',
    nextIntakeLabelEn: 'August 2027',
    mainLanguageFr: 'Anglais',
    mainLanguageEn: 'English',
    whyStudyFr: 'Flexibilité académique et réseau professionnel mondial.',
    whyStudyEn: 'Academic flexibility and global professional network.',
    marketingDescriptionFr:
      "Schiller Tampa est partenaire de KPB. Les autres universités du catalogue y figurent à titre d'information : tu candidates directement auprès d'elles.",
    marketingDescriptionEn:
      'Schiller Tampa is a KPB partner. The other universities in the catalogue are listed for information: you apply to them directly.',
    whyStudyBulletsFr: [
      'OPT : 12 mois de travail après le diplôme, 24 de plus dans certaines filières de sciences, technologie, ingénierie ou maths (STEM)',
      'Campus modernes',
      'Programmes STEM',
    ],
    whyStudyBulletsEn: [
      'OPT: 12 months of work after graduation, 24 more in some science, technology, engineering or maths (STEM) fields',
      'Modern campuses',
      'STEM programs',
    ],
    howItWorksFr:
      "Vérifie que ta nationalité peut obtenir un visa étudiant · Obtiens ton admission · Reçois ton formulaire I-20 et paie l'enregistrement SEVIS (350 $) · Passe l'entretien pour le visa F-1 : selon ton pays, il a lieu dans un pays voisin · Prépare ton arrivée sur le campus",
    howItWorksEn:
      'Check that your nationality can get a student visa · Get your admission · Receive your I-20 form and pay the SEVIS registration fee ($350) · Attend your F-1 visa interview: depending on your country, it takes place in a neighbouring country · Prepare your arrival on campus',
    costsOverviewFr:
      "Universités du catalogue KPB : 9 360 à 39 062 $ par an. Vie sur le campus d'une université publique : environ 19 700 $ par année universitaire, logement, repas, livres et transport compris (moyenne 2026-2027). Enregistrement SEVIS et visa : au moins 535 $.",
    costsOverviewEn:
      'Universities in the KPB catalogue: $9,360 to $39,062 a year. Living on campus at a public university: about $19,700 per academic year, including housing, food, books and transport (2026-2027 average). SEVIS registration and visa: at least $535.',
    languageSectionFr:
      'Chaque université fixe son score : souvent IELTS 6.5 ou TOEFL iBT 80, soit environ 4 sur la nouvelle échelle de 1 à 6 en vigueur depuis janvier 2026.',
    languageSectionEn:
      'Each university sets its own score: often IELTS 6.5 or TOEFL iBT 80, about 4 on the new 1–6 scale used since January 2026.',
    partnerSchoolsFr: 'Schiller Tampa.',
    partnerSchoolsEn: 'Schiller Tampa.',
    scholarshipsSectionFr:
      "Bourses au mérite dans certaines universités : les conditions changent d'un établissement à l'autre.",
    scholarshipsSectionEn:
      'Merit scholarships at some universities: conditions differ from one institution to another.',
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier aux USA.',
    whatsAppPrefillEn: 'Hello KPB, I want to study in the USA.',
    mvpNoteFr:
      "Tu vis en RD Congo ? À cause d'Ebola, les États-Unis refusent l'entrée, sauf exception, aux étrangers passés par la RD Congo, l'Ouganda ou le Soudan du Sud dans les 21 jours précédents. La mesure est renouvelée tous les 30 jours, la dernière fois le 10 décembre 2026. Parle à un conseiller KPB avant de payer quoi que ce soit.",
    mvpNoteEn:
      'Living in DR Congo? Because of Ebola, the United States refuses entry, with few exceptions, to foreign nationals who were in DR Congo, Uganda or South Sudan in the previous 21 days. The measure is renewed every 30 days, most recently on 10 December 2026. Talk to a KPB advisor before paying anything.',
    tuitionRangeFr: '9 360 – 39 062 USD / an',
    tuitionRangeEn: 'USD 9,360 – 39,062 / year',
    livingCostRangeFr: 'environ 2 200 USD / mois sur un campus public',
    livingCostRangeEn: 'about USD 2,200 / month on a public campus',
    visaOverviewFr:
      "Les visas étudiants F-1 sont suspendus pour plusieurs nationalités : une grande partie de l'Afrique de l'Ouest et, en Afrique centrale, le Tchad, le Congo (Brazzaville), le Gabon, la Guinée équatoriale et l'Angola. Vérifie la tienne avec un conseiller KPB avant de payer quoi que ce soit.\n\nSi elle n'est pas concernée, tu demandes le visa F-1 après avoir reçu ton I-20, le formulaire que l'université t'envoie après l'admission. Tu dois prouver que tu peux payer le montant qui y est indiqué.\n\nFrais : au moins 535 $, soit 350 $ d'enregistrement (SEVIS) et 185 $ de visa.",
    visaOverviewEn:
      'F-1 student visas are suspended for several nationalities: much of West Africa and, in Central Africa, Chad, Congo (Brazzaville), Gabon, Equatorial Guinea and Angola. Check yours with a KPB advisor before paying anything.\n\nIf yours is not affected, you apply for the F-1 visa once you have your I-20, the form the university sends you after admission. You must show that you can pay the amount stated on it.\n\nFees: at least $535, that is $350 for registration (SEVIS) and $185 for the visa.',
    admissionDifficultyFr: 'Haute',
    admissionDifficultyEn: 'High',
    popularFieldIds: ['business', 'computer_science'],
    quiz: {
      questions: [levelQuestion, diplomaQuestion, englishQuestion, budgetQuestion],
      /// Le quiz ne connaît pas la nationalité : il ne peut pas annoncer
      /// « éligible » alors que le visa F-1 est suspendu pour beaucoup.
      verdicts: {
        ...defaultVerdicts('USA', 'USA', ['can', 'mar']),
        eligible: {
          titleFr: 'Ton profil scolaire convient',
          titleEn: 'Your academic profile fits',
          messageFr:
            "Reste le visa : les visas étudiants sont suspendus pour une grande partie de l'Afrique de l'Ouest. Vérifie ta nationalité avec un conseiller KPB avant de payer quoi que ce soit.",
          messageEn:
            'Next comes the visa: student visas are suspended for much of West Africa. Check your nationality with a KPB advisor before paying anything.',
          ctaFr: 'Demander un accompagnement USA',
          ctaEn: 'Request USA support',
        },
        eligible_with_conditions: {
          titleFr: '🟡 Éligible sous conditions',
          titleEn: '🟡 Eligible with conditions',
          messageFr:
            "Quelques points de ton profil sont à renforcer. Vérifie aussi ta nationalité avec un conseiller KPB : les visas étudiants sont suspendus pour une grande partie de l'Afrique de l'Ouest.",
          messageEn:
            'A few points of your profile need work. Also check your nationality with a KPB advisor: student visas are suspended for much of West Africa.',
          ctaFr: 'Discuter avec un conseiller',
          ctaEn: 'Talk to an advisor',
        },
      },
    },
  },
  {
    id: 'can',
    code: 'CAN',
    lastVerifiedAt: '2026-12-24',
    sourceUrl:
      'https://www.canada.ca/fr/immigration-refugies-citoyennete/services/etudier-canada/permis-etudes.html',
    flagEmoji: '🇨🇦',
    displayOrder: 4,
    nameFr: 'Canada',
    nameEn: 'Canada',
    taglineFr: 'Qualité de vie et voies post-études',
    taglineEn: 'Quality of life and post-study pathways',
    nextIntakeLabelFr: 'Septembre 2027',
    nextIntakeLabelEn: 'September 2027',
    mainLanguageFr: 'Anglais / Français',
    mainLanguageEn: 'English / French',
    whyStudyFr: 'Permis post-diplôme et écosystème accueillant.',
    whyStudyEn: 'Post-graduation work permit and welcoming ecosystem.',
    marketingDescriptionFr:
      "L'Université d'Ottawa est partenaire de KPB. Les autres établissements du catalogue y figurent à titre d'information : tu candidates directement auprès d'eux.",
    marketingDescriptionEn:
      'The University of Ottawa is a KPB partner. The other institutions in the catalogue are listed for information: you apply to them directly.',
    whyStudyBulletsFr: [
      'PGWP : permis de travail de 3 ans au plus après le diplôme, sous conditions de langue et de programme',
      'Sécurité & qualité de vie',
    ],
    whyStudyBulletsEn: [
      'PGWP: work permit of up to 3 years after graduation, subject to language and program conditions',
      'Safety & quality of life',
    ],
    howItWorksFr:
      "Obtiens ton admission dans un établissement désigné (EED) · Obtiens la lettre d'attestation de la province (LAP) si ta formation l'exige ou, au Québec, le certificat d'acceptation (CAQ) · Demande ton permis d'études, donne tes empreintes et passe l'examen médical · Prépare ton arrivée",
    howItWorksEn:
      'Get admitted to a designated learning institution (DLI) · Get the provincial attestation letter (PAL) if your program requires it or, for Quebec, the acceptance certificate (CAQ) · Apply for your study permit, give your biometrics and take the medical exam · Prepare your arrival',
    costsOverviewFr:
      'Établissements du catalogue KPB : 10 000 à 65 168 $ CA par an. Pour vivre, compte au moins 23 448 $ CA par an, en plus des frais de scolarité et du voyage.',
    costsOverviewEn:
      'Institutions in the KPB catalogue: CAD 10,000 to 65,168 a year. For living costs, allow at least CAD 23,448 a year, on top of tuition and travel.',
    languageSectionFr:
      "Chaque établissement fixe son test et son score, en français ou en anglais (souvent IELTS 6.5).\n\nPour le permis de travail après le diplôme, il faut le niveau 7 après l'université, ou le niveau 5 après un « collège », qui est au Canada une école d'enseignement supérieur. Ces niveaux suivent l'échelle canadienne : NCLC en français, CLB en anglais. Après un collège, ta filière doit aussi figurer sur la liste des filières admissibles : vérifie-la avant de t'inscrire.",
    languageSectionEn:
      'Each institution sets its own test and score, in French or English (often IELTS 6.5).\n\nFor the post-graduation work permit you need level 7 after a university degree, or level 5 after a college program. These levels follow the Canadian scale: NCLC for French, CLB for English. After a college program, your field of study must also be on the eligible list: check it before you enrol.',
    partnerSchoolsFr: "Université d'Ottawa.",
    partnerSchoolsEn: 'University of Ottawa.',
    scholarshipsSectionFr:
      'La bourse McCall MacBain (master à McGill) est close pour la rentrée 2027. Au Québec, certaines nationalités peuvent obtenir une exemption partielle des droits de scolarité, en nombre limité.',
    scholarshipsSectionEn:
      "The McCall MacBain scholarship (master's at McGill) is closed for the 2027 intake. In Quebec, some nationalities can get a partial tuition exemption, in limited numbers.",
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier au Canada.',
    whatsAppPrefillEn: 'Hello KPB, I want to study in Canada.',
    mvpNoteFr:
      "Tu résides en RD Congo, au Soudan du Sud ou en Ouganda ? À cause d'Ebola, le Canada n'approuve aucune demande pour le moment. La mesure est prévue jusqu'au 25 février 2027. Parle à un conseiller KPB avant de payer quoi que ce soit.",
    mvpNoteEn:
      'Living in DR Congo, South Sudan or Uganda? Because of Ebola, Canada is not approving any applications for now. The measure is set to run until 25 February 2027. Talk to a KPB advisor before paying anything.',
    tuitionRangeFr: '10 000 – 65 168 CAD / an',
    tuitionRangeEn: 'CAD 10,000 – 65,168 / year',
    livingCostRangeFr: 'à partir de 1 950 CAD / mois',
    livingCostRangeEn: 'from CAD 1,950 / month',
    visaOverviewFr:
      "Permis d'études, avec une lettre d'attestation de la province (LAP) ou, au Québec, un certificat d'acceptation (CAQ). Les masters et doctorats des établissements publics sont dispensés de LAP, mais pas de CAQ.\n\nArgent à prouver pour un an, en plus des frais de scolarité et du voyage : 23 448 $ CA hors Québec, 24 617 $ CA au Québec (montant 2026).\n\nFrais : 150 $ CA pour le permis et 85 $ CA pour les empreintes. Si tu vis en Afrique de l'Ouest ou en Afrique centrale, il faut aussi un examen médical chez un médecin agréé pour un séjour de plus de 6 mois.",
    visaOverviewEn:
      "Study permit, with a provincial attestation letter (PAL) or, for Quebec, an acceptance certificate (CAQ). Master's and PhD programs at public institutions do not need a PAL, but still need a CAQ in Quebec.\n\nMoney to show for one year, on top of tuition and travel: CAD 23,448 outside Quebec, CAD 24,617 in Quebec (2026 amount).\n\nFees: CAD 150 for the permit and CAD 85 for biometrics. If you live in West or Central Africa, you also need a medical exam with an approved doctor for a stay of more than 6 months.",
    admissionDifficultyFr: 'Moyenne',
    admissionDifficultyEn: 'Medium',
    popularFieldIds: ['business', 'computer_science'],
    quiz: {
      questions: [levelQuestion, diplomaQuestion, englishQuestion, budgetQuestion],
      verdicts: defaultVerdicts('Canada', 'Canada', undefined, 'au Canada'),
    },
  },
  {
    id: 'mar',
    code: 'MAR',
    lastVerifiedAt: '2026-12-24',
    sourceUrl:
      'https://www.consulat.ma/fr/liste-des-pays-dont-les-ressortissants-sont-dispenses-du-visa-dentree-au-maroc',
    flagEmoji: '🇲🇦',
    displayOrder: 5,
    nameFr: 'Maroc',
    nameEn: 'Morocco',
    taglineFr: 'Option francophone accessible depuis l\'Afrique de l\'Ouest',
    taglineEn: 'Accessible French-speaking option from West Africa',
    nextIntakeLabelFr: 'Septembre 2027',
    nextIntakeLabelEn: 'September 2027',
    mainLanguageFr: 'Français',
    mainLanguageEn: 'French',
    whyStudyFr: 'Coût maîtrisé et proximité culturelle.',
    whyStudyEn: 'Controlled costs and cultural proximity.',
    marketingDescriptionFr:
      'ISMAGI (Rabat), ESA Casablanca, Mundiapolis (Casablanca) et Universiapolis (Agadir) sont partenaires de KPB.',
    marketingDescriptionEn:
      'ISMAGI (Rabat), ESA Casablanca, Mundiapolis (Casablanca) and Universiapolis (Agadir) are KPB partners.',
    whyStudyBulletsFr: ['Frais abordables', 'Francophone', 'Stages locaux'],
    whyStudyBulletsEn: ['Affordable fees', 'French-speaking', 'Local internships'],
    howItWorksFr:
      "Fais le quiz d'éligibilité · Vérifie la formalité d'entrée pour ta nationalité · Choisis ton école · Envoie ton dossier et inscris-toi · Demande ta carte d'immatriculation dès ton arrivée",
    howItWorksEn:
      'Take the eligibility quiz · Check the entry requirement for your nationality · Choose your school · Send your file and enrol · Apply for your residence card as soon as you arrive',
    costsOverviewFr:
      'Écoles du catalogue KPB : 25 000 à 150 000 MAD par an, le plus souvent entre 30 000 et 55 000 MAD. Vie : 300 à 550 € par mois (indicatif).',
    costsOverviewEn:
      'Schools in the KPB catalogue: MAD 25,000 to 150,000 a year, mostly between MAD 30,000 and 55,000. Living: €300 to €550 a month (indicative).',
    languageSectionFr: 'Français B2 ou anglais selon programme.',
    languageSectionEn: 'French B2 or English depending on program.',
    partnerSchoolsFr: 'ISMAGI, ESA Casablanca, Mundiapolis, Universiapolis.',
    partnerSchoolsEn: 'ISMAGI, ESA Casablanca, Mundiapolis, Universiapolis.',
    scholarshipsSectionFr:
      "Dans le public, la candidature et la bourse du Maroc passent par l'AMCI, l'agence marocaine de coopération internationale. La demande se fait depuis ton pays, par la voie diplomatique : renseigne-toi auprès du ministère chargé des bourses.\n\nDans le privé, tu postules directement à l'école et les aides dépendent d'elle.",
    scholarshipsSectionEn:
      'In public institutions, both your application and the Moroccan scholarship go through AMCI, the Moroccan Agency for International Cooperation. You apply from your country, through diplomatic channels: ask the ministry in charge of scholarships.\n\nIn private schools, you apply directly to the school and aid depends on it.',
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier au Maroc.',
    whatsAppPrefillEn: 'Hello KPB, I want to study in Morocco.',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '25 000 – 150 000 MAD / an',
    tuitionRangeEn: 'MAD 25,000 – 150,000 / year',
    livingCostRangeFr: '300 – 550 € / mois (indicatif)',
    livingCostRangeEn: '€300 – 550 / month (indicative)',
    visaOverviewFr:
      "La règle d'entrée dépend de ta nationalité.\n\nSans visa : Sénégal, Côte d'Ivoire, Burkina Faso, Niger, Togo, Gabon.\n\nAutorisation électronique (AEVM) à obtenir avant le départ : Guinée et Congo (Brazzaville).\n\nMali : l'AEVM n'est plus demandée depuis le 27 avril 2026, selon le ministère malien des Affaires étrangères. La liste du consulat marocain la cite encore : fais-toi confirmer la règle avant de partir.\n\nAutres pays : si un visa est exigé, demande-le à l'ambassade ou au consulat du Maroc. L'e-visa ne permet pas de demander la résidence.\n\nSur place, demande ta carte d'immatriculation dès ton arrivée.",
    visaOverviewEn:
      "The entry rule depends on your nationality.\n\nNo visa: Senegal, Côte d'Ivoire, Burkina Faso, Niger, Togo, Gabon.\n\nElectronic authorisation (AEVM) to get before you leave: Guinea and Congo (Brazzaville).\n\nMali: the AEVM has not been required since 27 April 2026, according to Mali's Foreign Ministry. The Moroccan consular list still mentions it: have the rule confirmed before you leave.\n\nOther countries: if a visa is required, apply at the Moroccan embassy or consulate. The e-visa does not let you apply for residence.\n\nOnce there, apply for your residence card as soon as you arrive.",
    admissionDifficultyFr: 'Faible',
    admissionDifficultyEn: 'Low',
    popularFieldIds: ['business', 'computer_science'],
    quiz: {
      questions: [
        levelQuestion,
        diplomaQuestion,
        q(
          'q3_french_level',
          'Quel est ton niveau de français ?',
          'What is your French level?',
          [
            ['native', 'Natif', 'Native'],
            ['fluent', 'Courant', 'Fluent'],
            ['intermediate', 'Intermédiaire', 'Intermediate'],
            ['basic', 'Faible', 'Basic'],
          ],
        ),
        budgetQuestion,
      ],
      verdicts: defaultVerdicts('Maroc', 'Morocco', ['tur', 'fra'], 'au Maroc'),
    },
  },
  {
    id: 'tur',
    code: 'TUR',
    lastVerifiedAt: '2026-12-24',
    sourceUrl: 'https://www.mfa.gov.tr/visa-information-for-foreigners.en.mfa',
    flagEmoji: '🇹🇷',
    displayOrder: 6,
    nameFr: 'Turquie',
    nameEn: 'Turkey',
    taglineFr: 'Campus modernes et coût maîtrisé',
    taglineEn: 'Modern campuses and controlled costs',
    nextIntakeLabelFr: 'Septembre 2027',
    nextIntakeLabelEn: 'September 2027',
    mainLanguageFr: 'Anglais / Turc',
    mainLanguageEn: 'English / Turkish',
    whyStudyFr: 'Programmes anglophones abordables.',
    whyStudyEn: 'Affordable English-taught programs.',
    marketingDescriptionFr: 'BAU Istanbul — partenaire KPB.',
    marketingDescriptionEn: 'BAU Istanbul — KPB partner.',
    whyStudyBulletsFr: ['Frais compétitifs', 'Ville dynamique', 'Programmes IT & business'],
    whyStudyBulletsEn: ['Competitive fees', 'Dynamic city', 'IT & business programs'],
    howItWorksFr:
      "Obtiens ton admission · Passe si possible un test d'anglais reconnu avant de partir, par exemple le TOEFL iBT · Demande ton visa étudiant au consulat de Turquie · Prépare ton logement · Demande ton permis de séjour étudiant après ton arrivée",
    howItWorksEn:
      'Get your admission · If you can, take a recognised English test before you leave, for example the TOEFL iBT · Apply for your student visa at the Turkish consulate · Prepare your housing · Apply for your student residence permit after you arrive',
    costsOverviewFr:
      "BAU en 2026-2027 : 8 500 à 12 000 USD par an pour la plupart des licences, jusqu'à 28 000 USD en médecine. Pilotage à part : 9 000 USD plus 22 000 € par an. Vie : 830 à 1 470 USD par mois selon BAU.",
    costsOverviewEn:
      "BAU in 2026-2027: USD 8,500 to 12,000 a year for most bachelor's degrees, up to USD 28,000 for medicine. Piloting is separate: USD 9,000 plus €22,000 a year. Living: USD 830 to 1,470 a month according to BAU.",
    languageSectionFr:
      "Pour une licence en anglais à BAU, il faut un test reconnu, par exemple 72 au TOEFL iBT, davantage en médecine, dentaire et pharmacie. L'IELTS et le Duolingo n'y sont pas acceptés.\n\nSans test, tu peux passer l'examen gratuit de BAU, mais seulement après ton inscription, sur place, et une seule fois. Si tu le rates, tu ne commences pas la licence : demande à BAU, avant de payer, ce qui se passe alors et ce que cela coûte.",
    languageSectionEn:
      "For an English-taught bachelor's at BAU you need a recognised test, for example 72 on the TOEFL iBT, more for medicine, dentistry and pharmacy. IELTS and Duolingo are not accepted there.\n\nWithout a test, you can sit BAU's own free exam, but only after you register, on site, and only once. If you fail it, you do not start the degree: before paying, ask BAU what happens then and what it costs.",
    partnerSchoolsFr: 'BAU Istanbul.',
    partnerSchoolsEn: 'BAU Istanbul.',
    scholarshipsSectionFr:
      "BAU propose des bourses dans certaines facultés seulement.\n\nTürkiye Bursları, la bourse de l'État turc, ouvre en général du 10 janvier au 20 février. En licence : moins de 21 ans et au moins 70 % de moyenne. En master : moins de 30 ans et au moins 75 %. En médecine, dentaire et pharmacie : 90 %. Demande-la avant de t'inscrire : elle est fermée si tu étudies déjà en Turquie au même niveau.",
    scholarshipsSectionEn:
      "BAU offers scholarships in some faculties only.\n\nTürkiye Bursları, the Turkish state scholarship, usually opens from 10 January to 20 February. Bachelor's: under 21 with an average of at least 70%. Master's: under 30 with at least 75%. Medicine, dentistry and pharmacy: 90%. Apply before you enrol: it is closed to you if you are already studying in Türkiye at the same level.",
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier en Turquie.',
    whatsAppPrefillEn: 'Hello KPB, I want to study in Turkey.',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '8 500 – 28 000 USD / an',
    tuitionRangeEn: 'USD 8,500 – 28,000 / year',
    livingCostRangeFr: '830 – 1 470 USD / mois',
    livingCostRangeEn: 'USD 830 – 1,470 / month',
    visaOverviewFr:
      "Visa étudiant, à demander à l'ambassade ou au consulat de Turquie : l'e-visa ne permet pas d'étudier. Après ton arrivée, tu dois aussi demander un permis de séjour étudiant, avec une assurance santé.",
    visaOverviewEn:
      'Student visa, to request at the Turkish embassy or consulate: the e-visa does not allow you to study. After you arrive, you must also apply for a student residence permit, with health insurance.',
    admissionDifficultyFr: 'Moyenne',
    admissionDifficultyEn: 'Medium',
    popularFieldIds: ['business', 'engineering'],
    quiz: {
      questions: [levelQuestion, diplomaQuestion, englishQuestion, budgetQuestion],
      verdicts: defaultVerdicts('Turquie', 'Turkey', ['mar', 'are']),
    },
  },
  {
    id: 'are',
    code: 'ARE',
    lastVerifiedAt: '2026-12-24',
    sourceUrl: 'https://www.gdrfad.gov.ae/en/node/13963',
    flagEmoji: '🇦🇪',
    displayOrder: 7,
    nameFr: 'EAU (Dubaï)',
    nameEn: 'UAE (Dubai)',
    taglineFr: 'Programmes anglophones professionnalisants',
    taglineEn: 'Career-oriented English programs',
    nextIntakeLabelFr: 'Mars 2027',
    nextIntakeLabelEn: 'March 2027',
    mainLanguageFr: 'Anglais',
    mainLanguageEn: 'English',
    whyStudyFr: 'Hub business international.',
    whyStudyEn: 'International business hub.',
    marketingDescriptionFr:
      "GBS Dubai est partenaire de KPB. L'école prépare aux diplômes Pearson BTEC, jusqu'au HND (niveau 5) : ce n'est pas une licence. Quatre rentrées par an : janvier, mars, juin et septembre.",
    marketingDescriptionEn:
      "GBS Dubai is a KPB partner. The school prepares you for Pearson BTEC diplomas, up to the HND (level 5): this is not a bachelor's degree. Four intakes a year: January, March, June and September.",
    whyStudyBulletsFr: ['100 % anglais', 'Réseau pro GCC', 'Campus moderne'],
    whyStudyBulletsEn: ['100% English', 'GCC professional network', 'Modern campus'],
    howItWorksFr:
      "Choisis ton programme et ta rentrée · Envoie ton dossier au moins 6 semaines avant la rentrée · Reçois ton admission · Envoie à l'école les pièces du visa : c'est elle qui demande ton visa et ta résidence · À l'arrivée, passe la visite médicale et fais ta carte d'identité",
    howItWorksEn:
      'Choose your program and intake · Send your file at least 6 weeks before the intake · Receive your admission · Send the school your visa documents: it applies for your visa and residence · On arrival, take the medical exam and get your ID card',
    costsOverviewFr:
      "GBS Dubai : 25 000 AED (dirhams) pour le niveau 2, 40 000 AED par an pour le niveau 3 et le HND, plus 500 AED de dossier et 5 500 AED de visa. Les niveaux 2 et 3 préparent au supérieur, le HND est un diplôme professionnel du supérieur. Vie : environ 6 900 AED par mois, loyer compris (estimation d'une université de Dubaï).",
    costsOverviewEn:
      'GBS Dubai: AED 25,000 (dirhams) for level 2, AED 40,000 a year for level 3 and the HND, plus AED 500 application fee and AED 5,500 for the visa. Levels 2 and 3 prepare you for higher education; the HND is a vocational higher education diploma. Living: about AED 6,900 a month including rent (estimate by a Dubai university).',
    languageSectionFr:
      "À GBS Dubai : IELTS 5.5 pour le HND, 4.5 pour les niveaux 2 et 3, ou un score équivalent au TOEFL ou au Duolingo. Un entretien ou un autre diplôme peut aussi suffire : demande à l'école avant de payer un test.",
    languageSectionEn:
      'At GBS Dubai: IELTS 5.5 for the HND, 4.5 for levels 2 and 3, or an equivalent TOEFL or Duolingo score. An interview or another qualification may also be enough: ask the school before paying for a test.',
    partnerSchoolsFr: 'GBS Dubai.',
    partnerSchoolsEn: 'GBS Dubai.',
    scholarshipsSectionFr: 'Facilités de paiement selon programme.',
    scholarshipsSectionEn: 'Payment plans per program.',
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier à Dubaï.',
    whatsAppPrefillEn: 'Hello KPB, I want to study in Dubai.',
    mvpNoteFr:
      "Nationalité de la RD Congo ou du Soudan du Sud : depuis le 6 juin 2026, les Émirats ne délivrent plus de nouveau visa à cause d'Ebola. La mesure était encore en vigueur le 1er décembre 2026. Parle à un conseiller KPB avant de payer quoi que ce soit.",
    mvpNoteEn:
      'Nationals of DR Congo or South Sudan: since 6 June 2026 the UAE has stopped issuing new visas because of Ebola. The measure was still in force on 1 December 2026. Talk to a KPB advisor before paying anything.',
    tuitionRangeFr: '25 000 – 40 000 AED / an',
    tuitionRangeEn: 'AED 25,000 – 40,000 / year',
    livingCostRangeFr: 'environ 6 900 AED / mois',
    livingCostRangeEn: 'about AED 6,900 / month',
    visaOverviewFr:
      "L'école est ton garant : elle demande ton visa et ton permis de résidence étudiant. Il faut une visite médicale, une carte d'identité des Émirats et une assurance santé.",
    visaOverviewEn:
      'The school is your sponsor: it applies for your visa and student residence permit. You need a medical exam, an Emirates ID and health insurance.',
    admissionDifficultyFr: 'Moyenne',
    admissionDifficultyEn: 'Medium',
    popularFieldIds: ['business'],
    quiz: {
      questions: [levelQuestion, englishQuestion, budgetQuestion],
      verdicts: defaultVerdicts(
        'EAU',
        'UAE',
        ['tur', 'mar'],
        'aux Émirats',
        'in the UAE',
      ),
    },
  },
  {
    id: 'gbr',
    code: 'GBR',
    lastVerifiedAt: '2026-12-24',
    sourceUrl: 'https://www.gov.uk/student-visa',
    flagEmoji: '🇬🇧',
    displayOrder: 8,
    nameFr: 'Royaume-Uni',
    nameEn: 'United Kingdom',
    taglineFr: 'Universités prestigieuses en anglais natif',
    taglineEn: 'Prestigious universities in native English',
    nextIntakeLabelFr: 'Septembre 2027',
    nextIntakeLabelEn: 'September 2027',
    mainLanguageFr: 'Anglais',
    mainLanguageEn: 'English',
    whyStudyFr: 'Diplômes reconnus mondialement.',
    whyStudyEn: 'Globally recognized degrees.',
    marketingDescriptionFr:
      "KPB n'a pas encore d'école partenaire au Royaume-Uni : tu candidates directement auprès des établissements. KPB peut t'aider à préparer ton dossier et ton visa.",
    marketingDescriptionEn:
      'KPB has no partner school in the United Kingdom yet: you apply directly to the institutions. KPB can help you prepare your file and your visa.',
    whyStudyBulletsFr: [
      'Visa Graduate pour travailler après le diplôme : 18 mois si tu le demandes à partir du 1er janvier 2027 (un doctorat donne droit à 3 ans)',
      'Excellence recherche',
    ],
    whyStudyBulletsEn: [
      'Graduate visa to work after your degree: 18 months if you apply from 1 January 2027 (a PhD gives you 3 years)',
      'Research excellence',
    ],
    howItWorksFr:
      "Candidate auprès de l'université, ou par la plateforme UCAS pour une licence · Obtiens ton admission, puis ton CAS, le numéro que l'université te donne pour le visa · Passe le test de tuberculose si ton pays est concerné · Demande ton Student visa, au plus tôt 6 mois avant les cours · Prépare ton arrivée",
    howItWorksEn:
      "Apply to the university, or through the UCAS platform for a bachelor's · Get your admission, then your CAS, the reference number the university gives you for the visa · Take the tuberculosis test if your country is concerned · Apply for your Student visa, 6 months before the course at the earliest · Prepare your arrival",
    costsOverviewFr:
      'Scolarité : environ 11 400 à 38 000 £ par an en licence, 9 000 à 30 000 £ en master (British Council). Argent à prouver pour le visa : 1 570 £ par mois à Londres, 1 203 £ ailleurs, pour 9 mois au plus.',
    costsOverviewEn:
      "Tuition: about £11,400 to £38,000 a year for a bachelor's, £9,000 to £30,000 for a master's (British Council). Money to show for the visa: £1,570 a month in London, £1,203 elsewhere, for up to 9 months.",
    languageSectionFr:
      'Pour le visa, il faut le niveau B2 à partir de la licence, et B1 en dessous. Les universités demandent souvent plus : IELTS 6.5 ou équivalent.',
    languageSectionEn:
      "For the visa you need level B2 from bachelor's level, and B1 below. Universities often ask for more: IELTS 6.5 or equivalent.",
    partnerSchoolsFr:
      "Aucune école partenaire KPB au Royaume-Uni pour l'instant : les établissements du catalogue y figurent à titre d'information.",
    partnerSchoolsEn:
      'No KPB partner school in the United Kingdom yet: the institutions in the catalogue are listed for information.',
    scholarshipsSectionFr:
      "Chevening finance un master d'un an, mais les candidatures pour la rentrée 2027 sont closes. En Afrique, les bourses GREAT ne concernent que l'Égypte, le Ghana, le Kenya et le Nigeria. Certaines universités ont aussi leurs propres bourses.",
    scholarshipsSectionEn:
      "Chevening funds a one-year master's, but applications for the 2027 intake are closed. In Africa, GREAT scholarships cover only Egypt, Ghana, Kenya and Nigeria. Some universities also have their own scholarships.",
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier au Royaume-Uni.',
    whatsAppPrefillEn: 'Hello KPB, I want to study in the UK.',
    mvpNoteFr:
      "Nationalités camerounaise et soudanaise : depuis le 26 mars 2026, le Royaume-Uni refuse les demandes de visa étudiant déposées depuis l'étranger, sans date de fin annoncée. Parle à un conseiller KPB avant de payer quoi que ce soit.",
    mvpNoteEn:
      'Cameroonian and Sudanese nationals: since 26 March 2026 the UK has been refusing student visa applications made from abroad, with no end date announced. Talk to a KPB advisor before paying anything.',
    tuitionRangeFr: '9 000 – 38 000 GBP / an',
    tuitionRangeEn: 'GBP 9,000 – 38,000 / year',
    livingCostRangeFr: '1 203 – 1 570 GBP / mois',
    livingCostRangeEn: 'GBP 1,203 – 1,570 / month',
    visaOverviewFr:
      "Student visa, à demander avec le CAS de ton établissement.\n\nFrais : 558 £ de visa, plus la santé, 776 £ par année de visa, à payer en une fois avec la demande. Le visa dure plus longtemps que les cours : pour un master d'un an, compte 1 164 £ de santé.\n\nArgent à prouver, en plus des frais de scolarité restant dus : 1 570 £ par mois à Londres ou 1 203 £ ailleurs, pour 9 mois au plus. La somme doit rester au moins 28 jours de suite sur le compte, et ces 28 jours doivent finir 31 jours au plus avant ta demande.\n\nUn test de tuberculose est exigé dans toute l'Afrique de l'Ouest et l'Afrique centrale. Sans centre agréé dans ton pays, il faut le passer dans un autre.\n\nTa famille ne peut te rejoindre que pour un doctorat, un master de recherche ou des études de plus de 6 mois financées par un gouvernement.",
    visaOverviewEn:
      "Student visa, to request with the CAS from your institution.\n\nFees: £558 for the visa, plus healthcare at £776 per year of visa, paid all at once with your application. The visa lasts longer than the course: for a one-year master's, allow £1,164 for healthcare.\n\nMoney to show, on top of any tuition still due: £1,570 a month in London or £1,203 elsewhere, for up to 9 months. The money must stay in the account for at least 28 days in a row, and those 28 days must end no more than 31 days before you apply.\n\nA tuberculosis test is required across West and Central Africa. If your country has no approved centre, you must take it in another one.\n\nYour family can only join you for a PhD, a research master's, or a course of more than 6 months sponsored by a government.",
    admissionDifficultyFr: 'Haute',
    admissionDifficultyEn: 'High',
    popularFieldIds: ['business', 'computer_science'],
    quiz: {
      questions: [levelQuestion, diplomaQuestion, englishQuestion, budgetQuestion],
      verdicts: defaultVerdicts(
        'Royaume-Uni',
        'UK',
        ['can', 'esp'],
        'au Royaume-Uni',
        'in the UK',
      ),
    },
  },
  {
    id: 'esp',
    code: 'ESP',
    lastVerifiedAt: '2026-12-24',
    sourceUrl:
      'https://www.inclusion.gob.es/web/migraciones/w/estancia-por-estudios',
    flagEmoji: '🇪🇸',
    displayOrder: 9,
    nameFr: 'Espagne',
    nameEn: 'Spain',
    taglineFr: 'Programmes internationaux à Madrid',
    taglineEn: 'International programs in Madrid',
    nextIntakeLabelFr: 'Septembre 2027',
    nextIntakeLabelEn: 'September 2027',
    mainLanguageFr: 'Anglais / Espagnol',
    mainLanguageEn: 'English / Spanish',
    whyStudyFr: 'Qualité de vie méditerranéenne.',
    whyStudyEn: 'Mediterranean quality of life.',
    marketingDescriptionFr: 'Schiller Madrid — partenaire KPB.',
    marketingDescriptionEn: 'Schiller Madrid — KPB partner.',
    whyStudyBulletsFr: ['Programmes anglophones', 'Vie étudiante dynamique'],
    whyStudyBulletsEn: ['English programs', 'Vibrant student life'],
    howItWorksFr:
      "Obtiens ton admission et paie l'inscription demandée · Demande ton visa national d'études au moins deux mois avant la rentrée · Prépare ton logement · Si tes études durent plus de 180 jours, demande ta carte d'étranger (TIE) dans le mois qui suit ton arrivée",
    howItWorksEn:
      'Get your admission and pay the enrolment fee requested · Apply for your national study visa at least two months before the start · Prepare your housing · If your studies last more than 180 days, apply for your foreigner identity card (TIE) within a month of arriving',
    costsOverviewFr:
      'Schiller Madrid : 15 420 à 20 700 € par an. Dans le public, les frais sont plus bas mais varient selon la région et la nationalité. Argent à prouver pour le visa : 600 € par mois, le montant de référence espagnol (IPREM) en 2026.',
    costsOverviewEn:
      "Schiller Madrid: €15,420 to €20,700 a year. Public universities charge less, but fees vary by region and nationality. Money to show for the visa: €600 a month, Spain's reference amount (IPREM) in 2026.",
    languageSectionFr: 'Programmes anglophones Schiller — IELTS recommandé.',
    languageSectionEn: 'Schiller English programs — IELTS recommended.',
    partnerSchoolsFr: 'Schiller Madrid.',
    partnerSchoolsEn: 'Schiller Madrid.',
    scholarshipsSectionFr: 'Aides partenaires selon dossier.',
    scholarshipsSectionEn: 'Partner aid depending on file.',
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier en Espagne.',
    whatsAppPrefillEn: 'Hello KPB, I want to study in Spain.',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '15 420 – 20 700 € / an',
    tuitionRangeEn: '€15,420 – 20,700 / year',
    livingCostRangeFr: '700 – 1 100 € / mois',
    livingCostRangeEn: '€700 – 1,100 / month',
    visaOverviewFr:
      "Au-delà de 90 jours d'études, il faut un visa national d'études, et non un visa Schengen. Demande-le au moins deux mois avant le début des cours.\n\nTu dois prouver 600 € par mois, en plus des frais de scolarité. C'est le montant de référence espagnol (IPREM) en 2026.\n\nIl faut aussi une assurance santé, un certificat médical et, au-delà de 180 jours, un extrait de casier judiciaire.",
    visaOverviewEn:
      "For studies longer than 90 days you need a national study visa, not a Schengen visa. Apply at least two months before the course starts.\n\nYou must show €600 a month, on top of tuition. This is Spain's reference amount (IPREM) in 2026.\n\nYou also need health insurance, a medical certificate and, beyond 180 days, a criminal record certificate.",
    admissionDifficultyFr: 'Moyenne',
    admissionDifficultyEn: 'Medium',
    popularFieldIds: ['business'],
    quiz: {
      questions: [levelQuestion, diplomaQuestion, englishQuestion, budgetQuestion],
      verdicts: defaultVerdicts('Espagne', 'Spain', ['fra', 'mar']),
    },
  },
  {
    // Belgique francophone (Fédération Wallonie-Bruxelles) — ajoutée le
    // 12/11/2026 avec les universités NON partenaires UCLouvain, ULiège, ULB et
    // UNamur (`import:europe`). Créée en base par cet import si elle manque,
    // jamais réécrite. Faits relevés le 12/11/2026, un fait = une URL :
    // backend/scripts/data/europe-2027.sources.md, section « Pays ».
    id: 'bel',
    code: 'BEL',
    lastVerifiedAt: '2026-12-24',
    sourceUrl:
      'https://www.studyinbelgium.be/en/bachelors-degree-studies-french-speaking-belgium-admission-and-enrolment-conditions',
    flagEmoji: '🇧🇪',
    displayOrder: 10,
    nameFr: 'Belgique',
    nameEn: 'Belgium',
    taglineFr: 'Universités publiques en français, frais réduits pour de nombreux pays africains',
    taglineEn: 'French-taught public universities, reduced fees for many African countries',
    nextIntakeLabelFr: 'Septembre 2027',
    nextIntakeLabelEn: 'September 2027',
    mainLanguageFr: 'Français (Wallonie et Bruxelles)',
    mainLanguageEn: 'French (Wallonia and Brussels)',
    whyStudyFr:
      "Des universités publiques reconnues qui enseignent en français, et des droits d'inscription de 1 194 EUR par an pour les étudiants de nombreux pays d'Afrique francophone.",
    whyStudyEn:
      'Recognised public universities teaching in French, and tuition of EUR 1,194 a year for students from many French-speaking African countries.',
    marketingDescriptionFr:
      "KPB n'est pas partenaire des universités belges : tu candidates directement auprès d'elles. KPB peut t'aider à préparer ton dossier, ton équivalence et ton visa.",
    marketingDescriptionEn:
      'KPB is not a partner of Belgian universities: you apply directly to them. KPB can help you prepare your file, your equivalence and your visa.',
    whyStudyBulletsFr: [
      'Études en français',
      '1 194 EUR/an pour les pays des annexes ARES (Sénégal, Cameroun, Côte d\'Ivoire…)',
      '20 h de travail par semaine pendant les cours',
      '12 mois après le diplôme pour chercher un emploi',
    ],
    whyStudyBulletsEn: [
      'Study in French',
      'EUR 1,194/year for countries listed by ARES (Senegal, Cameroon, Côte d\'Ivoire…)',
      '20 hours of work a week during term',
      '12 months after graduating to look for a job',
    ],
    howItWorksFr:
      "Demande l'équivalence de ton diplôme (Fédération Wallonie-Bruxelles), bien avant la date limite du 15 juillet 2027 · Dépose ta demande d'admission à l'université, souvent avant le 31 mars hors UE · Rassemble ta preuve de moyens · Paie la redevance, puis demande ton visa D · Prépare ton arrivée",
    howItWorksEn:
      'Apply for the equivalence of your diploma (Wallonia-Brussels Federation), well before the 15 July 2027 deadline · Apply to the university, often by 31 March for non-EU applicants · Gather your proof of means · Pay the contribution fee, then apply for your D visa · Prepare your arrival',
    costsOverviewFr:
      "À l'université en 2026-2027 : 5 369 EUR/an hors UE (1 194 EUR + contribution de 4 175 EUR), ou 1 194 EUR/an pour les pays d'une liste officielle : demande à l'université si le tien y figure. Preuve de moyens : 1 062 EUR par mois (12 744 EUR par an). Redevance de visa : 251 EUR en 2026 dans le public.",
    costsOverviewEn:
      'At university in 2026-2027: EUR 5,369/year outside the EU (EUR 1,194 + EUR 4,175 contribution), or EUR 1,194/year for countries on an official list: ask the university whether yours is on it. Proof of means: EUR 1,062 a month (EUR 12,744 a year). Visa contribution fee: EUR 251 in 2026 for public institutions.',
    languageSectionFr:
      "Cours en français. Pour commencer une licence (« bachelier » en Belgique), aucun test de français n'est exigé. Exception : les études pour devenir enseignant demandent le niveau B2, sauf si le français est ta langue maternelle ou une langue officielle de ton pays.\n\nEn master, vérifie la règle de l'université. Certains masters sont en anglais.",
    languageSectionEn:
      "Courses in French. No French test is required to start a bachelor's degree. Exception: teacher training requires level B2, unless French is your mother tongue or an official language of your country.\n\nFor a master's, check the university's rule. Some master's are in English.",
    partnerSchoolsFr: 'Aucune école partenaire KPB en Belgique : UCLouvain, ULiège, ULB et UNamur sont au catalogue à titre d\'information.',
    partnerSchoolsEn: 'No KPB partner school in Belgium: UCLouvain, ULiège, ULB and UNamur are in the catalogue for information.',
    scholarshipsSectionFr: 'Bourses ARES et Wallonie-Bruxelles International possibles — voir le module Bourses.',
    scholarshipsSectionEn: 'ARES and Wallonia-Brussels International scholarships may apply — see Scholarships.',
    whatsAppPrefillFr: 'Bonjour KPB, je veux étudier en Belgique. Pouvez-vous m\'aider ?',
    whatsAppPrefillEn: 'Hello KPB, I want to study in Belgium. Can you help?',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '1 194 – 5 369 € / an',
    tuitionRangeEn: '€1,194 – 5,369 / year',
    livingCostRangeFr: '1 000 – 1 300 € / mois',
    livingCostRangeEn: '€1,000 – 1,300 / month',
    visaOverviewFr:
      "Visa D études. Le dossier demande : lettre d'admission, équivalence, preuve de moyens de 1 062 € par mois, assurance maladie, certificat médical et, à partir de 18 ans, extrait de casier judiciaire de moins de six mois.\n\nAvant de le déposer, tu dois payer une redevance : 251 € en 2026 pour un établissement public, 242 € pour un établissement privé. Elle change chaque 1er janvier et n'est pas remboursée si le visa est refusé.",
    visaOverviewEn:
      'D study visa. The file requires: admission letter, equivalence, proof of means of €1,062 a month, health insurance, medical certificate and, from age 18, a criminal record extract less than six months old.\n\nBefore you submit it, you must pay a contribution fee: €251 in 2026 for a public institution, €242 for a private one. It changes every 1 January and is not refunded if the visa is refused.',
    admissionDifficultyFr: 'Moyenne',
    admissionDifficultyEn: 'Medium',
    popularFieldIds: ['engineering', 'business', 'computer_science'],
    quiz: {
      questions: [
        levelQuestion,
        diplomaQuestion,
        q(
          'q3_french_level',
          'Quel est ton niveau de français ?',
          'What is your French level?',
          [
            ['native', 'Français langue officielle / d\'études', 'French is my official or school language'],
            ['b2', 'B2 ou plus (certifié)', 'B2 or above (certified)'],
            ['basic', 'Moins de B2', 'Below B2'],
          ],
        ),
        q(
          'q4_means',
          'Peux-tu prouver 1 062 € de ressources par mois (garant ou compte bloqué) ?',
          'Can you prove €1,062 of means per month (sponsor or blocked account)?',
          [
            ['yes_easily', 'Oui, sans problème', 'Yes, easily'],
            ['yes_difficult', 'Oui, mais tendu', 'Yes, but tight'],
            ['no', 'Non', 'No'],
          ],
        ),
      ],
      verdicts: defaultVerdicts('Belgique', 'Belgium', ['fra', 'can']),
    },
  },
];
