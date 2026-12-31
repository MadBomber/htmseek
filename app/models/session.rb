# One browser in which somebody is signed in
class Session < ApplicationRecord
  belongs_to :user
end
