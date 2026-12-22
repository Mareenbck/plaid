import { formatDateTime, formatDuration } from './syncStatus.format';

describe('formatDateTime', () => {
  it('shows the date and time in Paris time', () => {
    expect(formatDateTime('2026-12-22T03:00:00Z')).toBe('22/12/2026 04:00');
  });
});

describe('formatDuration', () => {
  it.each([
    [0, '0 s'],
    [45, '45 s'],
    [720, '12 min'],
    [200, '3 min 20 s'],
    [3900, '1 h 05 min'],
    [7260, '2 h 01 min'],
  ])('shows %i seconds as "%s"', (seconds, expected) => {
    expect(formatDuration(seconds)).toBe(expected);
  });
});
