// Le texte des fiches pays tel que la production le servait le 24/12/2026
// (lecture publique de l'API), pour les seuls champs que la correction du même
// jour remplace. C'est la GARDE de country-copy-fix.ts : un champ n'est réécrit
// que s'il porte encore ce texte, mot pour mot. Ne pas « corriger » ce fichier :
// il décrit l'ancien texte, fautes comprises.
export const TEXTES_SERVIS_2026_12_24: Readonly<
  Record<string, Readonly<Record<string, string | readonly string[] | null>>>
> = {
  fra: {
    nextIntakeLabelFr: 'Septembre 2026',
    nextIntakeLabelEn: 'September 2026',
    whyStudyBulletsFr: [
      "Plus de 250 ans d'excellence académique",
      'Frais privés accessibles (5 000 à 18 000 € / an)',
      'Coût de la vie ~ 1 000 € / mois',
      "Visa post-études Talent / APS jusqu'à 12 mois",
    ],
    whyStudyBulletsEn: [
      '250+ years of academic excellence',
      'Accessible private fees (€5,000–18,000/year)',
      'Living costs ~ €1,000/month',
      'Post-study Talent visa up to 12 months',
    ],
    howItWorksFr:
      "1. Quiz d'éligibilité · 2. Choix école privée partenaire · 3. Dossier admission · 4. Visa long séjour · 5. Logement & arrivée avec KPB.",
    howItWorksEn:
      '1. Eligibility quiz · 2. Pick a partner school · 3. Admission file · 4. Long-stay visa · 5. Housing & arrival with KPB.',
    costsOverviewFr:
      'Scolarité : 5 000–18 000 €/an selon école. Vie : 800–1 200 €/mois. Preuve de fonds visa : minimum 7 380 €/an.',
    costsOverviewEn:
      'Tuition: €5,000–18,000/year. Living: €800–1,200/month. Visa funds: min €7,380/year.',
    languageSectionFr:
      'DELF/DALF/TCF B2 pour programmes francophones. IELTS 6.5+ ou TOEFL iBT 85+ pour programmes anglophones.',
    languageSectionEn:
      'DELF/DALF/TCF B2 for French tracks. IELTS 6.5+ or TOEFL iBT 85+ for English tracks.',
    partnerSchoolsFr:
      "OMNES Education (ECE, ESCE, INSEEC, Sup de Pub), ICN, Schiller Paris, IGENSIA — 747 programmes disponibles dans l'app.",
    partnerSchoolsEn:
      'OMNES Education (ECE, ESCE, INSEEC, Sup de Pub), ICN, Schiller Paris, IGENSIA — 747 programs in-app.',
    tuitionRangeFr: '5 000 – 18 000 € / an',
    tuitionRangeEn: '€5,000 – 18,000 / year',
    visaOverviewFr: 'Visa long séjour étudiant après admission confirmée.',
    visaOverviewEn: 'Long-stay student visa after confirmed admission.',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
    sourceUrl: 'https://www.campusfrance.org/en',
  },
  deu: {
    taglineFr: 'Universités publiques quasi gratuites + parcours langue KPB',
    taglineEn: 'Near-free public universities + KPB language track',
    nextIntakeLabelFr: 'Septembre 2026',
    nextIntakeLabelEn: 'September 2026',
    whyStudyFr: 'Excellence en ingénierie et frais de scolarité très bas.',
    whyStudyEn: 'Engineering excellence and very low tuition.',
    whyStudyBulletsFr: [
      'Études quasi gratuites (0–1 500 €/an)',
      'Excellence ingénierie & informatique',
      "Visa recherche d'emploi 18 mois",
    ],
    whyStudyBulletsEn: [
      'Near-free tuition (€0–1,500/year)',
      'Engineering & IT excellence',
      '18-month job-search visa',
    ],
    howItWorksFr:
      'Parcours langue → Admission université → Compte bloqué → Visa → Arrivée.',
    howItWorksEn:
      'Language track → University admission → Blocked account → Visa → Arrival.',
    costsOverviewFr:
      'Scolarité publique : 0–1 500 €/an. Compte bloqué ~ 11 904 €. Parcours langue KPB : 9 500 €.',
    costsOverviewEn:
      'Public tuition: €0–1,500/year. Blocked account ~€11,904. KPB language track: €9,500.',
    languageSectionFr:
      'B2/C1 allemand ou programmes 100 % anglais selon filière.',
    languageSectionEn:
      'German B2/C1 or 100% English programs depending on track.',
    scholarshipsSectionFr: 'Bourses DAAD et programmes régionaux possibles.',
    scholarshipsSectionEn: 'DAAD and regional programs may apply.',
    tuitionRangeFr: '0 – 1 500 € / an',
    tuitionRangeEn: '€0 – 1,500 / year',
    livingCostRangeFr: '900 – 1 100 € / mois',
    livingCostRangeEn: '€900 – 1,100 / month',
    visaOverviewFr: 'Compte bloqué + visa national requis.',
    visaOverviewEn: 'Blocked account + national visa required.',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
    sourceUrl: 'https://www.daad.de/en/studying-in-germany/',
  },
  usa: {
    nextIntakeLabelFr: 'Septembre 2026',
    nextIntakeLabelEn: 'September 2026',
    marketingDescriptionFr:
      'Programmes Schiller Tampa et universités partenaires KPB.',
    marketingDescriptionEn:
      'Schiller Tampa programs and KPB partner universities.',
    whyStudyBulletsFr: [
      'OPT 12–36 mois',
      'Campus modernes',
      'Programmes STEM',
    ],
    whyStudyBulletsEn: [
      'OPT 12–36 months',
      'Modern campuses',
      'STEM programs',
    ],
    howItWorksFr: 'Admission → I-20 → Visa F-1 → Arrivée campus.',
    howItWorksEn: 'Admission → I-20 → F-1 visa → Campus arrival.',
    costsOverviewFr:
      'Scolarité : 15 000–50 000 €/an. Vie : 1 000–1 400 €/mois.',
    costsOverviewEn:
      'Tuition: €15,000–50,000/year. Living: €1,000–1,400/month.',
    languageSectionFr: 'TOEFL iBT 80+ ou IELTS 6.5+ recommandés.',
    languageSectionEn: 'TOEFL iBT 80+ or IELTS 6.5+ recommended.',
    partnerSchoolsFr: 'Schiller Tampa et réseau partenaires KPB.',
    partnerSchoolsEn: 'Schiller Tampa and KPB partner network.',
    scholarshipsSectionFr: 'Merit-based scholarships selon établissement.',
    scholarshipsSectionEn: 'Merit-based scholarships per institution.',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '15 000 – 50 000 € / an',
    tuitionRangeEn: '€15,000 – 50,000 / year',
    livingCostRangeFr: '1 000 – 1 400 € / mois',
    livingCostRangeEn: '€1,000 – 1,400 / month',
    visaOverviewFr: 'Visa F-1 après I-20.',
    visaOverviewEn: 'F-1 visa after I-20.',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
  },
  can: {
    nextIntakeLabelFr: 'Janvier 2027',
    nextIntakeLabelEn: 'January 2027',
    marketingDescriptionFr: 'Bourse McCall MacBain en avant-plan au lancement.',
    marketingDescriptionEn: 'McCall MacBain scholarship highlighted at launch.',
    whyStudyBulletsFr: [
      "PGWP jusqu'à 3 ans",
      'Sécurité & qualité de vie',
    ],
    whyStudyBulletsEn: [
      'PGWP up to 3 years',
      'Safety & quality of life',
    ],
    howItWorksFr: "Admission → Permis d'études → Arrivée.",
    howItWorksEn: 'Admission → Study permit → Arrival.',
    costsOverviewFr: 'Scolarité : 7 000–25 000 €/an.',
    costsOverviewEn: 'Tuition: €7,000–25,000/year.',
    languageSectionFr: 'IELTS 6.5+ ou équivalent selon province.',
    languageSectionEn: 'IELTS 6.5+ or equivalent depending on province.',
    partnerSchoolsFr: 'Réseau en expansion — KPB complète les partenaires.',
    partnerSchoolsEn: 'Expanding network — KPB adds partners.',
    scholarshipsSectionFr:
      'McCall MacBain Scholarship (McGill) — voir module Bourses.',
    scholarshipsSectionEn:
      'McCall MacBain Scholarship (McGill) — see Scholarships.',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '7 000 – 25 000 € / an',
    tuitionRangeEn: '€7,000 – 25,000 / year',
    livingCostRangeFr: '900 – 1 300 € / mois',
    livingCostRangeEn: '€900 – 1,300 / month',
    visaOverviewFr: "Permis d'études + options post-diplôme.",
    visaOverviewEn: 'Study permit + post-graduation options.',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
    sourceUrl: 'https://www.educanada.ca/index.aspx?lang=eng',
  },
  mar: {
    nextIntakeLabelFr: 'Septembre 2026',
    nextIntakeLabelEn: 'September 2026',
    marketingDescriptionFr: 'ISMAGI et ESA Casablanca — partenaires KPB.',
    marketingDescriptionEn: 'ISMAGI and ESA Casablanca — KPB partners.',
    howItWorksFr: 'Quiz → Choix école → Dossier → Inscription.',
    howItWorksEn: 'Quiz → School choice → File → Enrollment.',
    costsOverviewFr: 'Scolarité : 2 500–6 000 €/an. Vie : 300–550 €/mois.',
    costsOverviewEn: 'Tuition: €2,500–6,000/year. Living: €300–550/month.',
    partnerSchoolsFr: 'ISMAGI, ESA Casablanca.',
    partnerSchoolsEn: 'ISMAGI, ESA Casablanca.',
    scholarshipsSectionFr: 'Aides locales possibles selon établissement.',
    scholarshipsSectionEn: 'Local aid may apply per institution.',
    tuitionRangeFr: '2 500 – 6 000 € / an',
    tuitionRangeEn: '€2,500 – 6,000 / year',
    livingCostRangeFr: '300 – 550 € / mois',
    livingCostRangeEn: '€300 – 550 / month',
    visaOverviewFr: 'Visa étudiant selon nationalité.',
    visaOverviewEn: 'Student visa depending on nationality.',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
    sourceUrl: 'https://www.amci.ma/cooperation-academique',
  },
  tur: {
    nextIntakeLabelFr: 'Septembre 2026',
    nextIntakeLabelEn: 'September 2026',
    howItWorksFr: 'Admission → Visa étudiant → Logement.',
    howItWorksEn: 'Admission → Student visa → Housing.',
    costsOverviewFr: 'Scolarité : 4 000–12 000 €/an.',
    costsOverviewEn: 'Tuition: €4,000–12,000/year.',
    languageSectionFr: 'Programmes anglophones disponibles (IELTS recommandé).',
    languageSectionEn: 'English programs available (IELTS recommended).',
    scholarshipsSectionFr: 'Bourses partielles BAU possibles.',
    scholarshipsSectionEn: 'Partial BAU scholarships possible.',
    tuitionRangeFr: '4 000 – 12 000 € / an',
    tuitionRangeEn: '€4,000 – 12,000 / year',
    livingCostRangeFr: '400 – 700 € / mois',
    livingCostRangeEn: '€400 – 700 / month',
    visaOverviewFr: 'Visa étudiant standard.',
    visaOverviewEn: 'Standard student visa.',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
    sourceUrl: 'https://www.turkiyeburslari.gov.tr/',
  },
  are: {
    nextIntakeLabelFr: 'Septembre 2026',
    nextIntakeLabelEn: 'September 2026',
    marketingDescriptionFr: 'GBS Dubai — partenaire KPB.',
    marketingDescriptionEn: 'GBS Dubai — KPB partner.',
    howItWorksFr: 'Admission → Visa sponsorisé école → Arrivée.',
    howItWorksEn: 'Admission → School-sponsored visa → Arrival.',
    costsOverviewFr: 'Scolarité : 6 000–12 000 €/an.',
    costsOverviewEn: 'Tuition: €6,000–12,000/year.',
    languageSectionFr: 'Anglais B2 minimum.',
    languageSectionEn: 'English B2 minimum.',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '6 000 – 12 000 € / an',
    tuitionRangeEn: '€6,000 – 12,000 / year',
    livingCostRangeFr: '900 – 1 400 € / mois',
    livingCostRangeEn: '€900 – 1,400 / month',
    visaOverviewFr: "Visa étudiant sponsorisé par l'établissement.",
    visaOverviewEn: 'Institution-sponsored student visa.',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
    sourceUrl:
      'https://u.ae/en/information-and-services/education/higher-education',
  },
  gbr: {
    nextIntakeLabelFr: 'Janvier 2027',
    nextIntakeLabelEn: 'January 2027',
    marketingDescriptionFr:
      'Fiche propre UK — réseau partenaires en expansion.',
    marketingDescriptionEn: 'Dedicated UK profile — expanding partner network.',
    whyStudyBulletsFr: [
      'Graduate Route 2 ans',
      'Excellence recherche',
    ],
    whyStudyBulletsEn: [
      '2-year Graduate Route',
      'Research excellence',
    ],
    howItWorksFr: 'Admission → CAS → Student visa → Arrivée.',
    howItWorksEn: 'Admission → CAS → Student visa → Arrival.',
    costsOverviewFr: 'Scolarité : 13 000–35 000 €/an.',
    costsOverviewEn: 'Tuition: €13,000–35,000/year.',
    languageSectionFr: 'IELTS 6.5+ ou équivalent.',
    languageSectionEn: 'IELTS 6.5+ or equivalent.',
    partnerSchoolsFr: "Réseau en cours d'intégration KPB.",
    partnerSchoolsEn: 'KPB network expanding.',
    scholarshipsSectionFr: 'Chevening et bourses universitaires possibles.',
    scholarshipsSectionEn: 'Chevening and university scholarships possible.',
    mvpNoteFr: '',
    mvpNoteEn: '',
    tuitionRangeFr: '13 000 – 35 000 € / an',
    tuitionRangeEn: '€13,000 – 35,000 / year',
    livingCostRangeFr: '1 000 – 1 600 € / mois',
    livingCostRangeEn: '€1,000 – 1,600 / month',
    visaOverviewFr: 'Student visa UK (CAS).',
    visaOverviewEn: 'UK student visa (CAS).',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
  },
  esp: {
    nextIntakeLabelFr: 'Septembre 2026',
    nextIntakeLabelEn: 'September 2026',
    howItWorksFr: 'Admission → Visa Schengen → Logement.',
    howItWorksEn: 'Admission → Schengen visa → Housing.',
    costsOverviewFr: 'Scolarité : 15 000–20 000 €/an.',
    costsOverviewEn: 'Tuition: €15,000–20,000/year.',
    tuitionRangeFr: '15 000 – 20 000 € / an',
    tuitionRangeEn: '€15,000 – 20,000 / year',
    visaOverviewFr: 'Visa étudiant Schengen.',
    visaOverviewEn: 'Schengen student visa.',
    lastVerifiedAt: '2026-06-26T00:00:00.000Z',
    sourceUrl: 'https://www.studyinspain.info/en',
  },
  bel: {
    howItWorksFr:
      "Équivalence du diplôme (Fédération Wallonie-Bruxelles) → Demande d'admission à l'université (souvent avant le 31 mars pour les candidats hors UE) → Preuve de moyens → Visa D → Arrivée.",
    howItWorksEn:
      'Diploma equivalence (Wallonia-Brussels Federation) → University application (often by 31 March for non-EU applicants) → Proof of means → D visa → Arrival.',
    costsOverviewFr:
      "Droits 2026-2027 : 5 369 EUR/an hors UE (1 194 EUR + contribution de 4 175 EUR) ; 1 194 EUR/an pour les pays des annexes 1 à 3 de l'ARES. Preuve de moyens : 1 062 EUR par mois (12 744 EUR par an).",
    costsOverviewEn:
      'Tuition 2026-2027: EUR 5,369/year outside the EU (EUR 1,194 + EUR 4,175 contribution); EUR 1,194/year for countries in ARES annexes 1 to 3. Proof of means: EUR 1,062 a month (EUR 12,744 a year).',
    languageSectionFr:
      'Cours en français : niveau B2 en général (DELF, DALF, TEF ou TCF), dispense possible si le français est langue officielle de ton pays. Certains masters sont en anglais.',
    languageSectionEn:
      "Courses in French: usually B2 level (DELF, DALF, TEF or TCF), with possible exemption if French is an official language of your country. Some master's are in English.",
    visaOverviewFr:
      "Visa D études : lettre d'admission, équivalence, preuve de moyens de 1 062 € par mois, certificat médical.",
    visaOverviewEn:
      'D study visa: admission letter, equivalence, proof of means of €1,062 a month, medical certificate.',
    lastVerifiedAt: '2026-11-12T00:00:00.000Z',
    sourceUrl:
      'https://www.studyinbelgium.be/en/how-much-does-it-cost-live-and-study-french-speaking-belgium',
  },
  senegal: {
    nextIntakeLabelFr: 'Rentrée septembre 2026',
    nextIntakeLabelEn: 'September 2026 intake',
    howItWorksFr: '',
    howItWorksEn: '',
    tuitionRangeFr: '800 000 – 2 500 000 XOF/an (indicatif)',
    tuitionRangeEn: 'XOF 800,000 – 2,500,000/yr (indicative)',
    visaOverviewFr:
      'Pas de visa étudiant requis pour les ressortissants de la CEDEAO ; titre de séjour selon la nationalité.',
    visaOverviewEn:
      'No student visa required for ECOWAS nationals; residence permit depending on nationality.',
    lastVerifiedAt: null,
    sourceUrl: null,
  },
};

/// Même garde pour les textes du quiz d'éligibilité, qui vivent dans deux
/// colonnes JSON. Clé : `questions.<id>.<champ>` ou `verdicts.<verdict>.<champ>`.
export const QUIZ_SERVIS_2026_12_24: Readonly<
  Record<string, Readonly<Record<string, string>>>
> = {
  fra: {
    'questions.q7_financial_proof.textFr':
      "Peux-tu prouver des fonds d'au moins 7 380 € ?",
    'questions.q7_financial_proof.textEn':
      'Can you prove funds of at least €7,380?',
  },
  usa: {
    'verdicts.eligible.titleFr': '🎉 Tu es éligible !',
    'verdicts.eligible.titleEn': '🎉 You are eligible!',
    'verdicts.eligible.messageFr':
      "Excellent profil pour étudier en USA. Lance ta demande d'accompagnement avec KPB.",
    'verdicts.eligible.messageEn':
      'Strong profile to study in USA. Start your support request with KPB.',
    'verdicts.eligible_with_conditions.messageFr':
      "Tu peux avancer vers ce pays mais quelques points sont à optimiser. Un conseiller KPB t'explique comment.",
    'verdicts.eligible_with_conditions.messageEn':
      'You can pursue this destination but a few points need work. A KPB advisor will guide you.',
  },
  can: {
    'verdicts.eligible.messageFr':
      "Excellent profil pour étudier en Canada. Lance ta demande d'accompagnement avec KPB.",
  },
  mar: {
    'verdicts.eligible.messageFr':
      "Excellent profil pour étudier en Maroc. Lance ta demande d'accompagnement avec KPB.",
  },
  are: {
    'verdicts.eligible.messageFr':
      "Excellent profil pour étudier en EAU. Lance ta demande d'accompagnement avec KPB.",
    'verdicts.eligible.messageEn':
      'Strong profile to study in UAE. Start your support request with KPB.',
  },
  gbr: {
    'verdicts.eligible.messageFr':
      "Excellent profil pour étudier en Royaume-Uni. Lance ta demande d'accompagnement avec KPB.",
    'verdicts.eligible.messageEn':
      'Strong profile to study in UK. Start your support request with KPB.',
  },
};
