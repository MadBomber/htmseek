# frozen_string_literal: true

require "digest"

module Htmseek
  module Shelf
    class Source < Htmseek::Source
      FACET_KEYS = %i[room year keywords isbn].freeze

      def self.about
        SourceInfo.new(kind: "shelf", title: "Shelf", description: "Books in memory", noun: "shelves",
                       where_label: "Name of the shelf", where_hint: "main", key_scope: :source,
                       when_changed: "replace", when_deleted: "forget", every: 1, limit_setting: "limit")
      end

      def self.check(where) = where.to_s.match?(/\A\w+\z/) ? [] : [ "The name of a shelf is one word" ]

      def list
        Shelf.reach!
        entries = items.map { |key, item| Entry.new(key:, stamp: Digest::SHA256.hexdigest(item.inspect)) }
        Listing.new(entries:, complete: Shelf.complete)
      end

      def fetch(entry)
        Shelf.reach!
        key  = entry.key
        item = items.fetch(key) { raise Gone, "#{key} is not on the shelf" }
        facets = item.slice(*FACET_KEYS).transform_keys(&:to_s)
        Document.new(address: "shelf://#{attached.where}/#{key}", facets:, **item.except(*FACET_KEYS))
      end

      private

      def items = Shelf.items(attached.where)
    end
  end
end
