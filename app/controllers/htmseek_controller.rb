# The page of a collection, which its views live in
class HtmseekController < ApplicationController
  include CollectionScoped

  allow_unauthenticated_access
  layout false

  def show = session[:collection] = collection.slug
end
