# Builds catalogue titles in specs without a factory library.
module TitleHelpers
  def create_title(**attributes)
    @title_sequence = (@title_sequence || 0) + 1
    Title.create!({ tmdb_id: 1000 + @title_sequence, kind: "movie", title: "Titre #{@title_sequence}" }.merge(attributes))
  end
end

RSpec.configure { |config| config.include TitleHelpers }
