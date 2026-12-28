# What the tables beside HTM's have in common (db/htmseek). They are read and
# written with Sequel on HTM's own connection, so that a document and its
# memories are stored in one transaction. The accounts are ApplicationRecords.
HtmseekRecord = Class.new(Sequel::Model(HTM.db)) # no name yet, or Sequel looks for a table of its own

class HtmseekRecord
  self.require_valid_table = false # the application starts before the tables are made
  plugin :active_model

  # As Rails' forms and pages want to have them
  class Errors < Sequel::Plugins::ActiveModel::Errors
    # @return [Array<String>] "Every hours is not a number"; what is on :base is a sentence already
    def full_messages
      flat_map { |field, messages| messages.map { |message| field == :base ? message : "#{field.to_s.humanize} #{message}" } }
    end
  end

  plugin :validation_helpers
  plugin :timestamps, update_on_create: true
  plugin :dirty
  plugin :dataset_associations
  self.raise_on_typecast_failure = false # what a form sends is checked by the validations

  # @return [Symbol] such as :htmseek_collections
  def self.implicit_table_name = :"htmseek_#{super}"

  # Defines what the column state may be: a filter and a question for each
  #
  #   states :waiting, :failed     Document.waiting, document.waiting?
  def self.states(*names)
    names.each do |name|
      dataset_module { define_method(name) { where(state: name.to_s) } }
      define_method(:"#{name}?") { state == name.to_s }
    end
  end

  # Does the block when what is written now is stored for good. A job is started
  # in it: the queue is another database, and would know of the job too early.
  def self.after_commit(&) = db.after_commit(&)

  # A message as it is kept in a row
  #
  # @param text [Object]
  # @return [String]
  def self.short(text) = text.to_s.truncate(300)

  private
    def errors_class = Errors
end
