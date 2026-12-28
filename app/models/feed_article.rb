# That a feed has an article. Several feeds may have the same.
class FeedArticle < ApplicationRecord
  belongs_to :feed
  belongs_to :article
end
