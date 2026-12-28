# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   source    - a new source each time, of a place that lists at least two documents
    #   bad_where - a place that check must refuse
    #   down!     - makes what the source asks unreachable
    #   edit!     - gives one of the documents another title or text, where the source finds it
    #   vanish!   - takes one of them away there
    #   facets    - those its documents may carry; the registry's unless given
    #   vocabularies - those its terms may be of; the registry's unless given
    module Source
      include Declared
      include Attaching

      SAMPLE = 5 # documents fetched

      # A source sees no database, neither HTM's nor the application's, and so none of the
      # core's models: whatever it is asked for, it is asked for without them.
      #
      # @return [Listing] what it lists now, all of it read
      def listing_now = Contracts.without_memory { source.list.then { it.with(entries: it.entries.to_a) } }

      def facets = Htmseek.registry.facets_for(kinds: [ source.class.about.kind ])

      # @return [Array<Entry>] the first few there are, without those in doubt, which the core does not fetch
      def sample = listing_now.entries.reject { it.gone || it.doubt }.first(SAMPLE)

      # @param entry [Entry]
      # @return [Document]
      def document_of(entry) = entry.document || Contracts.without_memory { source.fetch(entry) }

      # @param entries [Array<Entry>]
      # @return [Array<Document>] in the same order, without what the source skips
      def fetched(entries = sample) = asked(entries).grep_v(Skip)

      # @return [Array<Document, Skip>]
      def asked(entries) = entries.map { document_or_skip(it) }

      def document_or_skip(entry)
        document_of(entry)
      rescue Skip => e
        e
      end

      # @return [Hash{String => Entry}] key => entry, as the source lists them now
      def listed = listing_now.entries.map { [ it.key, it ] }.to_h

      def test_source_says_all_about_itself
        about = source.class.about

        assert_instance_of SourceInfo, about
        assert_empty about.problems
        assert_equal about, source.class.about, "about must be the same every time"
      end

      def test_source_checks_a_place_in_words_and_without_network
        refused, accepted = Contracts.without_memory { Contracts.without_network { [ bad_where, source.attached.where ].map { source.class.check(it) } } }

        refute_empty refused, "check must refuse #{bad_where.inspect}"
        assert refused.all? { it.is_a?(String) && it.include?(" ") }, "the problems must be sentences"
        assert_equal [], accepted
      end

      def test_source_is_made_without_asking_anybody
        attached = source.attached

        assert_same attached, Contracts.without_memory { Contracts.without_network { source.class.new(attached) } }.attached
      end

      def test_source_lists_every_document_under_a_key_of_its_own
        listing = listing_now
        keys    = listing.entries.map(&:key)

        assert_includes [ true, false ], listing.complete
        assert_operator keys.size, :>=, 2, "the contract needs a source with two documents"
        assert keys.all? { it.is_a?(String) && !it.empty? }, "keys must be texts"
        assert_equal keys.uniq, keys
      end

      # @param entries [Array<Entry>]
      # @return [Array<Htmseek::Reading::Known>] as they are known after a reading
      def remembered(entries) = entries.map(&:to_h).map { Htmseek::Reading::Known.new(**it.slice(:key, :stamp, :gone)) }

      def test_source_listed_twice_has_nothing_to_read_again
        listing, again = Array.new(2) { listing_now }
        entries = listing.entries
        plan    = Htmseek::Reading::Plan.for(listing: again, known: remembered(entries), limit: nil)

        assert entries.filter_map(&:stamp).all?(String), "stamps must be texts"
        assert_empty plan.changed.select(&:stamp), "equal documents must have equal stamps"
        assert_empty plan.new + plan.gone
      end

      def test_source_fetches_documents_with_title_and_text
        documents = fetched

        refute_empty documents, "the contract needs a document that is not skipped"
        assert documents.all?(Document)
        assert documents.flat_map { [ it.title, it.text ] }.all? { it.is_a?(String) && !it.strip.empty? }, "title and text must not be empty"
        assert documents.filter_map(&:date).all? { it.instance_of?(Date) }, "date must be a Date"
      end

      def test_source_says_why_it_skips_a_document
        assert asked(sample).grep(Skip).map(&:message).all? { it.include?(" ") }, "the reason must be a sentence, as people read it"
      end

      def test_source_fetches_the_document_of_the_entry
        entries   = sample
        documents = fetched(entries)

        assert_equal documents.uniq, documents, "two entries must give two documents"
        assert_equal documents.reverse, fetched(entries.reverse), "the order they are fetched in must not matter"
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

      def test_source_gives_notes_and_doubts_that_can_be_kept
        assert_empty [ *listing_now.entries, *fetched ].flat_map(&:problems)
      end

      def test_source_fills_only_declared_facets_with_values_of_their_type
        assert_declared_facets fetched.map(&:facets)
      end

      def test_source_names_only_declared_vocabularies
        assert_declared_vocabularies fetched.flat_map(&:terms)
      end

      def test_source_that_is_down_is_unavailable
        down!

        assert_raises(Unavailable) { listing_now }
      end

      # The stamp is what makes the core look again, so it is not enough that the text differs
      def test_source_tells_of_an_edited_document
        before    = sample
        documents = fetched(before)
        edit!
        changed = Htmseek::Reading::Plan.for(listing: listing_now, known: remembered(before), limit: nil).changed

        refute_empty changed, "an edited document must have another stamp, or none"
        refute_empty fetched(changed) - documents, "an edited document must be fetched as it is now"
      end

      def test_source_tells_of_a_vanished_document
        before = listed
        vanish!
        now    = listed
        lost   = before.except(*now.keys).values

        assert lost.any? || now.values.any?(&:gone), "vanish! must take a document away, or have it listed as gone"
        lost.each { |entry| assert_raises(Gone, "#{entry.key} must be Gone") { Contracts.without_memory { source.fetch(entry) } } }
      end
    end
  end
end
