# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   tables - Array of Htmseek::Tables
    module Tables
      FILE    = /\A\d{5}_[a-z0-9_]+\.rb\z/
      CREATED = /(?:create_table\??|create_join_table|rename_table\s*\(?\s*:\w+\s*,)\s*\(?\s*:(\w+)/

      # @return [Array<Pathname>] the migrations of one
      def migrations_of(one) = Pathname(one.migrations).glob("*.rb").sort

      def test_tables_have_a_prefix_of_their_own
        assert_empty tables.flat_map(&:problems)
        assert_empty tables.select(&:reserved?).map(&:prefix), "these begin with what is the core's"
        assert_empty tables.combination(2).select { |one, other| one.overlaps?(other) }.map { it.map(&:prefix) }, "one of these begins with the other"
      end

      def test_tables_have_migrations_that_are_numbered_once
        tables.each do |one|
          names = migrations_of(one).map { it.basename.to_s }

          refute_empty names, "#{one.migrations} has no migration"
          assert_empty names.grep_v(FILE), "these are not named 00001_what_it_does.rb"
          assert_equal names.map { it[0, 5] }.uniq, names.map { it[0, 5] }
        end
      end

      def test_tables_are_all_named_with_the_prefix
        tables.each do |one|
          made = migrations_of(one).flat_map { it.read.scan(CREATED).flatten }

          assert_empty made.reject { it.start_with?("#{one.prefix.delete_suffix("_")}_") }, "these do not begin with #{one.prefix}_"
        end
      end
    end
  end
end
