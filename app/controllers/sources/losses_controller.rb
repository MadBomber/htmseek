# Says of the documents that a held reading missed whether they are gone
class Sources::LossesController < Sources::BaseController
  include ForAdministrators

  before_action :require_administrator

  # They are. A job takes them for gone: thousands would keep the page waiting for minutes
  def create
    decide do |reading, by|
      count = reading.confirm_later(by:)
      count ? "#{helpers.pluralize(count, "document")} will be taken for gone. That may take some minutes." : "Somebody else has decided about it already. Nothing was changed."
    end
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
