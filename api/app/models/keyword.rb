# A TMDB keyword (in English: TMDB does not translate them), used by the taste profile in phase 4.
class Keyword < ApplicationRecord
  has_many :title_keywords, dependent: :restrict_with_exception
  has_many :titles, through: :title_keywords

  validates :tmdb_id, presence: true, uniqueness: true
  validates :name, presence: true
end
