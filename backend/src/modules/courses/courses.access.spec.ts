import {
  COURSE_ACCESS_WEBHOOK_MIN_SECRET_LENGTH,
  CourseAccessWebhookController,
  courseAccessWebhookSecret,
  secretsMatch,
} from './course-access-webhook.controller';
import { CoursesEnabledGuard, isCoursesEnabled } from './courses.feature';
import { courseTrackInfo, lessonTypeLabel } from './courses.labels';
import type { CoursesService } from './courses.service';
import { lessonHasVideo, normalizeEmail } from './courses.service';

describe('cours — drapeau côté serveur', () => {
  const previous = process.env.KPB_COURSES_ENABLED;
  afterEach(() => {
    if (previous === undefined) delete process.env.KPB_COURSES_ENABLED;
    else process.env.KPB_COURSES_ENABLED = previous;
  });

  it('fermé par défaut ; seule la valeur « true » ouvre', () => {
    delete process.env.KPB_COURSES_ENABLED;
    expect(isCoursesEnabled()).toBe(false);
    process.env.KPB_COURSES_ENABLED = '1';
    expect(isCoursesEnabled()).toBe(false);
    process.env.KPB_COURSES_ENABLED = ' TRUE ';
    expect(isCoursesEnabled()).toBe(true);
  });

  it('fermé : les routes élève répondent 404 courses_disabled', () => {
    delete process.env.KPB_COURSES_ENABLED;
    try {
      new CoursesEnabledGuard().canActivate();
      throw new Error('le garde aurait dû refuser');
    } catch (error) {
      expect((error as { getStatus(): number }).getStatus()).toBe(404);
      expect((error as { getResponse(): unknown }).getResponse()).toMatchObject({
        code: 'courses_disabled',
      });
    }
    process.env.KPB_COURSES_ENABLED = 'true';
    expect(new CoursesEnabledGuard().canActivate()).toBe(true);
  });
});

describe('cours — libellés servis', () => {
  it('familles connues : titre et rang ; inconnue : null (repli de l’app)', () => {
    expect(courseTrackInfo('hsk')?.title.fr).toBe('Chinois · HSK');
    expect(courseTrackInfo('english')?.title).toEqual({ fr: 'Anglais', en: 'English' });
    expect(courseTrackInfo('english')!.rank).toBeGreaterThan(courseTrackInfo('csca')!.rank);
    expect(courseTrackInfo('toString')).toBeNull();
    expect(courseTrackInfo('espagnol')).toBeNull();
  });

  it('types de leçon du cours d’anglais : tous libellés', () => {
    for (const type of [
      'cours', 'grammar', 'review', 'vocab', 'writing', 'listening', 'reading',
      'quiz', 'speaking', 'exam-task', 'test', 'dialogue',
    ]) {
      expect(lessonTypeLabel(type)?.fr).toBeTruthy();
    }
    expect(lessonTypeLabel('constructor')).toBeNull();
  });
});

describe('cours — petites règles', () => {
  it('une leçon sans identifiant de vidéo n’est pas servie', () => {
    expect(lessonHasVideo({ youtubeVideoId: 'abcdefghijk' })).toBe(true);
    expect(lessonHasVideo({ youtubeVideoId: null })).toBe(false);
    expect(lessonHasVideo({ youtubeVideoId: '  ' })).toBe(false);
  });

  it('e-mail comparé sans espaces et en minuscules', () => {
    expect(normalizeEmail('  Awa.Diallo@Example.TEST ')).toBe('awa.diallo@example.test');
  });
});

describe('cours — entrée n8n', () => {
  const previous = process.env.KPB_COURSE_ACCESS_WEBHOOK_SECRET;
  const secret = 's'.repeat(COURSE_ACCESS_WEBHOOK_MIN_SECRET_LENGTH);
  const body = { email: 'a@example.test', courses: ['hsk-2'] };
  const apply = jest.fn().mockResolvedValue({ ok: true });
  const controller = new CourseAccessWebhookController({
    applyAccessWebhook: apply,
  } as unknown as CoursesService);

  afterEach(() => {
    apply.mockClear();
    if (previous === undefined) delete process.env.KPB_COURSE_ACCESS_WEBHOOK_SECRET;
    else process.env.KPB_COURSE_ACCESS_WEBHOOK_SECRET = previous;
  });

  it('fermée (404) sans secret, ou avec un secret trop court', () => {
    delete process.env.KPB_COURSE_ACCESS_WEBHOOK_SECRET;
    expect(courseAccessWebhookSecret()).toBeNull();
    expect(() => controller.apply(secret, body)).toThrow('Not Found');
    process.env.KPB_COURSE_ACCESS_WEBHOOK_SECRET = 'court';
    expect(() => controller.apply('court', body)).toThrow('Not Found');
    expect(apply).not.toHaveBeenCalled();
  });

  it('secret absent ou faux : 401, rien n’est écrit', () => {
    process.env.KPB_COURSE_ACCESS_WEBHOOK_SECRET = secret;
    expect(() => controller.apply(undefined, body)).toThrow('Invalid webhook secret');
    expect(() => controller.apply(`${secret}x`, body)).toThrow('Invalid webhook secret');
    expect(() => controller.apply('', body)).toThrow('Invalid webhook secret');
    expect(apply).not.toHaveBeenCalled();
  });

  it('bon secret : la demande passe, signée « webhook:n8n »', async () => {
    process.env.KPB_COURSE_ACCESS_WEBHOOK_SECRET = secret;
    await controller.apply(secret, body);
    expect(apply).toHaveBeenCalledWith(body, 'webhook:n8n');
    expect(secretsMatch(secret, secret)).toBe(true);
    expect(secretsMatch('a', 'b')).toBe(false);
  });
});
