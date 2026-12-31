# Somebody who may change the sources and the memory
class User < ApplicationRecord
  has_secure_password
  has_many :sessions, dependent: :destroy

  validates :email_address, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP, allow_blank: true }
  validates :password, length: { minimum: 10, allow_nil: true }

  normalizes :email_address, with: ->(e) { e.strip.downcase }
end
