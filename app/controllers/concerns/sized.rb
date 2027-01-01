# How much of a search is drawn, as the reader chose it: documents= and shared= in the address. For controllers that
# are Narrowed, whose query does not have them.
module Sized
  extend ActiveSupport::Concern

  private
    # @return [Htmseek::Drawing::Size]
    def size
      @size ||= Htmseek::Drawing::Size.read(**params.permit(:documents, :shared).to_h.symbolize_keys)
    rescue Htmseek::Query::Malformed => e
      refuse 400, e.message
    end
end
