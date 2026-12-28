# The page of a collection, which the seven views live in, and Vega from its gem
class HtmseekController < ApplicationController
  include CollectionScoped

  VEGA = File.join(Gem::Specification.find_by_name("vega").full_gem_path, "vendor/assets/javascripts")
  FILES = %w[vega.js vega-lite.js vega-embed.js].freeze

  allow_unauthenticated_access
  skip_around_action :within_collection, only: :vendor
  protect_from_forgery except: :vendor # scripts, the same for everybody
  layout false

  def show = session[:collection] = collection.slug

  def vendor
    file = params[:file]
    response.headers["Cache-Control"] = "no-cache"
    if file == "vega-interpreter.js"
      render js: interpreter
    elsif FILES.include?(file)
      send_file File.join(VEGA, file), type: "text/javascript", disposition: "inline"
    else
      head :not_found
    end
  end

  private
    # A module that imports from "vega-util", all of which vega.js has
    def interpreter
      File.read(File.join(VEGA, "vega-interpreter.js")).sub(/^import (\{.*?\}) from 'vega-util';/) { "const #{Regexp.last_match(1)} = window.vega;" }
    end
end
