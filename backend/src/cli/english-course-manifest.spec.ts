import { defaultCourseAccess, parseCourseManifest } from './course-manifest.cli';
import { adaptEnglishManifest, youtubeIdFromUrl } from './english-course-manifest';

const lesson = (order: number, over: Record<string, unknown> = {}) => ({
  order,
  titleFr: `Leçon ${order}`,
  titleEn: `Lesson ${order}`,
  durationSeconds: 300,
  youtubeUrl: '',
  isFreePreview: order === 1,
  file: `out/anglais-1-fondations/${String(order).padStart(2, '0')}-lecon.mp4`,
  type: 'grammar',
  ...over,
});
const mod = (displayOrder: number, lessons: unknown[], over: Record<string, unknown> = {}) => ({
  id: `anglais-${displayOrder}-module`,
  titleFr: `Module ${displayOrder}`,
  titleEn: `Module ${displayOrder}`,
  descriptionFr: 'Description',
  descriptionEn: 'Description',
  requiresPass: true,
  displayOrder,
  lessons,
  ...over,
});

describe('Cours d’anglais → format de l’import', () => {
  it('lit une adresse YouTube sous toutes ses formes, refuse le reste', () => {
    for (const url of [
      'https://www.youtube.com/watch?v=dQw4w9WgXcQ',
      'https://youtu.be/dQw4w9WgXcQ?si=abc',
      'https://m.youtube.com/watch?v=dQw4w9WgXcQ&t=10s',
      'https://www.youtube.com/embed/dQw4w9WgXcQ',
      'https://www.youtube.com/shorts/dQw4w9WgXcQ',
      'dQw4w9WgXcQ',
    ]) {
      expect(youtubeIdFromUrl(url)).toBe('dQw4w9WgXcQ');
    }
    for (const bad of ['https://vimeo.com/123', 'https://youtube.com/watch?v=court', 'n’importe quoi', 'https://evil.example/watch?v=dQw4w9WgXcQ']) {
      expect(youtubeIdFromUrl(bad)).toBeNull();
    }
  });

  it('module → cours de la famille english, niveau = ordre ; 1 et 2 ouverts, la suite réservée', () => {
    const { manifest, errors } = adaptEnglishManifest({ modules: [mod(1, [lesson(1)]), mod(2, [lesson(1)]), mod(3, [lesson(1)])] });
    expect(errors).toEqual([]);
    const parsed = parseCourseManifest(manifest, { allowMissingVideos: true });
    expect(parsed.errors).toEqual([]);
    expect(parsed.courses.map((c) => [c.slug, c.track, c.level])).toEqual([
      ['anglais-1-module', 'english', 1],
      ['anglais-2-module', 'english', 2],
      ['anglais-3-module', 'english', 3],
    ]);
    expect(parsed.courses.map((c) => defaultCourseAccess(c))).toEqual(['free', 'free', 'granted']);
    // Ni prix ni « pass » ne passent dans ce que lit l'import.
    expect(JSON.stringify(manifest)).not.toMatch(/requiresPass|isFreePreview|"file"/);
  });

  it('slug de leçon = nom du fichier ; lien vide = leçon à venir ; lien illisible = erreur', () => {
    const { manifest, errors, summary } = adaptEnglishManifest({
      modules: [
        mod(1, [
          lesson(1, { file: 'out/anglais-1-fondations/01-se-présenter.mp4', youtubeUrl: 'https://youtu.be/dQw4w9WgXcQ' }),
          lesson(2, { file: '' }),
        ]),
      ],
    });
    expect(errors).toEqual([]);
    const lessons = manifest.modules[0].lessons as Array<Record<string, unknown>>;
    expect(lessons.map((l) => [l.slug, l.youtubeVideoId])).toEqual([
      ['01-se-presenter', 'dQw4w9WgXcQ'],
      ['lecon-02', null],
    ]);
    expect(summary[0]).toMatchObject({ lessons: 2, withVideo: 1 });
    // Sans l'option, l'import refuse la leçon sans vidéo : rien ne passe par oubli.
    expect(parseCourseManifest(manifest).errors.join(' ')).toContain('youtubeVideoId absent');

    const bad = adaptEnglishManifest({ modules: [mod(1, [lesson(1, { youtubeUrl: 'https://vimeo.com/1' })])] });
    expect(bad.errors.join(' ')).toContain('adresse YouTube illisible');
  });

  it('une partie se termine par une révision ; sans révision, une seule partie', () => {
    const { manifest } = adaptEnglishManifest({
      modules: [
        mod(1, [lesson(3, { type: 'review' }), lesson(1), lesson(2), lesson(4), lesson(5, { type: 'dialogue' })]),
        mod(2, [lesson(1, { type: 'cours' }), lesson(2, { type: 'quiz' })]),
      ],
    });
    const parts = (i: number) =>
      (manifest.modules[i].lessons as Array<{ order: number; part: { index: number; titleFr: string } }>).map(
        (l) => [l.order, l.part.index, l.part.titleFr],
      );
    expect(parts(0)).toEqual([
      [1, 1, 'Partie 1'],
      [2, 1, 'Partie 1'],
      [3, 1, 'Partie 1'],
      [4, 2, 'Partie 2'],
      [5, 2, 'Partie 2'],
    ]);
    expect(parts(1)).toEqual([
      [1, 1, 'Leçons'],
      [2, 1, 'Leçons'],
    ]);
    // Les parties explicites priment : un `dialogue` ne redécoupe pas le cours.
    const parsed = parseCourseManifest(manifest, { allowMissingVideos: true });
    expect(parsed.courses[0].lessons.map((l) => l.part?.index)).toEqual([1, 1, 1, 2, 2]);
  });

  it('refuse un manifest vide, un ordre de module absent ou en double, deux leçons au même fichier', () => {
    expect(adaptEnglishManifest({}).errors).toEqual(['manifest : « modules » absent ou vide']);
    const dup = adaptEnglishManifest({ modules: [mod(1, [lesson(1)]), mod(1, [lesson(1)], { id: 'autre' })] });
    expect(dup.errors.join(' ')).toContain('displayOrder 1 en double');
    const none = adaptEnglishManifest({ modules: [mod(1, [lesson(1)], { displayOrder: undefined })] });
    expect(none.errors.join(' ')).toContain('displayOrder invalide');
    const same = adaptEnglishManifest({ modules: [mod(1, [lesson(1, { file: 'a/x.mp4' }), lesson(2, { file: 'b/x.mp4' })])] });
    expect(same.errors.join(' ')).toContain('slug en double');
  });
});
