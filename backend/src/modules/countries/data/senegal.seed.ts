// Le Sénégal n'est pas dans M5_COUNTRY_SEEDS : il vient du « catalogue unique »
// (scripts/seed-catalogue-unique.ts, qui ne le crée que s'il manque). Son texte
// vit ici pour que la correction ciblée en base (country-copy-fix.ts) et le seed
// lisent la même source.
export const SENEGAL_COUNTRY = {
  code: 'SN',
  flagEmoji: '🇸🇳',
  nameFr: 'Sénégal',
  nameEn: 'Senegal',
  taglineFr: 'Étudier près de chez soi, dans un hub francophone en pleine croissance',
  taglineEn: 'Study close to home, in a fast-growing Francophone hub',
  nextIntakeLabelFr: 'Septembre 2027',
  nextIntakeLabelEn: 'September 2027',
  mainLanguageFr: 'Français',
  mainLanguageEn: 'French',
  whyStudyFr:
    "Le Sénégal abrite un secteur privé de l'enseignement supérieur dynamique, surtout à Dakar, avec des écoles de management, de technologie et de communication reconnues dans la sous-région.",
  whyStudyEn:
    'Senegal has a dynamic private higher-education sector, especially in Dakar, with management, technology and communication schools well known across the region.',
  marketingDescriptionFr:
    "Une option d'études de qualité, proche culturellement et financièrement accessible, idéale pour démarrer un parcours avant une éventuelle mobilité internationale.",
  marketingDescriptionEn:
    'A quality study option that is culturally close and financially accessible — ideal to start a path before a possible international move.',
  whyStudyBulletsFr: [
    'Proximité géographique et culturelle',
    'Frais de scolarité abordables en zone XOF',
    'Écoles privées orientées employabilité',
  ],
  whyStudyBulletsEn: [
    'Geographic and cultural proximity',
    'Affordable tuition in the XOF zone',
    'Employability-focused private schools',
  ],
  howItWorksFr:
    "Vérifie sur anaqsup.sn, le site de l'agence publique qui évalue les écoles, que la tienne a un avis favorable · Envoie ton dossier ou passe le concours, selon l'école · Confirme ton inscription · Avant de partir, demande un extrait de casier judiciaire et un extrait de naissance : le jour où tu demanderas ta carte d'étranger, le premier devra dater de moins de 3 mois et le second de moins de 6 mois · Après ton arrivée, demande ta carte d'identité d'étranger, avec un certificat médical de moins de 3 mois, ton certificat d'inscription et une attestation de prise en charge ou de bourse de l'ambassade de ton pays",
  howItWorksEn:
    "Check on anaqsup.sn, the site of the public agency that evaluates schools, that yours has a favourable opinion · Send your file or take the entrance exam, depending on the school · Confirm your enrolment · Before you leave, get a criminal record extract and a birth certificate extract: on the day you apply for your foreigner ID card, the first must be less than 3 months old and the second less than 6 months old · After you arrive, apply for your foreigner ID card, with a medical certificate less than 3 months old, your proof of enrolment and a certificate of financial support or scholarship from your country's embassy",
  costsOverviewFr:
    'Frais de scolarité et coût de la vie nettement inférieurs aux destinations européennes ou nord-américaines.',
  costsOverviewEn:
    'Tuition and living costs are well below European or North American destinations.',
  languageSectionFr: 'Enseignement majoritairement en français ; quelques programmes en anglais.',
  languageSectionEn: 'Teaching is mostly in French; a few programs are in English.',
  partnerSchoolsFr: '',
  partnerSchoolsEn: '',
  scholarshipsSectionFr: 'Bourses et facilités de paiement selon les établissements (à confirmer).',
  scholarshipsSectionEn: 'Scholarships and payment plans vary by institution (to be confirmed).',
  whatsAppPrefillFr:
    'Bonjour KPB Education, je souhaite être accompagné(e) pour étudier au Sénégal.',
  whatsAppPrefillEn:
    'Hello KPB Education, I would like guidance to study in Senegal.',
  tuitionRangeFr: '600 000 – 2 200 000 XOF / an (indicatif)',
  tuitionRangeEn: 'XOF 600,000 – 2,200,000 / year (indicative)',
  livingCostRangeFr: '100 000 – 250 000 XOF/mois (indicatif)',
  livingCostRangeEn: 'XOF 100,000 – 250,000/month (indicative)',
  visaOverviewFr:
    "Pas de visa pour les ressortissants de la CEDEAO et de la Mauritanie ni, jusqu'à nouvel ordre, pour ceux du Mali, du Burkina Faso et du Niger. Visa obligatoire notamment pour le Cameroun, le Gabon, le Tchad et la RD Congo.\n\nPour étudier, demande ensuite ta carte d'identité d'étranger à la Police des étrangers. Prévois un timbre de 15 000 F CFA et une caution de rapatriement, dont le montant dépend de ton pays. Si tu as la nationalité d'un pays de la CEDEAO, fais-toi confirmer ce qui s'applique à toi.",
  visaOverviewEn:
    'No visa for ECOWAS and Mauritanian nationals nor, until further notice, for nationals of Mali, Burkina Faso and Niger. Visa required for Cameroon, Gabon, Chad and DR Congo, among others.\n\nTo study, then apply for your foreigner ID card at the Police des étrangers. Allow for a XOF 15,000 stamp and a repatriation deposit, whose amount depends on your country. If you are an ECOWAS national, ask which of these apply to you.',
  admissionDifficultyFr: 'Accessible (dossier + niveau requis selon le programme)',
  admissionDifficultyEn: 'Accessible (application + program-specific requirements)',
  popularFieldIds: ['d02', 'd01', 'd06'],
  displayOrder: 50,
  isActive: true,
  lastVerifiedAt: new Date('2026-12-24T00:00:00.000Z'),
  sourceUrl: 'https://anaqsup.sn/habilitations/',
};
