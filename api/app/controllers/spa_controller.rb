# Serves the front-end's index.html (built by Vite, copied by the Dockerfile) for every page URL,
# so client-side routes work on reload. The file lives outside public/ so it is never cached:
# after a deploy, browsers must fetch the new index.html to get the new hashed assets.
class SpaController < ApplicationController
  INDEX_PATH = Rails.root.join("frontend/index.html")

  def index
    unless INDEX_PATH.exist?
      return head :not_found
    end

    response.headers["Cache-Control"] = "no-cache"
    send_file INDEX_PATH, type: "text/html", disposition: "inline"
  end
end
