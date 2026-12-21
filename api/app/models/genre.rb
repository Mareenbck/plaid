# A TMDB genre, named in French (e.g. "Drame", "Science-Fiction & Fantastique").
# Shared by films and series when TMDB offers it for both: `kinds` lists them ("movie", "series").
class Genre < ApplicationRecord
  has_many :title_genres, dependent: :restrict_with_exception
  has_many :titles, through: :title_genres

  validates :tmdb_id, presence: true, uniqueness: true
  validates :name, presence: true
  validate :kinds_are_title_kinds

  # Genres TMDB offers for a kind, including those no imported title carries yet.
  scope :for_kind, ->(kind) { where("? = ANY(kinds)", kind.to_s) }

  private

  def kinds_are_title_kinds
    unknown = kinds - Title.kinds.keys
    errors.add(:kinds, "contains unknown kinds: #{unknown.join(', ')}") if unknown.any?
  end
end
