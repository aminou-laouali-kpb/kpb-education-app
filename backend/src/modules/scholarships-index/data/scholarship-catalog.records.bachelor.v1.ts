import type { VerifiedScholarshipCatalogRecord } from './scholarship-catalog.types';
import { buildVerifiedScholarshipRecord as record } from './scholarship-catalog.record-builder';

/** Bachelor-only opportunities verified against current official sources. */
export const VERIFIED_BACHELOR_RECORDS_V1: VerifiedScholarshipCatalogRecord[] = [
  record({
    id: 'qatar_university_international_2027_forecast',
    levels: ['bachelor'],
    name: ['Bourse internationale de Qatar University', 'Qatar University International Students Scholarship'],
    country: ['qat', 'Qatar', 'Qatar'],
    levelLabel: ['Licence', 'Bachelor'],
    fundingLabel: ['Financement complet selon les prestations publiées', 'Comprehensive funding under the published benefits'],
    fundingType: 'fully_funded',
    deadlineLabel: [
      'Prévision 2027 — environ du 1er au 25 mars, à reconfirmer',
      '2027 forecast — approximately 1 to 25 March, to be reconfirmed',
    ],
    description: [
      'Bourse compétitive de Qatar University pour nouveaux étudiants internationaux de Licence postulant depuis l’extérieur du Qatar. L’université n’a pas encore publié son calendrier 2027 : les dates affichées sont estimées à partir de la fenêtre officielle de l’automne 2026 (1er au 25 mars 2026).',
      'Competitive Qatar University scholarship for new international Bachelor students applying from outside Qatar. The university has not yet published its 2027 timeline: the dates shown are estimated from the official Fall 2026 window (1 to 25 March 2026).',
    ],
    advantages: [
      ['Exonération des frais de scolarité', 'Tuition fee exemption'],
      ['Exonération des frais de manuels', 'Textbook fee exemption'],
      ['Allocation mensuelle de 500 QAR', 'QAR 500 monthly stipend'],
      ['Logement universitaire partagé et transport vers le campus', 'Shared university housing and campus transportation'],
      ['Billet aller-retour annuel et permis de résidence sous parrainage de l’université', 'Annual round-trip airfare and university-sponsored residence permit'],
    ],
    eligibility: [
      ['Être candidat international externe à un premier diplôme de Licence', 'Be an external international applicant for a first Bachelor degree'],
      ['Détenir un certificat de fin d’études secondaires ou équivalent', 'Hold a high-school certificate or equivalent'],
      ['Avoir au moins 95 % au secondaire', 'Have at least 95% in secondary school'],
      ['Obtenir l’admission finale à Qatar University et respecter les critères du collège choisi', 'Receive final Qatar University admission and meet the chosen college requirements'],
      ['Ne pas cumuler cette bourse avec une autre bourse ou un autre parrainage', 'Not combine this scholarship with another scholarship or sponsorship'],
      ['Ne pas postuler comme transfert, visiteur, non diplômant ou candidat à une deuxième Licence', 'Not apply as a transfer, visiting, non-degree or second-Bachelor student'],
      ['Maintenir ensuite une moyenne cumulative de 3,0/4,0 et 12 heures de crédit par semestre pour conserver la bourse', 'Then maintain a 3.0/4.0 cumulative GPA and 12 credit hours per semester to keep the scholarship'],
    ],
    requirements: [
      ['Demande d’admission en Licence en ligne', 'Online undergraduate admission application'],
      ['Photo format passeport et copie du passeport (ou carte qatarie pour les Qataris)', 'Passport-size photo and passport copy (or Qatar ID for Qataris)'],
      ['Copie certifiée conforme du relevé de notes du secondaire', 'Attested true copy of the high-school transcript'],
      ['Paiement des frais de candidature de 200 QR, non remboursables', 'QR 200 non-refundable application fee payment'],
      ['Scores de tests standardisés (IELTS/TOEFL, SAT/ACT/QU Math Placer) si le comité les prend en compte', 'Standardised test scores (IELTS/TOEFL, SAT/ACT/QU Math Placer) if the committee considers them'],
      ['Originaux des documents après admission', 'Original documents after admission'],
    ],
    steps: [
      ['Vérifier l’admission', 'Check admission', 'Choisir un programme de Licence et vérifier ses critères académiques et linguistiques.', 'Choose a Bachelor programme and check its academic and language requirements.'],
      ['Créer la candidature QU', 'Create the QU application', 'Remplir la demande d’admission internationale dans le portail officiel.', 'Complete the international admission application in the official portal.'],
      ['Demander la bourse', 'Request the scholarship', 'Sélectionner la bourse internationale dans la période indiquée par l’université.', 'Select the international scholarship during the university’s stated window.'],
      ['Envoyer les pièces finales', 'Send final documents', 'Après décision, transmettre les originaux requis et suivre les démarches de visa/résidence.', 'After the decision, send required originals and follow visa/residence steps.'],
    ],
    cycle: {
      academicYear: '2027-2028',
      status: 'forecast',
      dateConfidence: 'estimated',
      estimatedOpenAt: '2027-03-01T00:00:00.000Z',
      estimatedCloseAt: '2027-03-25T20:59:59.000Z',
      sourceUrl: 'https://www.qu.edu.qa/en-us/students/admission/scholarships/Pages/scholarships-timeline.aspx',
    },
    sources: {
      overview: 'https://www.qu.edu.qa/en-us/students/admission/scholarships/Pages/types.aspx',
      eligibility: 'https://www.qu.edu.qa/en-us/students/admission/scholarships/Pages/types.aspx',
      benefits: 'https://www.qu.edu.qa/en-us/students/admission/scholarships/Pages/types.aspx',
      application: 'https://www.qu.edu.qa/en-us/students/admission/undergraduate/apply',
      cycle: 'https://www.qu.edu.qa/en-us/students/admission/scholarships/Pages/scholarships-timeline.aspx',
    },
    tags: ['bachelor', 'qatar', 'university', 'forecast', 'fully-funded'],
    // Relue le 30/11/2026 : les anciennes adresses redirigent vers la page
    // unique /students/admission/scholarships (ancres #scholarships-types et
    // #scholarship-timeline) et /students/admission/apply ; contenu inchangé.
    checkedAt: '2027-01-01T17:56:17.000Z',
  }),
  record({
    id: 'york_pise_2027_forecast',
    levels: ['bachelor'],
    name: ['Bourse présidentielle internationale d’excellence de York', 'York President’s International Scholarship of Excellence'],
    country: ['can', 'Canada', 'Canada'],
    levelLabel: ['Licence', 'Bachelor'],
    fundingLabel: ['180 000 CAD sur quatre ans ; dépenses restantes possibles', 'CAD 180,000 over four years; remaining costs may apply'],
    fundingType: 'partially_funded',
    deadlineLabel: [
      'Ouvert — clôture étudiante le 27 janvier 2027 à 23 h 59, heure de l’Est ; nomination et lettre de référence le 4 février 2027 à 23 h 59, heure de l’Est',
      'Open — student deadline 27 January 2027, 11:59 p.m. ET; nomination and reference letter 4 February 2027, 11:59 p.m. ET',
    ],
    description: [
      'Grande bourse d’entrée de York University pour lycéens internationaux démontrant excellence scolaire, leadership et engagement bénévole ou parascolaire. Le formulaire du cycle d’entrée d’automne 2027 est ouvert (relevé le 30/11/2026) : clôture étudiante le 27 janvier 2027 à 23 h 59, heure de l’Est, puis nomination et lettre de référence de l’école le 4 février 2027 à 23 h 59, heure de l’Est.',
      'Major York University entrance award for international high-school students demonstrating academic excellence, leadership and volunteer or extracurricular engagement. The form for the Fall 2027 entry cycle is open (checked 30/11/2026): student deadline 27 January 2027 at 11:59 p.m. Eastern Time, then school nomination and reference letter by 4 February 2027 at 11:59 p.m. Eastern Time.',
    ],
    advantages: [
      ['45 000 CAD par année sur quatre ans', 'CAD 45,000 per year over four years'],
      ['Valeur totale de 180 000 CAD', 'Total value of CAD 180,000'],
      ['Inscription gratuite à la Career Ready Conference annuelle de York pendant toutes les études', 'Complimentary registration for York’s annual Career Ready Conference throughout your studies'],
      ['Mentorat dès la première année et réseautage avec les professeurs et la direction des facultés', 'Mentorship from day one and networking with professors and senior faculty leaders'],
      ['Communauté de boursiers internationaux, les « President’s International Scholars »', 'Community of international scholars, the “President’s International Scholars”'],
      ['Non cumulable avec les bourses d’entrée : la bourse la plus élevée est versée', 'Cannot be combined with entrance scholarships: the higher-value award is granted'],
    ],
    eligibility: [
      ['Être lycéen entrant en première année de Licence à York', 'Be a high-school student entering the first year of an undergraduate degree at York'],
      ['Avoir le statut d’étudiant international et payer les frais de scolarité internationaux à York', 'Hold international student status and be subject to international tuition fees at York'],
      ['Avoir une moyenne finale d’admission minimale de 80 % (A) ou équivalent', 'Have a minimum final admission average of 80% (A) or equivalent'],
      ['Démontrer de solides résultats scolaires, du leadership et un engagement actif en bénévolat et en activités parascolaires', 'Demonstrate strong academic performance, leadership skills and active involvement in volunteer work and extracurricular activities'],
      ['Être officiellement nommé par un conseiller d’orientation, un directeur ou un responsable de son lycée', 'Be officially nominated by a guidance counsellor, principal or senior school official'],
      ['Deux nominations par lycée et par an au maximum', 'Maximum of two nominations per school per year'],
      ['Obtenir son numéro de référence de candidature York après la demande d’admission', 'Obtain the York University Reference Number after applying for admission'],
      ['Être candidat du secondaire au sens de York : avoir moins de 21 ans au 31 décembre de l’année d’admission, avoir quitté le secondaire à temps plein depuis moins de deux ans et n’avoir jamais entrepris d’études dans un collège ou une université agréés', 'Qualify as a York high-school applicant: be under 21 by 31 December of the admission year, have been out of full-time high school for less than two years, and have never attempted studies at an accredited college or university'],
    ],
    requirements: [
      ['Demande d’admission à un programme de Licence de York University', 'Admission application to a York University undergraduate programme'],
      ['Formulaire de bourse en ligne, accessible avec le numéro de référence York', 'Online scholarship application form, accessed with the York Reference Number'],
      ['Déclaration personnelle de 500 mots maximum (objectifs, leadership, bénévolat et parascolaire)', 'Personal statement of at most 500 words (goals, leadership, volunteer and extracurricular work)'],
      ['Liste de trois activités parascolaires et de trois distinctions au maximum', 'List of at most three extracurricular activities and three previous awards'],
      ['Coordonnées du nominateur, qui doit obligatoirement confirmer la nomination et fournir une lettre de référence signée sur papier à en-tête de l’école', 'Nominator contact details; the nominator must confirm the nomination and provide a signed reference letter on school letterhead'],
      ['Lettre de référence supplémentaire sur l’engagement communautaire (facultative)', 'Additional reference letter on community involvement (optional)'],
      ['Profil financier estimant les fonds disponibles pour trois à quatre ans d’études', 'Financial profile estimating available funding for three to four years of study'],
    ],
    steps: [
      ['Postuler à York', 'Apply to York', 'Déposer tôt la demande d’admission en Licence pour recevoir le numéro de référence York qui ouvre le portail de bourse.', 'Apply early for undergraduate admission to receive the York Reference Number that unlocks the scholarship portal.'],
      ['Obtenir une nomination', 'Secure a nomination', 'Faire nommer sa candidature par un conseiller d’orientation, un directeur ou un responsable du lycée ; l’école ne peut nommer que deux élèves par an.', 'Have a guidance counsellor, principal or senior school official nominate you; a school may nominate only two students per year.'],
      ['Rédiger le dossier', 'Write the application', 'Préparer la déclaration personnelle de 500 mots, trois activités, trois distinctions et le profil financier.', 'Prepare the 500-word personal statement, three activities, three awards and the financial profile.'],
      ['Soumettre les deux volets', 'Submit both parts', 'Soumettre le formulaire étudiant, puis s’assurer que le nominateur envoie la nomination et sa lettre de référence à la date distincte, environ une semaine plus tard.', 'Submit the student form, then make sure the nominator sends the nomination and reference letter by the separate deadline about a week later.'],
    ],
    cycle: {
      academicYear: '2027-2028',
      status: 'open',
      dateConfidence: 'confirmed',
      // 27/01/2027 à 23 h 59, heure de l'Est (UTC-5) : la page York publie
      // le cycle Fall 2027 en dates fermes. Ouverture publiée le 24/10/2026 :
      // « Application opens November 1, 2026 » (minuit à Toronto, encore à
      // l'heure d'été UTC-4). Relu le 30/11/2026 : « … Application is now
      // open! » — passé `open`.
      opensAt: '2026-11-01T04:00:00.000Z',
      closesAt: '2027-01-28T04:59:00.000Z',
      sourceUrl: 'https://futurestudents.yorku.ca/presidents-international-scholarship-excellence-application-guides',
    },
    sources: {
      overview: 'https://futurestudents.yorku.ca/presidents-international-scholarship-excellence',
      eligibility: 'https://futurestudents.yorku.ca/presidents-international-scholarship-excellence-application-guides',
      benefits: 'https://futurestudents.yorku.ca/financing-your-degree/international-scholarships',
      application: 'https://futurestudents.yorku.ca/presidents-international-scholarship-excellence-application-guides',
      cycle: 'https://futurestudents.yorku.ca/presidents-international-scholarship-excellence-application-guides',
    },
    tags: ['bachelor', 'canada', 'york', 'leadership', 'open', 'school-nomination'],
    checkedAt: '2027-01-01T17:56:17.000Z',
  }),
  record({
    id: 'uoft_lester_b_pearson_2027',
    levels: ['bachelor'],
    name: ['Bourse Lester B. Pearson 2027', 'Lester B. Pearson International Scholarship 2027'],
    country: ['can', 'Canada', 'Canada'],
    levelLabel: ['Licence', 'Bachelor'],
    fundingLabel: ['Financement complet des coûts universitaires publiés pendant quatre ans', 'Full published university-cost coverage for four years'],
    fundingType: 'fully_funded',
    deadlineLabel: [
      'Clôturé — nomination du lycée (9 octobre 2026), demande OUAC (16 octobre 2026) et dossier Pearson (6 novembre 2026) sont clos ; prochain cycle non publié',
      'Closed — school nomination (9 October 2026), OUAC application (16 October 2026) and Pearson application (6 November 2026) have closed; next cycle not published',
    ],
    description: [
      'Bourse de l’Université de Toronto pour environ 37 étudiants internationaux exceptionnels. Point décisif : on ne peut pas se présenter soi-même. Seul le lycée fréquenté peut nommer le candidat, via le portail officiel, et il ne peut nommer qu’un seul élève par an. Aucune agence ni aucun « agent » éducatif ne peut déposer de candidature.',
      'University of Toronto scholarship for approximately 37 exceptional international students. The decisive point: you cannot apply on your own. Only your current high school can nominate you, through the official portal, and it may nominate only one student per year. No agency or educational “agent” can submit a candidacy.',
    ],
    advantages: [
      ['Frais de scolarité pendant quatre ans', 'Tuition for four years'],
      ['Manuels', 'Books'],
      ['Frais accessoires', 'Incidental fees'],
      ['Résidence complète pendant quatre ans', 'Full residence support for four years'],
    ],
    eligibility: [
      ['Être étudiant international non canadien nécessitant un permis d’études', 'Be a non-Canadian international student requiring a study permit'],
      ['Être en dernière année du secondaire en 2026–2027 ou diplômé au plus tôt en juin 2026', 'Be in the final secondary year in 2026–2027 or have graduated no earlier than June 2026'],
      ['Commencer les études à l’Université de Toronto en septembre 2027', 'Begin University of Toronto studies in September 2027'],
      ['Ne pas être déjà inscrit dans le postsecondaire et ne pas commencer d’études postsecondaires en janvier 2027, à l’Université de Toronto ou ailleurs', 'Not already be in post-secondary study and not begin post-secondary studies in January 2027, at the University of Toronto or elsewhere'],
      ['Être nommé par son lycée actuel : la candidature spontanée est impossible et le lycée ne peut nommer qu’un seul élève par an', 'Be nominated by your current high school: self-application is impossible and a school may nominate only one student per year'],
      ['Démontrer excellence scolaire, créativité, leadership et impact', 'Demonstrate academic excellence, creativity, leadership and impact'],
      ['Postuler à un programme de Licence de première entrée : la bourse n’est utilisable qu’à l’Université de Toronto', 'Apply to a first-entry undergraduate programme: the scholarship is tenable only at the University of Toronto'],
    ],
    requirements: [
      ['Nomination officielle du lycée actuel, déposée dans le portail Pearson avant le 9 octobre 2026', 'Official nomination by the current high school, submitted in the Pearson portal by 9 October 2026'],
      ['Demande d’admission OUAC à l’Université de Toronto avant le 16 octobre 2026', 'OUAC admission application to the University of Toronto by 16 October 2026'],
      ['Formulaire Pearson privé, reçu par lien personnel après la nomination', 'Private Pearson form, received by personal link after the nomination'],
      ['Formulaire Pearson et pièces justificatives complets avant le 6 novembre 2026', 'Completed Pearson form and all supporting documents by 6 November 2026'],
    ],
    steps: [
      ['Faire inscrire son lycée', 'Have the school participate', 'Les lycées déjà participants reçoivent l’accès au formulaire de nomination dès le 6 juillet 2026 ; un lycée non encore participant peut demander à rejoindre le programme jusqu’au 9 octobre 2026 à midi (EST).', 'Schools that have already participated receive nomination-form access from 6 July 2026; a school not yet in the programme can ask to join until noon (EST) on 9 October 2026.'],
      ['Obtenir la nomination', 'Obtain nomination', 'Le lycée ne peut nommer qu’un seul élève par an et doit le faire avant le 9 octobre 2026 ; sans cette nomination, aucune candidature n’est possible.', 'The school may nominate only one student per year and must do so by 9 October 2026; without this nomination no application is possible.'],
      ['Postuler à Toronto', 'Apply to Toronto', 'Soumettre la demande d’admission OUAC avant le 16 octobre 2026 ; en cas d’attribution, la bourse ne portera que sur le premier choix de programme.', 'Submit the OUAC admission application by 16 October 2026; if awarded, the scholarship applies only to your top programme choice.'],
      ['Finaliser Pearson', 'Complete Pearson', 'Utiliser le lien privé reçu après la nomination et soumettre le formulaire et les documents avant le 6 novembre 2026.', 'Use the private link received after the nomination and submit the form and documents by 6 November 2026.'],
    ],
    cycle: {
      academicYear: '2027-2028',
      // Passé `closed` le 07/11/2026 : la clôture publiée (6 novembre) est
      // échue. Aucune source relue pour ce geste : `checkedAt` ne bouge pas.
      status: 'closed',
      dateConfidence: 'confirmed',
      opensAt: '2026-07-06T00:00:00.000Z',
      closesAt: '2026-11-06T20:59:59.000Z',
      sourceUrl: 'https://future.utoronto.ca/pearson-scholarships',
    },
    sources: {
      overview: 'https://future.utoronto.ca/pearson-scholarships',
      eligibility: 'https://future.utoronto.ca/pearson-scholarships',
      benefits: 'https://future.utoronto.ca/pearson-scholarships',
      application: 'https://future.utoronto.ca/pearson-scholarships',
      cycle: 'https://future.utoronto.ca/pearson-scholarships',
    },
    tags: ['bachelor', 'canada', 'toronto', 'closed', 'school-nomination', 'fully-funded'],
    checkedAt: '2027-01-01T17:56:17.000Z',
  }),
];
