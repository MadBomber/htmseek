# What all tables of the app have in common; the memory itself is HTM's
class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class
end
