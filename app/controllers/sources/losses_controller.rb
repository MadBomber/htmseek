# Says of the documents that a held reading missed whether they are gone
class Sources::LossesController < Sources::BaseController
  include ForAdministrators

  before_action :require_administrator

  # They are
  def create
    decide { |reading, by| "#{helpers.pluralize(reading.confirm(by:), "document")} taken for gone." }
  end

  # They are not
  def destroy
    decide { |reading, by| reading.dismiss(by:) && "Nothing was changed. The next reading looks again." }
  end

  private
    # One decides about the reading that one saw, not about a later one
    #
    # @yieldreturn [String] what to say
    def decide
      reading = source.held_reading
      seen    = reading && reading.id == params[:reading].to_i
      go_back seen && yield(reading, Current.user.email_address) || "There is a newer reading. Nothing was changed."
    end
end
