# frozen_string_literal: true

module Htmseek
  module Memory
    # The part of Store that sees to it that there is one change at a time
    module Changing
      # Does the block as one change of the memory: in one transaction, and
      # whoever keeps what they read of it reads again. HTM's lock comes first, as
      # everywhere: no other change goes on at the same time.
      #
      # @return [Object] of the block
      def change = alone { yield.tap { @collection.changed! } }

      # The same for what nobody reads yet, or that is not in the memory. Whoever
      # writes to several documents, or to their listings and enrichments, which
      # locks the documents as well, does so in here: the documents may be locked
      # only after HTM's lock, else two of them wait for each other.
      #
      # @return [Object] of the block
      def alone
        @collection.within do
          HTM.db.transaction do
            HTM::NodeMerge.lock
            yield
          end
        end
      end
    end
  end
end
