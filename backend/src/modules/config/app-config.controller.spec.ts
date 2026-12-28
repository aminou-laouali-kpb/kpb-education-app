import { readFileSync } from 'node:fs';
import { join } from 'node:path';

import { AppConfigController } from './app-config.controller';

describe('AppConfigController', () => {
  const previousEnv = {
    KPB_MIN_APP_VERSION: process.env.KPB_MIN_APP_VERSION,
    KPB_ANDROID_STORE_URL: process.env.KPB_ANDROID_STORE_URL,
    KPB_IOS_STORE_URL: process.env.KPB_IOS_STORE_URL,
    KPB_COMPETITION_READINESS_ENABLED:
      process.env.KPB_COMPETITION_READINESS_ENABLED,
    KPB_SUCCESS_LAB_ENABLED: process.env.KPB_SUCCESS_LAB_ENABLED,
    KPB_AI_DIAGNOSTIC_ENABLED: process.env.KPB_AI_DIAGNOSTIC_ENABLED,
    KPB_AI_DIAGNOSTIC_KILL_SWITCH: process.env.KPB_AI_DIAGNOSTIC_KILL_SWITCH,
    KPB_OUTCOME_EVIDENCE_ENABLED: process.env.KPB_OUTCOME_EVIDENCE_ENABLED,
    KPB_IMPACT_PUBLIC_STATS_ENABLED:
      process.env.KPB_IMPACT_PUBLIC_STATS_ENABLED,
    KPB_SUCCESS_LAB_PILOT_COUNTRIES:
      process.env.KPB_SUCCESS_LAB_PILOT_COUNTRIES,
    KPB_SUCCESS_LAB_ROLLOUT_PERCENT:
      process.env.KPB_SUCCESS_LAB_ROLLOUT_PERCENT,
    KPB_FEATURE_ROLLOUT_SECRET: process.env.KPB_FEATURE_ROLLOUT_SECRET,
    KPB_EEF_ENABLED: process.env.KPB_EEF_ENABLED,
    KPB_EEF_SPACE_ENABLED: process.env.KPB_EEF_SPACE_ENABLED,
    KPB_EEF_TEASER_ENABLED: process.env.KPB_EEF_TEASER_ENABLED,
    KPB_EEF_HELP_BUBBLE_ENABLED: process.env.KPB_EEF_HELP_BUBBLE_ENABLED,
    KPB_EEF_PRIVATE_SCHOOLS_ENABLED:
      process.env.KPB_EEF_PRIVATE_SCHOOLS_ENABLED,
    KPB_EEF_CAMPAIGN_OPENS_AT: process.env.KPB_EEF_CAMPAIGN_OPENS_AT,
    KPB_EEF_CAMPAIGN_CLOSES_AT: process.env.KPB_EEF_CAMPAIGN_CLOSES_AT,
    KPB_EEF_SUSPENDED_COUNTRIES: process.env.KPB_EEF_SUSPENDED_COUNTRIES,
    KPB_EEF_PLATFORM_URL: process.env.KPB_EEF_PLATFORM_URL,
    KPB_EEF_SUSPENDED_SOURCES: process.env.KPB_EEF_SUSPENDED_SOURCES,
    KPB_RECOMMENDED_APP_VERSION: process.env.KPB_RECOMMENDED_APP_VERSION,
    KPB_SCHOLARSHIP_MATCH_ENABLED: process.env.KPB_SCHOLARSHIP_MATCH_ENABLED,
    KPB_ONBOARDING_V2_ENABLED: process.env.KPB_ONBOARDING_V2_ENABLED,
    KPB_COMMUNITY_ENABLED: process.env.KPB_COMMUNITY_ENABLED,
    KPB_ASSIST_BRIDGE_MODE: process.env.KPB_ASSIST_BRIDGE_MODE,
    KPB_REFERRAL_INSTALL_REFERRER_ENABLED:
      process.env.KPB_REFERRAL_INSTALL_REFERRER_ENABLED,
    KPB_REFERRAL_ONBOARDING_CODE_ENABLED:
      process.env.KPB_REFERRAL_ONBOARDING_CODE_ENABLED,
    KPB_REFERRAL_LEADERBOARD_ENABLED:
      process.env.KPB_REFERRAL_LEADERBOARD_ENABLED,
    KPB_US_VISA_SUSPENDED_COUNTRIES: process.env.KPB_US_VISA_SUSPENDED_COUNTRIES,
    KPB_US_VISA_SUSPENSION_VERIFIED_AT:
      process.env.KPB_US_VISA_SUSPENSION_VERIFIED_AT,
    KPB_US_VISA_SUSPENSION_SOURCE_URL:
      process.env.KPB_US_VISA_SUSPENSION_SOURCE_URL,
    KPB_UK_VISA_SUSPENDED_COUNTRIES: process.env.KPB_UK_VISA_SUSPENDED_COUNTRIES,
    KPB_UK_VISA_SUSPENSION_VERIFIED_AT:
      process.env.KPB_UK_VISA_SUSPENSION_VERIFIED_AT,
    KPB_UK_VISA_SUSPENSION_SOURCE_URL:
      process.env.KPB_UK_VISA_SUSPENSION_SOURCE_URL,
    KPB_CANADA_VISA_SUSPENDED_COUNTRIES:
      process.env.KPB_CANADA_VISA_SUSPENDED_COUNTRIES,
    KPB_CANADA_VISA_SUSPENSION_VERIFIED_AT:
      process.env.KPB_CANADA_VISA_SUSPENSION_VERIFIED_AT,
    KPB_CANADA_VISA_SUSPENSION_SOURCE_URL:
      process.env.KPB_CANADA_VISA_SUSPENSION_SOURCE_URL,
    KPB_CANADA_VISA_SUSPENSION_ENDS_AT:
      process.env.KPB_CANADA_VISA_SUSPENSION_ENDS_AT,
    KPB_UAE_VISA_SUSPENDED_COUNTRIES:
      process.env.KPB_UAE_VISA_SUSPENDED_COUNTRIES,
    KPB_UAE_VISA_SUSPENSION_VERIFIED_AT:
      process.env.KPB_UAE_VISA_SUSPENSION_VERIFIED_AT,
    KPB_UAE_VISA_SUSPENSION_SOURCE_URL:
      process.env.KPB_UAE_VISA_SUSPENSION_SOURCE_URL,
    KPB_APP_WHATSAPP_NUMBER: process.env.KPB_APP_WHATSAPP_NUMBER,
    KPB_APP_NOTICE_FR: process.env.KPB_APP_NOTICE_FR,
    KPB_APP_NOTICE_EN: process.env.KPB_APP_NOTICE_EN,
    KPB_APP_NOTICE_URL: process.env.KPB_APP_NOTICE_URL,
  };

  beforeEach(() => {
    for (const key of Object.keys(previousEnv)) {
      delete process.env[key];
    }
  });

  afterEach(() => {
    for (const [key, value] of Object.entries(previousEnv)) {
      if (value === undefined) {
        delete process.env[key];
      } else {
        process.env[key] = value;
      }
    }
  });

  // The force-update screen is not dismissible and its only button is disabled
  // when the URL is empty or dead. So the fallback — what production serves
  // whenever KPB_ANDROID_STORE_URL / KPB_IOS_STORE_URL are unset — must point at
  // the listings that are actually published, not at a package that 404s.
  it('falls back to the store listings that are actually published', () => {
    const config = new AppConfigController().getAppConfig();
    expect(config.androidStoreUrl).toContain('id=com.karatou.android');
    expect(config.iosStoreUrl).toContain('id1128659292');
  });

  it('defaults to a non-blocking minVersion when unset', () => {
    delete process.env.KPB_MIN_APP_VERSION;
    const config = new AppConfigController().getAppConfig();
    expect(config.minVersion).toBe('0.0.0');
    expect(config.features).toEqual({
      competitionReadiness: false,
      successLab: false,
      aiDiagnostic: false,
      outcomeEvidence: false,
      publicImpactStats: false,
      eefTeaser: false,
      eef: false,
      eefSpace: false,
      eefHelpBubble: false,
      eefPrivateSchools: false,
      followPushPrimer: true,
      storeReviewPrompt: true,
      followOpeningAlert: true,
      openingAlertToggle: true,
      followedScholarships: true,
      notificationsUnreadCount: true,
      followedScholarshipOptOut: true,
      homeFollowedEntry: true,
      homeNextStep: true,
      homeScholarships: true,
      homeDeadlines: true,
      homePartners: true,
      homeIntelligence: true,
      homeParcours: true,
      homeCounselor: true,
      scholarshipMatch: false,
      courses: false,
      onboardingV2: false,
      community: false,
      assistBridge: false,
      newScholarshipAlerts: false,
      dailyContent: false,
      caseMessaging: false,
      referralInstallReferrer: false,
      referralOnboardingCode: false,
      referralLeaderboard: false,
    });
    expect(config.eefCampaign).toEqual({
      opensAt: null,
      closesAt: null,
      suspendedCountries: [],
      platformUrl: 'https://www.campusfrance.org/fr',
      suspendedSources: [],
    });
    expect(config.recommendedVersion).toBeNull();
    expect(config.successLabRollout).toEqual({
      countryCodes: [],
      percent: 0,
    });
  });

  it('returns the configured minVersion and store URLs, trimmed', () => {
    process.env.KPB_MIN_APP_VERSION = ' 1.2.0 ';
    process.env.KPB_ANDROID_STORE_URL = 'https://play.example/app ';
    process.env.KPB_IOS_STORE_URL = ' https://apps.example/app';
    const config = new AppConfigController().getAppConfig();
    expect(config).toMatchObject({
      minVersion: '1.2.0',
      androidStoreUrl: 'https://play.example/app',
      iosStoreUrl: 'https://apps.example/app',
    });
  });

  it('keeps nested capabilities fail-closed and never exposes rollout secrets', () => {
    process.env.KPB_COMPETITION_READINESS_ENABLED = 'true';
    process.env.KPB_SUCCESS_LAB_ENABLED = 'true';
    process.env.KPB_AI_DIAGNOSTIC_ENABLED = 'true';
    process.env.KPB_AI_DIAGNOSTIC_KILL_SWITCH = 'false';
    process.env.KPB_OUTCOME_EVIDENCE_ENABLED = 'true';
    process.env.KPB_SUCCESS_LAB_PILOT_COUNTRIES = ' ne, SN,ci ';
    process.env.KPB_SUCCESS_LAB_ROLLOUT_PERCENT = '140';
    process.env.KPB_FEATURE_ROLLOUT_SECRET = 'must-not-leak';

    const config = new AppConfigController().getAppConfig();

    expect(config.features).toMatchObject({
      competitionReadiness: true,
      successLab: true,
      aiDiagnostic: true,
      outcomeEvidence: true,
    });
    expect(config.successLabRollout).toEqual({
      countryCodes: ['NE', 'SN', 'CI'],
      percent: 100,
    });
    expect(JSON.stringify(config)).not.toContain('must-not-leak');
  });

  // Le jour du lancement, l'exploitation ne bascule QU'UNE variable. Si le
  // teaser pouvait rester allumé à côté de l'espace réel, l'app afficherait
  // « en préparation » et l'espace vivant en même temps — et personne ne le
  // verrait depuis un tableau de bord.
  it('retires the EEF teaser as soon as the real space opens', () => {
    process.env.KPB_EEF_TEASER_ENABLED = 'true';
    process.env.KPB_EEF_ENABLED = 'true';

    const config = new AppConfigController().getAppConfig();

    expect(config.features.eef).toBe(true);
    expect(config.features.eefTeaser).toBe(false);
  });

  it('serves the EEF teaser while the real space is still closed', () => {
    process.env.KPB_EEF_TEASER_ENABLED = 'true';

    const config = new AppConfigController().getAppConfig();

    expect(config.features.eefTeaser).toBe(true);
    expect(config.features.eef).toBe(false);
  });

  // `eefSpace` ouvre l'espace réel pour la seule build 54. Il ne peut PAS
  // passer par `eef`, que les builds 49 à 53 lisent aussi : pour elles, `eef`
  // retire la vitrine et affiche un espace vide.
  describe("eefSpace — l'ouverture de l'espace pour la seule build 54", () => {
    it('est fermé par défaut', () => {
      expect(new AppConfigController().getAppConfig().features.eefSpace).toBe(
        false,
      );
    });

    it("s'ouvre SANS toucher à la vitrine ni à `eef` que lisent les builds ≤ 53", () => {
      process.env.KPB_EEF_TEASER_ENABLED = 'true';
      process.env.KPB_EEF_SPACE_ENABLED = 'true';

      const { features } = new AppConfigController().getAppConfig();

      expect(features.eefSpace).toBe(true);
      // Ce que voit une build 53 n'a pas bougé d'un octet.
      expect(features.eefTeaser).toBe(true);
      expect(features.eef).toBe(false);
    });

    it("ne s'ouvre pas sur une autre valeur que « true »", () => {
      for (const value of ['1', 'yes', 'on', 'false', '', 'TRUEISH']) {
        process.env.KPB_EEF_SPACE_ENABLED = value;
        expect(new AppConfigController().getAppConfig().features.eefSpace).toBe(
          false,
        );
      }
      process.env.KPB_EEF_SPACE_ENABLED = ' TRUE ';
      expect(new AppConfigController().getAppConfig().features.eefSpace).toBe(
        true,
      );
    });

    it("l'ancien commutateur `eef` ouvre aussi l'espace de la 54", () => {
      process.env.KPB_EEF_ENABLED = 'true';

      const { features } = new AppConfigController().getAppConfig();

      expect(features.eef).toBe(true);
      expect(features.eefSpace).toBe(true);
    });

    it("éteindre `eefSpace` ne rallume ni ne retire rien d'autre", () => {
      process.env.KPB_EEF_TEASER_ENABLED = 'true';
      process.env.KPB_EEF_SPACE_ENABLED = 'false';

      expect(new AppConfigController().getAppConfig().features).toMatchObject({
        eefTeaser: true,
        eef: false,
        eefSpace: false,
      });
    });
  });

  // `eefHelpBubble` et `eefPrivateSchools` : deux interrupteurs de build 56,
  // FERMÉS par défaut et INDÉPENDANTS de tout le reste. Ils ne suivent ni `eef`
  // (l'ancien commutateur, qui ouvre `eefSpace` partout), ni `eefSpace` : ouvrir
  // l'espace ne doit jamais allumer, par ricochet, une bulle de contact ou la
  // mention des écoles privées.
  describe.each([
    ['eefHelpBubble', 'KPB_EEF_HELP_BUBBLE_ENABLED', 'eefPrivateSchools'],
    ['eefPrivateSchools', 'KPB_EEF_PRIVATE_SCHOOLS_ENABLED', 'eefHelpBubble'],
  ] as const)(
    '%s — interrupteur serveur fermé par défaut',
    (key, envVar, other) => {
      it('est fermé quand la variable est absente (ancien .env, premier déploiement)', () => {
        const { features } = new AppConfigController().getAppConfig();
        expect(features[key]).toBe(false);
      });

      it('est SERVI comme booléen strict, jamais absent de la réponse', () => {
        const { features } = new AppConfigController().getAppConfig();
        expect(Object.keys(features)).toContain(key);
        expect(typeof features[key]).toBe('boolean');
      });

      it("ne s'ouvre pas sur une autre valeur que « true »", () => {
        for (const value of ['1', 'yes', 'on', 'false', '', 'TRUEISH']) {
          process.env[envVar] = value;
          expect(new AppConfigController().getAppConfig().features[key]).toBe(
            false,
          );
        }
        process.env[envVar] = ' TRUE ';
        expect(new AppConfigController().getAppConfig().features[key]).toBe(
          true,
        );
      });

      it("s'ouvre SANS toucher à l'espace, à la vitrine, à `eef` ni à l'autre interrupteur", () => {
        process.env.KPB_EEF_TEASER_ENABLED = 'true';
        process.env[envVar] = 'true';

        const { features } = new AppConfigController().getAppConfig();

        expect(features[key]).toBe(true);
        expect(features[other]).toBe(false);
        expect(features.eefSpace).toBe(false);
        expect(features.eef).toBe(false);
        expect(features.eefTeaser).toBe(true);
      });

      it("ne suit NI l'ancien commutateur `eef` NI `eefSpace`", () => {
        process.env.KPB_EEF_ENABLED = 'true';
        process.env.KPB_EEF_SPACE_ENABLED = 'true';

        const { features } = new AppConfigController().getAppConfig();

        expect(features.eef).toBe(true);
        expect(features.eefSpace).toBe(true);
        expect(features[key]).toBe(false);
      });

      it("l'éteindre ne rallume ni ne retire rien d'autre", () => {
        process.env.KPB_EEF_TEASER_ENABLED = 'true';
        process.env.KPB_EEF_SPACE_ENABLED = 'true';
        process.env[envVar] = 'false';

        expect(new AppConfigController().getAppConfig().features).toMatchObject(
          {
            eefTeaser: true,
            eef: false,
            eefSpace: true,
            [key]: false,
          },
        );
      });
    },
  );

  // Une faute de frappe dans une variable de déploiement ne doit pas faire
  // annoncer « Invalid Date », ni — pire — faire retomber sur maintenant, ce
  // qui annoncerait une campagne s'ouvrant à l'instant où l'écran s'ouvre.
  it('serves null rather than a guess for an unparseable campaign date', () => {
    process.env.KPB_EEF_CAMPAIGN_OPENS_AT = 'pas-une-date';
    process.env.KPB_EEF_CAMPAIGN_CLOSES_AT = '   ';

    const config = new AppConfigController().getAppConfig();

    expect(config.eefCampaign.opensAt).toBeNull();
    expect(config.eefCampaign.closesAt).toBeNull();
  });

  // Le Niger : la source officielle de l'ambassade dit que le traitement des
  // dossiers d'étudiants nigériens est impossible. Annoncer une ouverture leur
  // ferait engager une démarche que l'État français déclare inopérante. La
  // liste est SERVIE pour qu'une réouverture n'attende pas un passage au store.
  it('serves the suspended-country list, trimmed and de-duplicated', () => {
    process.env.KPB_EEF_SUSPENDED_COUNTRIES = ' Niger , NE ,, Niger ';

    const config = new AppConfigController().getAppConfig();

    expect(config.eefCampaign.suspendedCountries).toEqual(['Niger', 'NE']);
  });

  // PAS de mise en majuscules, contrairement aux codes pays du Success Lab : la
  // liste est comparée à un `countryOfResidence` qui porte un nom français. La
  // normalisation est le travail du client, qui sait ce qu'il compare.
  it('keeps the operator spelling on the wire', () => {
    process.env.KPB_EEF_SUSPENDED_COUNTRIES = "Côte d'Ivoire";

    const config = new AppConfigController().getAppConfig();

    expect(config.eefCampaign.suspendedCountries).toEqual(["Côte d'Ivoire"]);
  });

  // ## Le fil porte des JOURS, pas des instants
  //
  // Ce bloc remplace un test intitulé « normalizes configured campaign dates to
  // ISO instants », qui figeait exactement la faute : la normalisation en
  // instant était le défaut, et un test la déclarait contrat.
  //
  // Une date de campagne est une date d'HORLOGE MURALE. Servir un instant le
  // laisse reprojeter dans le fuseau du lecteur, et « le 1er octobre » devient
  // « le 30 septembre » pour une partie du public — ou pour la totalité, selon
  // ce que l'exploitation a tapé.
  describe("la fenêtre de campagne est servie en jours d'horloge murale", () => {
    // LE test. Ces quatre écritures désignent des instants différents et le
    // MÊME jour administratif ; le fil doit porter « 2026-10-01 » pour les
    // quatre. La troisième est le cas de production : l'heure de Paris, réflexe
    // naturel pour une procédure française, faisait servir
    // « 2026-09-30T22:00:00.000Z » — donc le 30 septembre pour TOUT LE MONDE,
    // Dakar, Bamako, Abidjan, Niamey et Douala compris.
    it.each([
      '2026-10-01',
      '2026-10-01T00:00:00Z',
      '2026-10-01T00:00:00+02:00',
      '2026-10-01T23:30:00-05:00',
    ])('« %s » est servi « 2026-10-01 »', (written) => {
      process.env.KPB_EEF_CAMPAIGN_OPENS_AT = ` ${written} `;

      const config = new AppConfigController().getAppConfig();

      expect(config.eefCampaign.opensAt).toBe('2026-10-01');
    });

    it('ne laisse aucune heure sur le fil', () => {
      // Une heure survivante réintroduirait la possibilité d'un décalage dès
      // qu'un lecteur — client mobile d'aujourd'hui ou d'ailleurs — la parserait
      // en instant.
      process.env.KPB_EEF_CAMPAIGN_OPENS_AT = '2026-10-01T00:00:00Z';
      process.env.KPB_EEF_CAMPAIGN_CLOSES_AT = '2026-12-15T23:59:00Z';

      const config = new AppConfigController().getAppConfig();

      expect(config.eefCampaign.opensAt).toBe('2026-10-01');
      expect(config.eefCampaign.closesAt).toBe('2026-12-15');
      for (const served of [
        config.eefCampaign.opensAt,
        config.eefCampaign.closesAt,
      ]) {
        expect(served).toMatch(/^\d{4}-\d{2}-\d{2}$/);
      }
    });

    // `new Date(Date.UTC(2026, 12, 1))` vaut janvier 2027 et un 30 février
    // devient le 2 mars : servir une date normalisée, c'est servir une date que
    // personne n'a écrite, indistinguable d'une information pour qui la lit.
    it.each([
      '2026-13-01',
      '2026-02-30',
      '2026-00-10',
      '2026-10-32',
      '26-10-01',
      '2026-1-5',
      'demain',
    ])('« %s » ne produit aucune date', (written) => {
      process.env.KPB_EEF_CAMPAIGN_OPENS_AT = written;

      const config = new AppConfigController().getAppConfig();

      expect(config.eefCampaign.opensAt).toBeNull();
    });
  });

  // ── XC-09 — la version RECOMMANDÉE, par opposition à la version minimale ──
  describe('usVisaSuspension — avis des fiches États-Unis', () => {
    it('sert la liste vérifiée le 25/12/2026 quand rien n’est configuré', () => {
      const served = new AppConfigController().getAppConfig().usVisaSuspension;
      expect(served.countries.map((c) => c.code)).toEqual([
        'AF', 'AO', 'AG', 'BJ', 'MM', 'BF', 'BI', 'CG', 'CI', 'CU', 'DM', 'ER', 'GA',
        'GM', 'GQ', 'HT', 'IR', 'LA', 'LY', 'MW', 'ML', 'MR', 'NE', 'NG', 'SN', 'SL',
        'SO', 'SD', 'SS', 'SY', 'TZ', 'TD', 'TG', 'TO', 'VE', 'YE', 'ZM', 'ZW',
      ]);
      expect(served.countries).toContainEqual({ code: 'TD', nameFr: 'Tchad', nameEn: 'Chad' });
      expect(served.visaTypes).toEqual(['F', 'M', 'J']);
      expect(served.lastVerifiedAt).toBe('2026-12-25');
      expect(served.sourceUrl).toMatch(/^https:\/\/travel\.state\.gov\//);
    });

    it('suit la variable, sans nouvelle build', () => {
      process.env.KPB_US_VISA_SUSPENDED_COUNTRIES = ' ng, sl ,NG ';
      process.env.KPB_US_VISA_SUSPENSION_VERIFIED_AT = '2026-11-02';
      const served = new AppConfigController().getAppConfig().usVisaSuspension;
      expect(served.countries).toEqual([
        { code: 'NG', nameFr: 'Nigeria', nameEn: 'Nigeria' },
        { code: 'SL', nameFr: 'Sierra Leone', nameEn: 'Sierra Leone' },
      ]);
      expect(served.lastVerifiedAt).toBe('2026-11-02');
    });

    it('`none` retire l’avis ; une valeur illisible garde le défaut', () => {
      process.env.KPB_US_VISA_SUSPENDED_COUNTRIES = 'none';
      expect(new AppConfigController().getAppConfig().usVisaSuspension.countries).toEqual([]);
      process.env.KPB_US_VISA_SUSPENDED_COUNTRIES = 'Burkina;Mali';
      expect(
        new AppConfigController().getAppConfig().usVisaSuspension.countries,
      ).toHaveLength(38);
    });

    it('une liste personnalisée sans date ne prend pas la date du défaut', () => {
      process.env.KPB_US_VISA_SUSPENDED_COUNTRIES = 'BF';
      process.env.KPB_US_VISA_SUSPENSION_VERIFIED_AT = '2026-02-30';
      expect(new AppConfigController().getAppConfig().usVisaSuspension.lastVerifiedAt).toBeNull();
    });

    it('n’ouvre qu’une source https', () => {
      process.env.KPB_US_VISA_SUSPENSION_SOURCE_URL = 'javascript:alert(1)';
      expect(new AppConfigController().getAppConfig().usVisaSuspension.sourceUrl).toMatch(
        /^https:\/\/travel\.state\.gov\//,
      );
      process.env.KPB_US_VISA_SUSPENSION_SOURCE_URL = 'https://travel.state.gov/x.html';
      expect(new AppConfigController().getAppConfig().usVisaSuspension.sourceUrl).toBe(
        'https://travel.state.gov/x.html',
      );
    });
  });

  // Build 60 — le quiz d'une fiche pays ne dit plus « éligible » à un élève dont
  // la demande de visa est refusée d'avance.
  describe('studentVisaRestrictions — refus de visa étudiant par destination', () => {
    const served = () => new AppConfigController().getAppConfig().studentVisaRestrictions;
    const destination = (id: string) => {
      const entry = served().find((item) => item.destinationId === id);
      if (!entry) throw new Error(`destination ${id} non servie`);
      return entry;
    };
    const codes = (id: string) => destination(id).countries.map((c) => c.code);

    it('sert exactement le contrat que l’app embarque en repli', () => {
      const fixture: unknown = JSON.parse(
        readFileSync(
          join(
            process.cwd(),
            'src/modules/config/contracts/fixtures/student-visa-restrictions-v1.fixture.json',
          ),
          'utf8',
        ),
      );
      expect(served()).toEqual(fixture);
    });

    it('distingue la nationalité du pays de résidence', () => {
      expect(served().map((r) => [r.destinationId, r.basis])).toEqual([
        ['usa', 'nationality'],
        ['gbr', 'nationality'],
        ['can', 'residence'],
        ['are', 'nationality'],
      ]);
    });

    it('sert les refus relus aux sources officielles le 25/12/2026', () => {
      expect(codes('gbr')).toEqual(['AF', 'CM', 'MM', 'SD']);
      expect(codes('can')).toEqual(['CD', 'SS', 'UG']);
      expect(codes('are')).toEqual(['CD', 'SS']);
      for (const id of ['gbr', 'can', 'are']) {
        expect(destination(id).lastVerifiedAt).toBe('2026-12-25');
      }
      // Seul le Canada annonce une date de fin.
      expect(served().map((r) => r.endsAt)).toEqual([null, null, '2027-02-25', null]);
    });

    it('donne un nom français et anglais à chaque pays, et une source https', () => {
      for (const restriction of served()) {
        expect(restriction.sourceUrl).toMatch(/^https:\/\//);
        for (const country of restriction.countries) {
          expect(country.nameFr).not.toBe(country.code);
          expect(country.nameEn).not.toBe(country.code);
        }
      }
      // La page canadienne existe dans les deux langues : on sert les deux.
      expect(destination('can').sourceUrl).toContain('canada.ca/fr/');
      expect(destination('can').sourceUrlEn).toContain('canada.ca/en/');
    });

    it('l’ancienne clé américaine et la nouvelle disent la même chose', () => {
      process.env.KPB_US_VISA_SUSPENDED_COUNTRIES = 'BF,SL';
      process.env.KPB_US_VISA_SUSPENSION_VERIFIED_AT = '2027-01-03';
      process.env.KPB_US_VISA_SUSPENSION_SOURCE_URL = 'https://travel.state.gov/x.html';
      const legacy = new AppConfigController().getAppConfig().usVisaSuspension;
      const usa = destination('usa');
      expect(codes('usa')).toEqual(['BF', 'SL']);
      expect(legacy).toEqual({
        countries: usa.countries,
        visaTypes: ['F', 'M', 'J'],
        lastVerifiedAt: usa.lastVerifiedAt,
        sourceUrl: usa.sourceUrl,
      });
    });

    it.each([
      ['gbr', 'KPB_UK'],
      ['can', 'KPB_CANADA'],
      ['are', 'KPB_UAE'],
    ])('%s suit ses variables, sans toucher aux autres', (id, prefix) => {
      const untouched = served().filter((r) => r.destinationId !== id);
      process.env[`${prefix}_VISA_SUSPENDED_COUNTRIES`] = ' cm, ml ,CM ';
      process.env[`${prefix}_VISA_SUSPENSION_VERIFIED_AT`] = '2027-01-15';
      process.env[`${prefix}_VISA_SUSPENSION_SOURCE_URL`] = 'https://example.org/visa';

      expect(destination(id)).toMatchObject({
        countries: [
          { code: 'CM', nameFr: 'Cameroun', nameEn: 'Cameroon' },
          { code: 'ML', nameFr: 'Mali', nameEn: 'Mali' },
        ],
        lastVerifiedAt: '2027-01-15',
        sourceUrl: 'https://example.org/visa',
        // L'adresse posée vaut pour les deux langues.
        sourceUrlEn: null,
      });
      expect(served().filter((r) => r.destinationId !== id)).toEqual(untouched);
    });

    it('`none` lève la mesure : la destination reste servie, liste vide', () => {
      process.env.KPB_UK_VISA_SUSPENDED_COUNTRIES = 'none';
      expect(destination('gbr').countries).toEqual([]);
      expect(served()).toHaveLength(4);
    });

    it('une valeur illisible garde la liste vérifiée, jamais « aucun refus »', () => {
      process.env.KPB_UK_VISA_SUSPENDED_COUNTRIES = 'Cameroun;Soudan';
      process.env.KPB_UK_VISA_SUSPENSION_VERIFIED_AT = '25/12/2026';
      process.env.KPB_UK_VISA_SUSPENSION_SOURCE_URL = 'javascript:alert(1)';
      expect(codes('gbr')).toEqual(['AF', 'CM', 'MM', 'SD']);
      expect(destination('gbr').lastVerifiedAt).toBe('2026-12-25');
      expect(destination('gbr').sourceUrl).toMatch(/^https:\/\/www\.gov\.uk\//);
    });

    it('une liste personnalisée n’hérite ni de la date ni de la fin du défaut', () => {
      process.env.KPB_CANADA_VISA_SUSPENDED_COUNTRIES = 'CD';
      expect(destination('can').lastVerifiedAt).toBeNull();
      expect(destination('can').endsAt).toBeNull();
    });

    it('la fin annoncée se prolonge ou se retire sans reposer la liste', () => {
      process.env.KPB_CANADA_VISA_SUSPENSION_ENDS_AT = '2027-08-25';
      expect(destination('can').endsAt).toBe('2027-08-25');
      expect(codes('can')).toEqual(['CD', 'SS', 'UG']);
      process.env.KPB_CANADA_VISA_SUSPENSION_ENDS_AT = 'none';
      expect(destination('can').endsAt).toBeNull();
      process.env.KPB_CANADA_VISA_SUSPENSION_ENDS_AT = '2027-02-30';
      expect(destination('can').endsAt).toBe('2027-02-25');
    });
  });

  describe('recommendedVersion', () => {
    it("est absente tant que l'exploitation n'en pose pas", () => {
      expect(
        new AppConfigController().getAppConfig().recommendedVersion,
      ).toBeNull();
    });

    it('sert la version posée, sans toucher à minVersion', () => {
      process.env.KPB_RECOMMENDED_APP_VERSION = ' 2.3.0 ';

      const config = new AppConfigController().getAppConfig();

      expect(config.recommendedVersion).toBe('2.3.0');
      // Le bandeau doux ne doit jamais bloquer : l'écran bloquant a sa propre
      // clé, qui reste à son défaut.
      expect(config.minVersion).toBe('0.0.0');
    });

    // Une valeur illisible vaut « pas de bandeau », jamais « bandeau pour tous ».
    it.each(['latest', '2.3', '2.3.0+54', 'v2.3.0', '2.3.0-beta', '', '  '])(
      '« %s » ne produit aucune invitation',
      (written) => {
        process.env.KPB_RECOMMENDED_APP_VERSION = written;
        expect(
          new AppConfigController().getAppConfig().recommendedVersion,
        ).toBeNull();
      },
    );
  });

  // ── Build 59 : les leviers des deux mois sans nouvelle build ──────────────
  describe('support.whatsappNumber', () => {
    it("est null par défaut : l'app garde son numéro compilé", () => {
      expect(
        new AppConfigController().getAppConfig().support.whatsappNumber,
      ).toBeNull();
    });

    it('sert le numéro posé, sans espaces ni ponctuation', () => {
      process.env.KPB_APP_WHATSAPP_NUMBER = ' +33 7 68 67 42 92 ';
      expect(
        new AppConfigController().getAppConfig().support.whatsappNumber,
      ).toBe('+33768674292');
    });

    // Un numéro illisible enverrait tous les élèves vers une ligne morte.
    it.each(['0768674292', '33768674292', '+33', 'whatsapp', '+0123456789', ''])(
      '« %s » est ignoré',
      (written) => {
        process.env.KPB_APP_WHATSAPP_NUMBER = written;
        expect(
          new AppConfigController().getAppConfig().support.whatsappNumber,
        ).toBeNull();
      },
    );
  });

  describe('notice', () => {
    it("est null tant que l'exploitation ne pose pas de texte français", () => {
      expect(new AppConfigController().getAppConfig().notice).toBeNull();
      process.env.KPB_APP_NOTICE_EN = 'English only';
      expect(new AppConfigController().getAppConfig().notice).toBeNull();
    });

    it('sert le texte, sa traduction et son lien', () => {
      process.env.KPB_APP_NOTICE_FR =
        '  Maroc : la campagne ferme le\n15 novembre.  ';
      process.env.KPB_APP_NOTICE_EN = 'Morocco: the campaign closes on 15 Nov.';
      process.env.KPB_APP_NOTICE_URL = 'https://www.campusfrance.org/fr';
      expect(new AppConfigController().getAppConfig().notice).toEqual({
        fr: 'Maroc : la campagne ferme le 15 novembre.',
        en: 'Morocco: the campaign closes on 15 Nov.',
        url: 'https://www.campusfrance.org/fr',
      });
    });

    it('sans traduction ni lien, sert le français seul', () => {
      process.env.KPB_APP_NOTICE_FR = 'Maintenance ce soir.';
      expect(new AppConfigController().getAppConfig().notice).toEqual({
        fr: 'Maintenance ce soir.',
        en: null,
        url: null,
      });
    });

    it('écarte un lien qui n’est pas en https et borne la longueur', () => {
      process.env.KPB_APP_NOTICE_FR = 'x'.repeat(500);
      process.env.KPB_APP_NOTICE_URL = 'javascript:alert(1)';
      const notice = new AppConfigController().getAppConfig().notice;
      expect(notice?.fr).toHaveLength(240);
      expect(notice?.url).toBeNull();
    });

    it('ne laisse pas un émoji coupé en deux en fin de texte', () => {
      // 239 lettres puis un émoji (2 unités) : la coupe à 240 tombe au milieu.
      process.env.KPB_APP_NOTICE_FR = `${'x'.repeat(239)}😀 suite`;
      expect(new AppConfigController().getAppConfig().notice?.fr).toBe(
        'x'.repeat(239),
      );
    });
  });

  // ── XC-05 — les sources officielles de ce que l'app affirme ──
  describe('liens officiels de la campagne', () => {
    it('sert la plateforme officielle par défaut', () => {
      expect(
        new AppConfigController().getAppConfig().eefCampaign.platformUrl,
      ).toBe('https://www.campusfrance.org/fr');
    });

    it("sert la plateforme désignée par l'exploitation", () => {
      process.env.KPB_EEF_PLATFORM_URL =
        'https://www.etudes-en-france.example/fr';
      expect(
        new AppConfigController().getAppConfig().eefCampaign.platformUrl,
      ).toBe('https://www.etudes-en-france.example/fr');
    });

    // Ces valeurs sont écrites à la main : aucune ne doit atteindre un bouton
    // « ouvrir », et une faute de frappe retombe sur le lien vérifié.
    it.each([
      'javascript:alert(1)',
      'http://www.campusfrance.org/fr',
      'ftp://exemple.test',
      'https://user:pass@exemple.test/',
      'campusfrance.org',
      'pas une url',
    ])('« %s » est refusée et retombe sur le repli', (written) => {
      process.env.KPB_EEF_PLATFORM_URL = written;
      expect(
        new AppConfigController().getAppConfig().eefCampaign.platformUrl,
      ).toBe('https://www.campusfrance.org/fr');
    });

    it('sert la source officielle du Niger sans rien configurer', () => {
      process.env.KPB_EEF_SUSPENDED_COUNTRIES = 'Niger';

      const { eefCampaign } = new AppConfigController().getAppConfig();

      expect(eefCampaign.suspendedSources).toEqual([
        {
          country: 'Niger',
          url: 'https://ne.diplomatie.gouv.fr/informations-visas',
        },
      ]);
    });

    // Le code que l'exploitation écrit à côté du nom (`Niger,NE`) : un profil
    // saisi « NE » doit voir la source, pas la suspension seule.
    it('sert aussi la source pour le code « NE »', () => {
      process.env.KPB_EEF_SUSPENDED_COUNTRIES = 'Niger,NE';

      const { eefCampaign } = new AppConfigController().getAppConfig();

      expect(eefCampaign.suspendedSources).toEqual([
        {
          country: 'Niger',
          url: 'https://ne.diplomatie.gouv.fr/informations-visas',
        },
        {
          country: 'NE',
          url: 'https://ne.diplomatie.gouv.fr/informations-visas',
        },
      ]);
    });

    // Une `Map` et pas un objet : ces noms existent sur tout objet JS.
    it.each(['__proto__', 'constructor', 'toString', 'hasOwnProperty'])(
      'un pays nommé « %s » ne lit pas la chaîne de prototypes',
      (name) => {
        process.env.KPB_EEF_SUSPENDED_COUNTRIES = name;
        const { eefCampaign } = new AppConfigController().getAppConfig();
        expect(eefCampaign.suspendedSources).toEqual([]);
      },
    );

    it('ne sert une source que pour un pays réellement suspendu', () => {
      // La source du Niger ne doit pas voyager quand personne n'est suspendu :
      // un lien « voici pourquoi » sans suspension serait une accusation sans objet.
      expect(
        new AppConfigController().getAppConfig().eefCampaign.suspendedSources,
      ).toEqual([]);

      process.env.KPB_EEF_SUSPENDED_COUNTRIES = 'Mali';
      expect(
        new AppConfigController().getAppConfig().eefCampaign.suspendedSources,
      ).toEqual([]);
    });

    it('reconnaît le pays quels que soient la casse et les accents', () => {
      process.env.KPB_EEF_SUSPENDED_COUNTRIES = 'NIGER';
      expect(
        new AppConfigController().getAppConfig().eefCampaign.suspendedSources,
      ).toHaveLength(1);
    });

    it("prend la source écrite par l'exploitation avant la source connue", () => {
      process.env.KPB_EEF_SUSPENDED_COUNTRIES = "Niger,Côte d'Ivoire";
      process.env.KPB_EEF_SUSPENDED_SOURCES =
        'Niger|https://ne.exemple.test/a?x=1,2;cote d\u2019ivoire|https://ci.exemple.test/b';

      const { eefCampaign } = new AppConfigController().getAppConfig();

      expect(eefCampaign.suspendedSources).toEqual([
        { country: 'Niger', url: 'https://ne.exemple.test/a?x=1,2' },
        { country: "Côte d'Ivoire", url: 'https://ci.exemple.test/b' },
      ]);
    });

    it('ignore une entrée de source illisible ou non https, sans perdre les autres', () => {
      process.env.KPB_EEF_SUSPENDED_COUNTRIES = 'Niger,Mali';
      process.env.KPB_EEF_SUSPENDED_SOURCES =
        'Niger|javascript:alert(1);sans-separateur;Mali|https://ml.exemple.test/';

      const { eefCampaign } = new AppConfigController().getAppConfig();

      expect(eefCampaign.suspendedSources).toEqual([
        {
          country: 'Niger',
          url: 'https://ne.diplomatie.gouv.fr/informations-visas',
        },
        { country: 'Mali', url: 'https://ml.exemple.test/' },
      ]);
    });
  });

  // ── CAT-M03 — la mention de paternité exigée par la Licence Ouverte 2.0 ──
  describe('eefCatalog', () => {
    it('sert la mention de source et la date de mise à jour', () => {
      const { eefCatalog } = new AppConfigController().getAppConfig();

      expect(eefCatalog.producer).toContain('Enseignement supérieur');
      expect(eefCatalog.licence).toBe('Licence Ouverte 2.0');
      expect(eefCatalog.updatedAt).toMatch(/^\d{4}-\d{2}-\d{2}$/);
      expect(eefCatalog.sources.length).toBeGreaterThan(0);
    });

    it("est servie même quand l'espace est fermé", () => {
      // La mention ne dépend d'aucun drapeau : le pied de l'écran la lit dès
      // qu'il existe, et l'ouverture ne doit pas dépendre d'une variable de plus.
      const config = new AppConfigController().getAppConfig();
      expect(config.features.eefSpace).toBe(false);
      expect(config.eefCatalog).toBeDefined();
    });
  });

  it('cannot expose a child capability while the parent gate is disabled', () => {
    process.env.KPB_COMPETITION_READINESS_ENABLED = 'false';
    process.env.KPB_SUCCESS_LAB_ENABLED = 'true';
    process.env.KPB_AI_DIAGNOSTIC_ENABLED = 'true';
    process.env.KPB_AI_DIAGNOSTIC_KILL_SWITCH = 'false';
    process.env.KPB_OUTCOME_EVIDENCE_ENABLED = 'true';

    const config = new AppConfigController().getAppConfig();

    expect(config.features.successLab).toBe(false);
    expect(config.features.aiDiagnostic).toBe(false);
    expect(config.features.outcomeEvidence).toBe(false);
  });

  // Les liens de store alimentent un écran qu'on ne peut pas fermer : une
  // valeur d'exploitation mal écrite ne doit pas le verrouiller sur un lien mort.
  describe('liens de store', () => {
    it.each([
      'javascript:alert(1)',
      'http://play.example/app',
      'play.example/app',
      'https://user:pass@play.example/app',
      'pas une url',
    ])('« %s » retombe sur la fiche publiée', (written) => {
      process.env.KPB_ANDROID_STORE_URL = written;
      process.env.KPB_IOS_STORE_URL = written;

      const config = new AppConfigController().getAppConfig();

      expect(config.androidStoreUrl).toContain('id=com.karatou.android');
      expect(config.iosStoreUrl).toContain('id1128659292');
    });

    it('une valeur https bien formée est servie (espaces retirés)', () => {
      process.env.KPB_ANDROID_STORE_URL = ' https://play.example/app ';
      expect(new AppConfigController().getAppConfig().androidStoreUrl).toBe(
        'https://play.example/app',
      );
    });
  });

  // Chantiers G et K : interrupteurs OUVERTS par défaut. Ils servent à COUPER
  // une fonction sur les téléphones installés ; une variable absente, vide ou
  // mal tapée ne doit jamais l'éteindre — seul `false` le fait.
  const followSwitches = [
    ['followPushPrimer', 'KPB_FOLLOW_PUSH_PRIMER_ENABLED'],
    ['storeReviewPrompt', 'KPB_STORE_REVIEW_PROMPT_ENABLED'],
    ['followOpeningAlert', 'KPB_FOLLOW_OPENING_ALERT_ENABLED'],
    ['openingAlertToggle', 'KPB_OPENING_ALERT_TOGGLE_ENABLED'],
    ['followedScholarships', 'KPB_FOLLOWED_SCHOLARSHIPS_ENABLED'],
    ['notificationsUnreadCount', 'KPB_NOTIFICATIONS_UNREAD_COUNT_ENABLED'],
    ['followedScholarshipOptOut', 'KPB_FOLLOWED_SCHOLARSHIP_OPT_OUT_ENABLED'],
    ['homeFollowedEntry', 'KPB_HOME_FOLLOWED_ENTRY_ENABLED'],
    ['homeNextStep', 'KPB_HOME_NEXT_STEP_ENABLED'],
    ['homeScholarships', 'KPB_HOME_SCHOLARSHIPS_ENABLED'],
    ['homeDeadlines', 'KPB_HOME_DEADLINES_ENABLED'],
    ['homePartners', 'KPB_HOME_PARTNERS_ENABLED'],
    ['homeIntelligence', 'KPB_HOME_INTELLIGENCE_ENABLED'],
    ['homeParcours', 'KPB_HOME_PARCOURS_ENABLED'],
    ['homeCounselor', 'KPB_HOME_COUNSELOR_ENABLED'],
  ] as const;

  describe.each(followSwitches)('%s — interrupteur ouvert par défaut', (key, envVar) => {
    afterEach(() => {
      delete process.env[envVar];
    });

    it('est ouvert quand la variable est absente', () => {
      delete process.env[envVar];
      expect(new AppConfigController().getAppConfig().features[key]).toBe(true);
    });

    it('reste ouvert sur toute valeur autre que « false »', () => {
      for (const value of ['', 'true', '0', 'no', 'off', 'flase']) {
        process.env[envVar] = value;
        expect(new AppConfigController().getAppConfig().features[key]).toBe(true);
      }
    });

    it('se ferme sur « false », sans toucher aux autres', () => {
      process.env[envVar] = ' FALSE ';
      const { features } = new AppConfigController().getAppConfig();
      expect(features[key]).toBe(false);
      for (const [other] of followSwitches) {
        if (other !== key) expect(features[other]).toBe(true);
      }
    });
  });

  // « Mes 10 bourses » (chantier D) : FERMÉ par défaut, seule `true` l'ouvre,
  // et il ne touche à aucun autre interrupteur.
  describe('scholarshipMatch — fermé par défaut', () => {
    it('est fermé quand la variable est absente, vide ou mal tapée', () => {
      for (const value of [undefined, '', 'false', '1', 'yes', 'on', 'ture']) {
        if (value === undefined) delete process.env.KPB_SCHOLARSHIP_MATCH_ENABLED;
        else process.env.KPB_SCHOLARSHIP_MATCH_ENABLED = value;
        expect(new AppConfigController().getAppConfig().features.scholarshipMatch).toBe(false);
      }
    });

    it('s’ouvre sur « true » (casse et espaces tolérés), sans rien ouvrir d’autre', () => {
      const closed = new AppConfigController().getAppConfig().features;
      process.env.KPB_SCHOLARSHIP_MATCH_ENABLED = ' TRUE ';
      const opened = new AppConfigController().getAppConfig().features;
      expect(opened.scholarshipMatch).toBe(true);
      expect({ ...opened, scholarshipMatch: false }).toEqual(closed);
    });
  });

  describe('courses — fermé par défaut', () => {
    it('est fermé quand la variable est absente, vide ou mal tapée', () => {
      for (const value of [undefined, '', 'false', '1', 'yes']) {
        if (value === undefined) delete process.env.KPB_COURSES_ENABLED;
        else process.env.KPB_COURSES_ENABLED = value;
        expect(new AppConfigController().getAppConfig().features.courses).toBe(false);
      }
    });

    it('s’ouvre sur « true » sans rien ouvrir d’autre', () => {
      delete process.env.KPB_COURSES_ENABLED;
      const closed = new AppConfigController().getAppConfig().features;
      process.env.KPB_COURSES_ENABLED = 'true';
      const opened = new AppConfigController().getAppConfig().features;
      delete process.env.KPB_COURSES_ENABLED;
      expect(opened.courses).toBe(true);
      expect({ ...opened, courses: false }).toEqual(closed);
    });
  });

  // Onboarding « la valeur d'abord » (chantier I3) : FERMÉ par défaut, seule
  // `true` l'ouvre, et il ne touche à aucun autre interrupteur.
  describe('onboardingV2 — fermé par défaut', () => {
    it('est fermé quand la variable est absente, vide ou mal tapée', () => {
      for (const value of [undefined, '', 'false', '1', 'yes', 'on', 'ture']) {
        if (value === undefined) delete process.env.KPB_ONBOARDING_V2_ENABLED;
        else process.env.KPB_ONBOARDING_V2_ENABLED = value;
        expect(new AppConfigController().getAppConfig().features.onboardingV2).toBe(false);
      }
    });

    it('s’ouvre sur « true » (casse et espaces tolérés), sans rien ouvrir d’autre', () => {
      delete process.env.KPB_ONBOARDING_V2_ENABLED;
      const closed = new AppConfigController().getAppConfig().features;
      process.env.KPB_ONBOARDING_V2_ENABLED = ' TRUE ';
      const opened = new AppConfigController().getAppConfig().features;
      expect(opened.onboardingV2).toBe(true);
      expect({ ...opened, onboardingV2: false }).toEqual(closed);
    });
  });

  describe('community — fermé par défaut', () => {
    it('est fermé quand la variable est absente, vide ou mal tapée', () => {
      for (const value of [undefined, '', 'false', '1', 'yes', 'on', 'ture']) {
        if (value === undefined) delete process.env.KPB_COMMUNITY_ENABLED;
        else process.env.KPB_COMMUNITY_ENABLED = value;
        expect(new AppConfigController().getAppConfig().features.community).toBe(false);
      }
    });

    it('s’ouvre sur « true » (casse et espaces tolérés), sans rien ouvrir d’autre', () => {
      delete process.env.KPB_COMMUNITY_ENABLED;
      const closed = new AppConfigController().getAppConfig().features;
      process.env.KPB_COMMUNITY_ENABLED = ' TRUE ';
      const opened = new AppConfigController().getAppConfig().features;
      expect(opened.community).toBe(true);
      expect({ ...opened, community: false }).toEqual(closed);
    });

    it('ne dépend pas de KPB_MVP_ONLY (qui ne garde que l’ancien écran)', () => {
      const previous = process.env.KPB_MVP_ONLY;
      process.env.KPB_MVP_ONLY = 'false';
      delete process.env.KPB_COMMUNITY_ENABLED;
      expect(new AppConfigController().getAppConfig().features.community).toBe(false);
      if (previous === undefined) delete process.env.KPB_MVP_ONLY;
      else process.env.KPB_MVP_ONLY = previous;
    });
  });

  describe('interrupteurs des notifications automatiques', () => {
    const keys = ['KPB_NEW_SCHOLARSHIP_PUSH_ENABLED', 'KPB_DAILY_CONTENT_ENABLED'] as const;
    const before = keys.map((k) => process.env[k]);
    afterEach(() => {
      keys.forEach((k, i) => {
        if (before[i] === undefined) delete process.env[k];
        else process.env[k] = before[i];
      });
    });

    it('fermés par défaut ; chacun s’ouvre seul, sans rien ouvrir d’autre', () => {
      keys.forEach((k) => delete process.env[k]);
      const closed = new AppConfigController().getAppConfig().features;
      expect(closed.newScholarshipAlerts).toBe(false);
      expect(closed.dailyContent).toBe(false);
      process.env.KPB_NEW_SCHOLARSHIP_PUSH_ENABLED = 'true';
      const one = new AppConfigController().getAppConfig().features;
      expect(one).toEqual({ ...closed, newScholarshipAlerts: true });
      process.env.KPB_DAILY_CONTENT_ENABLED = 'true';
      const two = new AppConfigController().getAppConfig().features;
      expect(two).toEqual({ ...closed, newScholarshipAlerts: true, dailyContent: true });
    });
  });

  describe('assistBridge — vrai seulement en mode « on »', () => {
    it('est faux en shadow (défaut), off ou valeur mal tapée', () => {
      for (const value of [undefined, '', 'shadow', 'off', 'ON?', 'true']) {
        if (value === undefined) delete process.env.KPB_ASSIST_BRIDGE_MODE;
        else process.env.KPB_ASSIST_BRIDGE_MODE = value;
        expect(new AppConfigController().getAppConfig().features.assistBridge).toBe(false);
      }
    });

    it('s’ouvre sur « on » (casse et espaces tolérés), sans rien ouvrir d’autre', () => {
      delete process.env.KPB_ASSIST_BRIDGE_MODE;
      const closed = new AppConfigController().getAppConfig().features;
      process.env.KPB_ASSIST_BRIDGE_MODE = ' ON ';
      const opened = new AppConfigController().getAppConfig().features;
      expect(opened.assistBridge).toBe(true);
      expect({ ...opened, assistBridge: false }).toEqual(closed);
    });
  });

  // Parrainage côté app (build 57) : trois interrupteurs FERMÉS par défaut et
  // INDÉPENDANTS — ouvrir l'un n'en ouvre aucun autre.
  describe.each([
    ['referralInstallReferrer', 'KPB_REFERRAL_INSTALL_REFERRER_ENABLED'],
    ['referralOnboardingCode', 'KPB_REFERRAL_ONBOARDING_CODE_ENABLED'],
    ['referralLeaderboard', 'KPB_REFERRAL_LEADERBOARD_ENABLED'],
  ] as const)('%s — fermé par défaut, indépendant', (key, envVar) => {
    it('est fermé quand la variable est absente, vide ou mal tapée', () => {
      for (const value of [undefined, '', 'false', '1', 'yes', 'on', 'ture']) {
        if (value === undefined) delete process.env[envVar];
        else process.env[envVar] = value;
        const { features } = new AppConfigController().getAppConfig();
        expect(Object.keys(features)).toContain(key);
        expect(features[key]).toBe(false);
      }
    });

    it('s’ouvre sur « true » (casse et espaces tolérés), sans rien ouvrir d’autre', () => {
      delete process.env[envVar];
      const closed = new AppConfigController().getAppConfig().features;
      process.env[envVar] = ' TRUE ';
      const opened = new AppConfigController().getAppConfig().features;
      expect(opened[key]).toBe(true);
      expect({ ...opened, [key]: false }).toEqual(closed);
    });
  });
});
