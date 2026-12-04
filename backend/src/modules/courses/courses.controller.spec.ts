import { parseByteRange } from './courses.controller';

describe('sons des quiz — requêtes par plage (AVPlayer)', () => {
  it('lit les trois formes de plage', () => {
    expect(parseByteRange('bytes=0-1', 100)).toEqual({ start: 0, end: 1 });
    expect(parseByteRange('bytes=10-', 100)).toEqual({ start: 10, end: 99 });
    expect(parseByteRange('bytes=-20', 100)).toEqual({ start: 80, end: 99 });
    expect(parseByteRange('bytes=90-500', 100)).toEqual({ start: 90, end: 99 });
  });

  it('sans en-tête : fichier entier ; plage hors fichier : refus', () => {
    expect(parseByteRange(undefined, 100)).toBeNull();
    expect(parseByteRange('bytes=200-300', 100)).toBe('invalid');
    expect(parseByteRange('bytes=5-2', 100)).toBe('invalid');
    expect(parseByteRange('octets=0-1', 100)).toBe('invalid');
  });
});
