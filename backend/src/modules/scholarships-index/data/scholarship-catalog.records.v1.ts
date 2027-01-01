import type {
  ScholarshipOfficialSource,
  VerifiedScholarshipCatalogRecord,
} from './scholarship-catalog.types';

/**
 * Date on which the three UWC national-route records below had all five of
 * their official sources re-opened and read page by page (bf.uwc.org,
 * ke.uwc.org, tz.uwc.org and apply.uwc.org). It replaces the initial
 * 2026-07-16 review wave, which the validator's 30-day ceiling retires on
 * 15 August 2026.
 *
 * `checkedAt` is passed explicitly to every source rather than defaulted, so a
 * later wave that re-reads only one committee's pages cannot silently claim a
 * fresh check for the other two.
 */
// Re-vérification aux sources officielles du 29/09/2026 : bf.uwc.org,
// ke.uwc.org et tz.uwc.org relues le même jour (instantanés datés, preuves
// citées page par page). Burkina Faso et Tanzanie inchangés ; Kenya corrigé
// (niveau CBE Grade 10, relevés de tous les semestres, Applicant Information
// Form, dépôt des pièces du 1er au 31 décembre uniquement).
// Relues de nouveau le 24/10/2026 (vague mensuelle) : les trois pages de
// chaque comité sont inchangées, aucune correction.
// Relues le 30/11/2026 (vague mensuelle, docs/catalog-verification-2026-11-30.md) :
// Burkina Faso est ouvert (depuis le 25/10), la Tanzanie publie ses dates 2027
// (1er décembre – 8 janvier), le Kenya est inchangé.
// Burkina Faso, relue le 25/12/2026 : sélection 2027 suspendue par le comité.
// Relues le 01/01/2027 (vague mensuelle, docs/catalog-verification-2027-01-01.md) :
// Burkina Faso toujours suspendu (communiqué du 12/12/2026), Kenya clos le
// 31/12/2026 (entrée 2028 annoncée), Tanzanie ouverte jusqu'au 8 janvier.
// Une heure par comité : l'heure réelle de fin de lecture de sa fiche.
const CHECKED_AT_UWC_BF_2027_01_01 = '2027-01-01T17:55:39.000Z';
const CHECKED_AT_UWC_KE_2027_01_01 = '2027-01-01T17:56:23.000Z';
const CHECKED_AT_UWC_TZ_2027_01_01 = '2027-01-01T17:56:30.000Z';
const VERIFIED_BY = 'KPB Education official-source review';

function officialSource(
  kind: ScholarshipOfficialSource['kind'],
  url: string,
  label: string,
  checkedAt: string,
): ScholarshipOfficialSource {
  return {
    kind,
    url,
    isOfficial: true,
    checkedAt,
    label,
  };
}

/**
 * Records are intentionally inactive/pending after import. Source verification
 * makes them eligible for editorial review; it never publishes them.
 */
export const VERIFIED_SCHOLARSHIP_RECORDS_V1: VerifiedScholarshipCatalogRecord[] = [
  {
    catalogId: 'uwc_burkina_faso_2027_forecast',
    levels: ['secondary'],
    scholarship: {
      id: 'uwc_burkina_faso_2027_forecast',
      nameFr: 'UWC — voie nationale Burkina Faso',
      nameEn: 'UWC — Burkina Faso national route',
      countryId: 'bfa',
      countryNameFr: 'Burkina Faso (placements UWC internationaux)',
      countryNameEn: 'Burkina Faso (international UWC placements)',
      levelEligibleFr: 'Lycée — Seconde à Terminale',
      levelEligibleEn: 'Secondary school — Seconde to Terminale equivalent',
      typeOfFundingFr: 'Aide complète ou partielle selon la place et le besoin financier',
      typeOfFundingEn: 'Full or partial aid depending on placement and financial need',
      fundingType: 'partially_funded',
      applicationRequirement: 'separate_application',
      deadlineLabelFr:
        'Suspendue — le comité national a arrêté la sélection 2027 (communiqué du 12 décembre 2026)',
      deadlineLabelEn:
        'Suspended — the national committee has stopped the 2027 selection (notice of 12 December 2026)',
      descriptionFr:
        'Sélection nationale pour une place dans un établissement UWC et le programme de deux ans du Baccalauréat International, avec une aide complète ou partielle selon le besoin financier. Le comité national a suspendu toutes ses activités au Burkina Faso, y compris la sélection 2027, le temps de régulariser sa situation administrative. Attends un nouveau communiqué sur bf.uwc.org avant de préparer un dossier.',
      descriptionEn:
        'National selection for a place at a UWC school and the two-year International Baccalaureate programme, with full or partial aid depending on financial need. The national committee has suspended all its activities in Burkina Faso, including the 2027 selection, until its administrative situation is in order. Wait for a new notice on bf.uwc.org before preparing an application.',
      advantagesFr: [
        'Placement dans un établissement du réseau international UWC',
        'Cursus résidentiel de deux ans préparant au Baccalauréat International',
        'Aide financière complète ou partielle possible selon le placement et le besoin démontré',
      ],
      advantagesEn: [
        'Placement at a school in the international UWC network',
        'Two-year residential International Baccalaureate curriculum',
        'Possible full or partial financial aid depending on placement and demonstrated need',
      ],
      eligibilityFr: [
        'Être né entre le 1er septembre 2009 et le 31 août 2011 (fenêtre publiée pour la sélection 2027)',
        'Être scolarisé en Seconde, Première ou Terminale, ou avoir récemment achevé ce niveau',
        'Être citoyen burkinabè et résident permanent au Burkina Faso selon la page officielle de la voie nationale',
        'Présenter un bon dossier scolaire et un engagement d’apprentissage au-delà de la classe',
        'Démontrer les valeurs UWC, un impact positif dans sa communauté, de la résilience et de l’adaptabilité',
        'Avoir au moins une base en anglais et la volonté de progresser ; la maîtrise courante n’est pas exigée à la candidature',
        'Ne déposer qu’une seule candidature UWC par année académique',
      ],
      eligibilityEn: [
        'Be born between 1 September 2009 and 31 August 2011 (window published for the 2027 selection)',
        'Be enrolled in Seconde, Première or Terminale equivalent, or have recently completed that stage',
        'Be a Burkinabe citizen and permanent resident in Burkina Faso according to the official national-route page',
        'Show a strong academic record and commitment to learning beyond the classroom',
        'Demonstrate UWC values, positive community impact, resilience and adaptability',
        'Have at least basic English and willingness to improve; fluency is not required when applying',
        'Submit only one UWC application per academic year',
      ],
      keyRequirementsFr: [
        'Formulaire en ligne avec informations personnelles, parcours scolaire, activités et motivations',
        'Essais ou réponses courtes',
        'Références d’enseignants, mentors ou responsables communautaires',
        'Relevés scolaires et autres justificatifs demandés',
        'Autorisation signée du parent ou tuteur légal',
        'Informations financières demandées à tous les candidats, pour déterminer l’aide en cas de nomination',
      ],
      keyRequirementsEn: [
        'Online form with personal details, academic history, activities and motivations',
        'Essays or short responses',
        'References from teachers, mentors or community leaders',
        'Academic transcripts and other requested evidence',
        'Signed permission from a parent or legal guardian',
        'Financial information requested from all applicants, to determine aid if nominated',
      ],
      relatedFieldIds: [],
      baseMatch: 80,
      applicationUrl: 'https://apply.uwc.org/',
      sourceUrl: 'https://bf.uwc.org/',
      tags: [
        'secondary',
        'uwc',
        'ib',
        'route-burkina-faso',
        'needs-based',
        'suspended',
      ],
    },
    applicationSteps: [
      {
        stepNumber: 1,
        titleFr: 'Attendre la reprise de la sélection',
        titleEn: 'Wait for the selection to resume',
        descriptionFr:
          'Surveiller les communiqués du comité sur bf.uwc.org. Une fois la sélection rouverte, confirmer l’âge, le niveau scolaire, la citoyenneté, la résidence et l’unicité de la candidature UWC.',
        descriptionEn:
          'Watch for notices from the committee on bf.uwc.org. Once the selection reopens, confirm age, school stage, citizenship, residency and that this is the only UWC application for the year.',
        estimatedDurationDays: 1,
      },
      {
        stepNumber: 2,
        titleFr: 'Préparer le dossier',
        titleEn: 'Prepare the application',
        descriptionFr:
          'Rassembler les relevés, les références, les essais, les justificatifs et l’autorisation parentale.',
        descriptionEn:
          'Gather transcripts, references, essays, supporting evidence and parental permission.',
        estimatedDurationDays: 21,
      },
      {
        stepNumber: 3,
        titleFr: 'Déposer en ligne',
        titleEn: 'Submit online',
        descriptionFr:
          'Créer son dossier sur la plateforme UWC, aux nouvelles dates que le comité annoncera. Celles du 25 octobre 2026 au 3 janvier 2027 ne tiennent plus.',
        descriptionEn:
          'Create the application on the UWC platform, on the new dates the committee will announce. The 25 October 2026 to 3 January 2027 window no longer applies.',
        estimatedDurationDays: 1,
      },
      {
        stepNumber: 4,
        titleFr: 'Participer à la sélection',
        titleEn: 'Complete selection',
        descriptionFr:
          'Si présélectionné, participer à l’entretien de panel, puis attendre la décision finale. Les informations financières sont demandées à tous les candidats, pour déterminer l’aide en cas de nomination.',
        descriptionEn:
          'If shortlisted, attend the panel interview, then await the final decision. Financial information is requested from all applicants, to determine aid if nominated.',
        estimatedDurationDays: 45,
      },
    ],
    cycle: {
      academicYear: '2027-2028',
      // Relu le 25/12/2026 : la page d'accueil du comité est un communiqué,
      // publié le 12/12/2026. « Le Comité suspend l'ensemble de ses activités
      // au Burkina Faso, y compris le processus de recrutement des boursiers au
      // titre de la campagne 2027 ». /how-to-apply/ (modifiée le 03/12) affiche
      // encore 25 octobre – 3 janvier : le communiqué, plus récent, prime.
      // Bornes ESTIMÉES, arrêtées au jour du communiqué : la fiche sort des
      // listes, ne déclenche aucun rappel, et se lit « Clôturée » chez qui la
      // suit. Garder le 3 janvier ferait dire à l'app « Clôture estimée 3 janv. ».
      status: 'suspended',
      dateConfidence: 'estimated',
      estimatedOpenAt: '2026-10-25T00:00:00.000Z',
      estimatedCloseAt: '2026-12-12T20:59:59.000Z',
      sourceUrl: 'https://bf.uwc.org/',
    },
    officialSources: [
      officialSource(
        'overview',
        'https://bf.uwc.org/',
        'UWC Burkina Faso — official home page (suspension notice)',
        CHECKED_AT_UWC_BF_2027_01_01,
      ),
      officialSource(
        'eligibility',
        'https://bf.uwc.org/eligibility-criteria/',
        'UWC Burkina Faso — official eligibility criteria',
        CHECKED_AT_UWC_BF_2027_01_01,
      ),
      officialSource(
        'benefits',
        'https://bf.uwc.org/how-to-apply/',
        'UWC Burkina Faso — official nomination and funding description',
        CHECKED_AT_UWC_BF_2027_01_01,
      ),
      officialSource(
        'application',
        'https://apply.uwc.org/',
        'UWC official application platform',
        CHECKED_AT_UWC_BF_2027_01_01,
      ),
      officialSource(
        'cycle',
        'https://bf.uwc.org/',
        'UWC Burkina Faso — national committee notice suspending the 2027 selection (12 Dec 2026)',
        CHECKED_AT_UWC_BF_2027_01_01,
      ),
    ],
    verifiedAt: CHECKED_AT_UWC_BF_2027_01_01,
    verifiedBy: VERIFIED_BY,
  },
  {
    catalogId: 'uwc_kenya_entry_2027',
    levels: ['secondary'],
    scholarship: {
      id: 'uwc_kenya_entry_2027',
      nameFr: 'UWC — voie nationale Kenya',
      nameEn: 'UWC — Kenya national route',
      countryId: 'ken',
      countryNameFr: 'Kenya (placements UWC internationaux)',
      countryNameEn: 'Kenya (international UWC placements)',
      levelEligibleFr: 'Fin du secondaire — entrée UWC 2027',
      levelEligibleEn: 'Final secondary stage — UWC entry 2027',
      typeOfFundingFr: 'Aide complète ou partielle selon la place et le besoin financier',
      typeOfFundingEn: 'Full or partial aid depending on placement and financial need',
      fundingType: 'partially_funded',
      applicationRequirement: 'separate_application',
      deadlineLabelFr: 'Clôturé — les dossiers de l’entrée 2027 étaient acceptés jusqu’au 31 décembre 2026 ; la fenêtre de l’entrée 2028 ouvrira le 1er juillet 2027 (dépôt des pièces du 1er au 31 décembre 2027)',
      deadlineLabelEn: 'Closed — entry 2027 applications were accepted until 31 December 2026; the entry 2028 window opens on 1 July 2027 (documents submitted 1–31 December 2027)',
      descriptionFr:
        'Voie de sélection du comité national UWC Kenya pour une entrée en 2027 dans un établissement UWC. Une nomination peut être entièrement ou partiellement financée selon le besoin démontré.',
      descriptionEn:
        'UWC Kenya national committee selection route for 2027 entry at a UWC school. A nomination may be fully or partially funded according to demonstrated need.',
      advantagesFr: [
        'Placement dans un établissement du réseau international UWC',
        'Cursus UWC de deux ans centré sur le Baccalauréat International',
        'Aide financière complète ou partielle possible après évaluation du besoin',
      ],
      advantagesEn: [
        'Placement at a school in the international UWC network',
        'Two-year UWC curriculum centred on the International Baccalaureate',
        'Possible full or partial financial aid following needs assessment',
      ],
      eligibilityFr: [
        'Avoir entre 16 et 19 ans durant l’année d’entrée ; toute personne ayant 19 ans en 2027 doit les avoir après le 1er septembre 2027',
        'Être citoyen ou résident du Kenya, y compris avec une double nationalité',
        'Pour les résidents au Kenya, étudier et achever actuellement le secondaire dans le pays',
        'Les candidats résidant et étudiant hors du Kenya ne peuvent postuler que via le comité national UWC Kenya, sans utiliser en parallèle un autre canal de candidature',
        'Atteindre d’ici décembre 2026 le niveau officiel correspondant à son cursus : 8-4-4 Form 4 (obtenu), CBE Grade 10 (achevé), ou cursus en cours en Cambridge IGCSE Year 11, Pearson Edexcel GCSE Year 11, American Grade 10, IB MYP 5, German Grade 10 ou équivalent homeschool',
        'Démontrer les valeurs UWC, notamment intégrité, service, respect, responsabilité, ouverture interculturelle et action personnelle',
        'Avoir une base en anglais et la volonté de progresser ; la maîtrise courante n’est pas exigée à la candidature',
        'Ne déposer qu’une seule candidature UWC par année académique',
      ],
      eligibilityEn: [
        'Be between 16 and 19 in the entry year; applicants turning 19 in 2027 must do so after 1 September 2027',
        'Hold Kenyan citizenship or residency, including dual citizenship',
        'Kenyan residents must be studying and currently completing secondary school in Kenya',
        'Applicants residing and studying outside Kenya may apply through the UWC Kenya national committee only, and not concurrently through another application channel',
        'Reach by December 2026 the published stage for the relevant curriculum: 8-4-4 Form 4 (graduated), CBE Grade 10 (completed), or ongoing Cambridge IGCSE Year 11, Pearson Edexcel GCSE Year 11, American Grade 10, IB MYP 5, German Grade 10, or homeschool equivalent',
        'Demonstrate UWC values including integrity, service, respect, responsibility, intercultural openness and personal action',
        'Have basic English and willingness to improve; fluency is not required when applying',
        'Submit only one UWC application per academic year',
      ],
      keyRequirementsFr: [
        'Relevés ou bulletins officiels sur papier à en-tête de l’établissement couvrant tous les semestres/trimestres de 2025 et 2026 jusqu’au dernier trimestre de 2026',
        'Formulaire « Applicant Information Form » d’UWC Kenya, téléchargeable sur la page How to Apply, intégré au PDF unique',
        'Deux lettres de recommandation : une co-curriculaire et une académique',
        'Certificats de réussite, leadership ou distinctions pertinents, si disponibles',
        'Un seul fichier PDF regroupant les pièces demandées',
        'Présence physique à Nairobi pour la journée de sélection en cas de présélection',
        'Frais de journée d’entretien de 3 000 KES, avec exonération possible au cas par cas',
        'Informations financières pour déterminer l’aide en cas de nomination',
      ],
      keyRequirementsEn: [
        'Official transcripts or report cards on school letterhead covering all semesters/terms of 2025 and 2026 up to the last term of 2026',
        'Completed UWC Kenya Applicant Information Form (downloadable on the How to Apply page), included in the combined PDF',
        'Two recommendation letters: one co-curricular and one academic',
        'Relevant achievement, leadership or award certificates, if available',
        'One combined PDF containing the requested documents',
        'Physical attendance in Nairobi for selection day if shortlisted',
        'KES 3,000 interview-day fee, with case-by-case fee waivers',
        'Financial information to determine aid if nominated',
      ],
      relatedFieldIds: [],
      baseMatch: 80,
      applicationUrl: 'https://ke.uwc.org/how-to-apply/',
      sourceUrl: 'https://ke.uwc.org/',
      tags: ['secondary', 'uwc', 'ib', 'route-kenya', 'needs-based', 'closed'],
    },
    applicationSteps: [
      {
        stepNumber: 1,
        titleFr: 'Vérifier le cursus et l’âge',
        titleEn: 'Check curriculum and age',
        descriptionFr:
          'Comparer son âge et son niveau prévu en décembre 2026 aux équivalences publiées par UWC Kenya.',
        descriptionEn:
          'Compare age and expected December 2026 school stage with the equivalents published by UWC Kenya.',
        estimatedDurationDays: 1,
      },
      {
        stepNumber: 2,
        titleFr: 'Constituer le PDF',
        titleEn: 'Build the PDF file',
        descriptionFr:
          'Télécharger le formulaire d’information du candidat sur la page officielle, obtenir les relevés de notes officiels et les deux recommandations, ajouter les certificats éventuels, puis fusionner les documents demandés en un seul PDF.',
        descriptionEn:
          'Download the Applicant Information Form from the official page, obtain the official transcripts and both recommendations, add any certificates, then merge the requested documents into one PDF.',
        estimatedDurationDays: 21,
      },
      {
        stepNumber: 3,
        titleFr: 'Envoyer le dossier',
        titleEn: 'Submit the application',
        descriptionFr:
          'Envoyer le PDF unique à l’adresse de dépôt indiquée sur la page officielle pendant l’étape 1, du 1er au 31 décembre 2026, période durant laquelle le comité examine les dossiers.',
        descriptionEn:
          'Send the single PDF to the submission address given on the official page during stage 1, from 1 to 31 December 2026, the window in which the committee reviews applications.',
        estimatedDurationDays: 1,
      },
      {
        stepNumber: 4,
        titleFr: 'Préparer la sélection à Nairobi',
        titleEn: 'Prepare for Nairobi selection',
        descriptionFr:
          'En cas de présélection, préparer la journée d’entretiens de janvier 2027 à Nairobi : activités de groupe, entretien de panel et présentation éventuelle d’un projet personnel. Les offres sont annoncées en février 2027 ; les informations financières sont demandées à tous les candidats pour déterminer l’aide.',
        descriptionEn:
          'If shortlisted, prepare for the January 2027 interview day in Nairobi: group activities, panel interview and a possible personal-project presentation. Offers are announced in February 2027; financial information is requested from all applicants to determine aid.',
        estimatedDurationDays: 31,
      },
    ],
    cycle: {
      academicYear: '2027-2028',
      // Passé `closed` le 01/01/2027 : la fenêtre publiée (« Entry 2027
      // application window is now until 31st December 2026 ») est échue et
      // l'accueil de ke.uwc.org affiche « The application window is now
      // closed ». Aucun cycle suivant annoncé. checkedAt inchangé.
      status: 'closed',
      dateConfidence: 'confirmed',
      opensAt: '2026-07-01T00:00:00.000Z',
      closesAt: '2026-12-31T20:59:59.000Z',
      sourceUrl: 'https://ke.uwc.org/how-to-apply/',
    },
    officialSources: [
      officialSource(
        'overview',
        'https://ke.uwc.org/',
        'UWC Kenya — official home page',
        CHECKED_AT_UWC_KE_2027_01_01,
      ),
      officialSource(
        'eligibility',
        'https://ke.uwc.org/eligibility-criteria/',
        'UWC Kenya — official entry 2027 eligibility criteria',
        CHECKED_AT_UWC_KE_2027_01_01,
      ),
      officialSource(
        'benefits',
        'https://ke.uwc.org/how-to-apply/',
        'UWC Kenya — official nomination and needs-based funding description',
        CHECKED_AT_UWC_KE_2027_01_01,
      ),
      officialSource(
        'application',
        'https://ke.uwc.org/how-to-apply/',
        'UWC Kenya — official application instructions',
        CHECKED_AT_UWC_KE_2027_01_01,
      ),
      officialSource(
        'cycle',
        'https://ke.uwc.org/how-to-apply/',
        'UWC Kenya — confirmed entry 2027 application window (1 Jul – 31 Dec 2026)',
        CHECKED_AT_UWC_KE_2027_01_01,
      ),
    ],
    verifiedAt: CHECKED_AT_UWC_KE_2027_01_01,
    verifiedBy: VERIFIED_BY,
  },
  {
    catalogId: 'uwc_tanzania_2027_forecast',
    levels: ['secondary'],
    scholarship: {
      id: 'uwc_tanzania_2027_forecast',
      nameFr: 'UWC — voie nationale Tanzanie',
      nameEn: 'UWC — Tanzania national route',
      countryId: 'tza',
      countryNameFr: 'Tanzanie (placements UWC internationaux)',
      countryNameEn: 'Tanzania (international UWC placements)',
      levelEligibleFr: 'Fin du secondaire — Form Four ou équivalent',
      levelEligibleEn: 'Final secondary stage — Form Four or equivalent',
      typeOfFundingFr: 'Aide complète ou partielle selon la place et le besoin financier',
      typeOfFundingEn: 'Full or partial aid depending on placement and financial need',
      fundingType: 'partially_funded',
      applicationRequirement: 'separate_application',
      deadlineLabelFr:
        'Ouvert — clôture le 8 janvier 2027',
      deadlineLabelEn:
        'Open — closes 8 January 2027',
      descriptionFr:
        'Sélection du comité national UWC Tanzanie pour un placement dans le réseau UWC. La nomination peut être entièrement ou partiellement financée après évaluation du besoin. Le comité national publie désormais les dates officielles de l’entrée 2027 : candidature en ligne du 1er décembre 2026 au 8 janvier 2027, activités de sélection les 30 et 31 janvier 2027 à Dar es Salaam et décisions finales le 22 février 2027.',
      descriptionEn:
        'Tanzania UWC national committee selection for a placement in the UWC network. A nomination may be fully or partially funded following a needs assessment. The national committee now publishes the official 2027-entry dates: online application from 1 December 2026 to 8 January 2027, selection activities on 30–31 January 2027 in Dar es Salaam and final decisions on 22 February 2027.',
      advantagesFr: [
        'Placement dans un établissement du réseau international UWC',
        'Cursus résidentiel de deux ans préparant au Baccalauréat International',
        'Aide complète ou partielle possible selon la place et le besoin démontré',
      ],
      advantagesEn: [
        'Placement at a school in the international UWC network',
        'Two-year residential International Baccalaureate curriculum',
        'Possible full or partial aid depending on placement and demonstrated need',
      ],
      eligibilityFr: [
        'Avoir entre 16 et 18 ans au moment de l’inscription',
        'Avoir terminé le Form Four CSEE ou prévoir de terminer IGCSE/GCSE ou MYP',
        'Être citoyen tanzanien ou résident permanent en Tanzanie',
        'Pouvoir participer physiquement à tous les entretiens et évaluations financières à Dar es Salaam en cas de sélection, entretiens qui ont généralement lieu autour de février',
        'Présenter un bon dossier scolaire et un engagement d’apprentissage au-delà de la classe',
        'Démontrer les valeurs UWC, un impact communautaire positif, de la résilience et de l’adaptabilité',
        'Avoir une base en anglais et la volonté de progresser ; la maîtrise courante n’est pas exigée à la candidature',
        'Ne déposer qu’une seule candidature UWC par année académique',
      ],
      eligibilityEn: [
        'Be between 16 and 18 years old at enrolment',
        'Have completed Form Four CSEE or expect to complete IGCSE/GCSE or MYP',
        'Be a Tanzanian citizen or permanent resident in Tanzania',
        'Be able to attend all interviews and financial assessments physically in Dar es Salaam if selected, interviews usually taking place around February',
        'Show a strong academic record and commitment to learning beyond the classroom',
        'Demonstrate UWC values, positive community impact, resilience and adaptability',
        'Have basic English and willingness to improve; fluency is not required when applying',
        'Submit only one UWC application per academic year',
      ],
      keyRequirementsFr: [
        'Formulaire en ligne avec informations personnelles, parcours, activités et motivations',
        'Essais ou réponses courtes',
        'Références d’enseignants, mentors ou responsables communautaires',
        'Relevés scolaires et autres justificatifs demandés',
        'Autorisation signée du parent ou tuteur légal',
        'Présence à Dar es Salaam pour la sélection en cas de présélection',
        'Informations financières pour l’évaluation du besoin',
      ],
      keyRequirementsEn: [
        'Online form with personal details, academic history, activities and motivations',
        'Essays or short responses',
        'References from teachers, mentors or community leaders',
        'Academic transcripts and other requested evidence',
        'Signed permission from a parent or legal guardian',
        'Attendance in Dar es Salaam for selection if shortlisted',
        'Financial information for needs assessment',
      ],
      relatedFieldIds: [],
      baseMatch: 80,
      applicationUrl: 'https://tz.uwc.org/how-to-apply/',
      sourceUrl: 'https://tz.uwc.org/',
      tags: [
        'secondary',
        'uwc',
        'ib',
        'route-tanzania',
        'needs-based',
        'open',
      ],
    },
    applicationSteps: [
      {
        stepNumber: 1,
        titleFr: 'Vérifier son admissibilité',
        titleEn: 'Check eligibility',
        descriptionFr:
          'Confirmer l’âge, le niveau scolaire, la citoyenneté ou résidence et la disponibilité pour la sélection à Dar es Salaam.',
        descriptionEn:
          'Confirm age, school stage, citizenship or residency and availability for selection in Dar es Salaam.',
        estimatedDurationDays: 1,
      },
      {
        stepNumber: 2,
        titleFr: 'Préparer les pièces',
        titleEn: 'Prepare documents',
        descriptionFr:
          'Rassembler les relevés, références, essais, justificatifs et l’autorisation parentale.',
        descriptionEn:
          'Gather transcripts, references, essays, supporting evidence and parental permission.',
        estimatedDurationDays: 21,
      },
      {
        stepNumber: 3,
        titleFr: 'Soumettre la candidature',
        titleEn: 'Submit the application',
        descriptionFr:
          'Remplir le formulaire de candidature en ligne, dont le lien est ajouté à la page officielle How to Apply le 1er décembre 2026, et le soumettre au plus tard le 8 janvier 2027.',
        descriptionEn:
          'Complete the online application form, whose link is added to the official How to Apply page on 1 December 2026, and submit it by 8 January 2027 at the latest.',
        estimatedDurationDays: 1,
      },
      {
        stepNumber: 4,
        titleFr: 'Passer la sélection',
        titleEn: 'Complete selection',
        descriptionFr:
          'En cas de présélection, participer à Dar es Salaam aux tests écrits (raisonnement, résolution de problèmes et anglais), aux activités de groupe, à l’entretien de panel, à une présentation éventuelle de projet et à l’évaluation financière. Les activités de sélection ont lieu les 30 et 31 janvier 2027 ; les décisions finales sont annoncées le 22 février 2027.',
        descriptionEn:
          'If shortlisted, attend in Dar es Salaam the written assessments (logical reasoning, problem-solving and English), group activities, panel interview, a possible project presentation and the financial assessment. Selection activities take place on 30–31 January 2027; final decisions are announced on 22 February 2027.',
        estimatedDurationDays: 42,
      },
    ],
    cycle: {
      academicYear: '2027-2028',
      // Relu le 30/11/2026 : le comité national publie les dates de l'entrée
      // 2027 (« Application open: December 1st, 2026 », « Application
      // deadline: January 8th, 2027 », sans heure). Elles remplacent
      // l'estimation tirée du cycle précédent (8 déc. – 16 janv.).
      // Passé `open` le 01/12/2026 à 08:01 UTC, sur la bannière d'accueil :
      // « The application window is open! Deadline for applications is
      // 08/01/2027 ». Seules l'accueil et « How to Apply » ont été rouvertes
      // pour ce geste : `checkedAt` ne bouge pas.
      status: 'open',
      dateConfidence: 'confirmed',
      opensAt: '2026-12-01T00:00:00.000Z',
      closesAt: '2027-01-08T20:59:59.000Z',
      sourceUrl: 'https://tz.uwc.org/how-to-apply/',
    },
    officialSources: [
      officialSource(
        'overview',
        'https://tz.uwc.org/',
        'Tanzania UWC National Committee — official home page (states the application window is open, deadline 8 Jan 2027)',
        CHECKED_AT_UWC_TZ_2027_01_01,
      ),
      officialSource(
        'eligibility',
        'https://tz.uwc.org/eligibility-criteria/',
        'Tanzania UWC National Committee — official eligibility criteria',
        CHECKED_AT_UWC_TZ_2027_01_01,
      ),
      officialSource(
        'benefits',
        'https://tz.uwc.org/how-to-apply/',
        'Tanzania UWC National Committee — nomination and funding description',
        CHECKED_AT_UWC_TZ_2027_01_01,
      ),
      officialSource(
        'application',
        'https://tz.uwc.org/how-to-apply/',
        'Tanzania UWC National Committee — official application instructions',
        CHECKED_AT_UWC_TZ_2027_01_01,
      ),
      officialSource(
        'cycle',
        'https://tz.uwc.org/how-to-apply/',
        'Tanzania UWC National Committee — official 2027-entry dates (1 Dec 2026 – 8 Jan 2027)',
        CHECKED_AT_UWC_TZ_2027_01_01,
      ),
    ],
    verifiedAt: CHECKED_AT_UWC_TZ_2027_01_01,
    verifiedBy: VERIFIED_BY,
  },
];
