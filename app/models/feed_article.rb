class FeedArticle < ApplicationRecord
  belongs_to :feed
  belongs_to :article
end
