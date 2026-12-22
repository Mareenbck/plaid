import { render, screen, within } from '@testing-library/react';

import { buildRating } from '@graphql/titles/titles.mocks';

import { TitleRatings } from './TitleRatings';

// What a screen reader reads for each rating: the hidden full names, without the short ones and the dash.
function spokenRatings() {
  return within(screen.getByRole('list', { name: 'Notes' }))
    .getAllByRole('listitem')
    .map((item) => {
      const spoken = item.cloneNode(true);
      if (!(spoken instanceof HTMLElement)) throw new Error('A list item should clone into an element');
      spoken.querySelectorAll('[aria-hidden="true"]').forEach((hidden) => hidden.remove());
      return spoken.textContent?.replace(/\s+/g, ' ').trim();
    });
}

describe('TitleRatings', () => {
  describe('a film', () => {
    it('shows each rating on its own scale: IMDb, TMDB, Rotten Tomatoes then Metacritic', () => {
      render(
        <TitleRatings
          kind="MOVIE"
          ratings={[
            buildRating('METACRITIC', 73),
            buildRating('ROTTEN_TOMATOES', 83),
            buildRating('TMDB', 82.68),
            buildRating('IMDB', 87),
          ]}
        />,
      );

      expect(spokenRatings()).toEqual(['IMDb 8,7', 'TMDB 8,3', 'Rotten Tomatoes 83 %', 'Metacritic 73']);
    });

    it('shows a dash for a missing rating, read as not available', () => {
      render(
        <TitleRatings
          kind="MOVIE"
          ratings={[buildRating('TMDB', 64), buildRating('METACRITIC', 44)]}
        />,
      );

      expect(screen.getAllByText('—')).toHaveLength(2);
      expect(spokenRatings()).toEqual([
        'IMDb non disponible',
        'TMDB 6,4',
        'Rotten Tomatoes non disponible',
        'Metacritic 44',
      ]);
    });

    it('shows only dashes when the film is not rated yet', () => {
      render(
        <TitleRatings
          kind="MOVIE"
          ratings={[]}
        />,
      );

      expect(screen.getAllByText('—')).toHaveLength(4);
    });

    it('shortens Rotten Tomatoes and Metacritic, with their full name on hover', () => {
      render(
        <TitleRatings
          kind="MOVIE"
          ratings={[buildRating('ROTTEN_TOMATOES', 100), buildRating('METACRITIC', 9)]}
        />,
      );

      expect(screen.getByText('RT').parentElement).toHaveAttribute('title', 'Rotten Tomatoes');
      expect(screen.getByText('MC').parentElement).toHaveAttribute('title', 'Metacritic');
      expect(spokenRatings()).toEqual(expect.arrayContaining(['Rotten Tomatoes 100 %', 'Metacritic 9']));
    });
  });

  describe('a series', () => {
    it('shows only IMDb and TMDB, the sources that rate series', () => {
      render(
        <TitleRatings
          kind="SERIES"
          ratings={[buildRating('TMDB', 84), buildRating('IMDB', 89)]}
        />,
      );

      expect(spokenRatings()).toEqual(['IMDb 8,9', 'TMDB 8,4']);
      expect(screen.queryByText('—')).not.toBeInTheDocument();
    });

    it('shows a dash for a missing IMDb or TMDB rating', () => {
      render(
        <TitleRatings
          kind="SERIES"
          ratings={[buildRating('TMDB', 84)]}
        />,
      );

      expect(spokenRatings()).toEqual(['IMDb non disponible', 'TMDB 8,4']);
    });
  });

  it('always shows one decimal for ratings out of 10', () => {
    render(
      <TitleRatings
        kind="MOVIE"
        ratings={[buildRating('IMDB', 80), buildRating('TMDB', 76.54)]}
      />,
    );

    expect(spokenRatings()).toEqual(expect.arrayContaining(['IMDb 8,0', 'TMDB 7,7']));
  });
});
