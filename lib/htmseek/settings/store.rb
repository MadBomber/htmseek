# frozen_string_literal: true

module Htmseek
  module Settings
    # Where saved values are
    module Store
      # A saved value: what it is, who set it and when
      class Saved < Data.define(:value, :by, :at)
        # @return [String, nil] why it is passed over, when it no longer fits
        def complaint(definition)
          definition.cast(value)
          nil
        rescue Invalid => e
          "The saved value #{value.inspect} is not used: #{e.message}."
        end
      end

      # Without the application there is no table: nothing is saved
      class None
        # @return [Hash{String => Saved}] key => what was saved of a section
        def rows(_section) = {}

        def transaction = yield

        # @raise [Unsaved]
        def write(section, key, value, by:)
          raise Unsaved, "#{section} #{key} cannot be set to #{value.inspect} for #{by}: there is no settings table"
        end

        # @raise [Unsaved]
        def delete(section, key)
          raise Unsaved, "#{section} #{key} cannot be reset: there is no settings table"
        end
      end

      # The table htmseek_settings
      class Table
        # @param model [#call] gives the model when it is first needed, not at start-up
        def initialize(model)
          @model = model
        end

        # @return [Hash{String => Saved}]
        def rows(section)
          model.where(section:).all.to_h { [ it.key, Saved.new(value: it.value, by: it.updated_by, at: it.updated_at) ] }
        end

        # What the block writes is stored together, or not at all
        def transaction(&) = model.db.transaction(savepoint: true, &)

        # One statement, so that two who save at once do not collide
        def write(section, key, value, by:)
          changed = %i[value updated_by].to_h { [ it, Sequel[:excluded][it] ] }.merge(updated_at: Sequel::CURRENT_TIMESTAMP)
          model.dataset.insert_conflict(target: %i[section key], update: changed)
               .insert(section:, key:, value: Sequel.pg_jsonb_wrap(value), updated_by: by)
        end

        def delete(section, key)
          model.where(section:, key:).delete
        end

        private

        def model = @model.call
      end
    end
  end
end
