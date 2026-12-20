# A TMDB genre, named in French (e.g. "Drame", "Science-Fiction & Fantastique").
class Genre < ApplicationRecord
  has_many :title_genres, dependent: :restrict_with_exception
  has_many :titles, through: :title_genres

  validates :tmdb_id, presence: true, uniqueness: true
  validates :name, presence: true
end
