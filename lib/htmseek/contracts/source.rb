# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   source    - a new source each time, of a place that lists at least one document
    #   bad_where - a place that check must refuse
    #   down!     - makes what the source asks unreachable
    #   facets    - those its documents may carry; the registry's unless given
    module Source
      SAMPLE = 5 # documents fetched

      def attached(where:, settings: {}) = Attached.new(id: 1, name: self.class.name, where:, settings:)

      def facets = Htmseek.registry.facets_for(kinds: [ source.class.about.kind ])

      # @return [Array<Document>] the first few there are
      def fetched
        there = source.list.entries.reject(&:gone).first(SAMPLE)
        there.map { it.document || source.fetch(it) }
      end

      def test_source_says_all_about_itself
        about = source.class.about

        assert_instance_of SourceInfo, about
        assert_empty about.problems
        assert_equal about, source.class.about, "about must be the same every time"
      end

      def test_source_checks_a_place_in_words_and_without_network
        refused, accepted = Contracts.without_network { [ bad_where, source.attached.where ].map { source.class.check(it) } }

        refute_empty refused, "check must refuse #{bad_where.inspect}"
        assert refused.all? { it.is_a?(String) && it.include?(" ") }, "the problems must be sentences"
        assert_equal [], accepted
      end

      def test_source_is_made_without_asking_anybody
        attached = source.attached

        assert_same attached, Contracts.without_network { source.class.new(attached) }.attached
      end

      def test_source_lists_every_document_under_a_key_of_its_own
        listing = source.list
        keys    = listing.entries.map(&:key)

        assert_includes [ true, false ], listing.complete
        refute_empty keys, "the contract needs a source with a document"
        assert keys.all? { it.is_a?(String) && !it.empty? }, "keys must be texts"
        assert_equal keys.uniq, keys
      end

      # @param entries [Array<Entry>]
      # @return [Array<Reading::Known>] as they are known after a reading
      def remembered(entries) = entries.map(&:to_h).map { Reading::Known.new(**it.slice(:key, :stamp, :gone)) }

      def test_source_listed_twice_has_nothing_to_read_again
        listing, again = Array.new(2) { source.list }
        entries = listing.entries
        plan    = Reading::Plan.for(listing: again, known: remembered(entries), limit: nil)

        assert entries.filter_map(&:stamp).all?(String), "stamps must be texts"
        assert_empty plan.changed.select(&:stamp), "equal documents must have equal stamps"
        assert_empty plan.new + plan.gone
      end

      def test_source_fetches_documents_with_title_and_text
        documents = fetched

        assert documents.all?(Document)
        assert documents.flat_map { [ it.title, it.text ] }.all? { it.is_a?(String) && !it.strip.empty? }, "title and text must not be empty"
        assert documents.filter_map(&:date).all? { it.instance_of?(Date) }, "date must be a Date"
      end

      def test_source_gives_details_as_plain_json_values
        details = fetched.map(&:details)

        assert_equal details, JSON.parse(JSON.generate(details))
      end

      def test_source_gives_people_terms_and_links_as_such
        fetched.each do |document|
          assert document.people.all?(Person)
          assert document.terms.all?(Term)
          assert document.links.all? { it.is_a?(Link) && it.to.is_a?(String) }
        end
      end

      def test_source_fills_only_declared_facets_with_values_of_their_type
        declared = facets.map(&:key).zip(facets).to_h
        fetched.flat_map { it.facets.to_a }.each do |key, value|
          facet = declared[key]

          assert facet, "the facet #{key} is not declared"
          assert facet.fits?(value), "#{value.inspect} is no #{facet.type}, as #{key} must be"
        end
      end

      def test_source_that_is_down_is_unavailable
        down!

        assert_raises(Unavailable) { source.list }
      end
    end
  end
end
