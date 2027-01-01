# frozen_string_literal: true

require_relative "plugin_helper"
require_relative "../../lib/htmseek/knowledge/extractor"

class PluginValuesTest < Minitest::Test
  include PluginFixtures

  def test_a_document_needs_a_title_and_a_text_only
    document = Htmseek::Document.new(title: "A", text: "a")

    assert_equal [ nil, nil, {}, [], [], [], {}, nil ], document.to_h.except(:title, :text).values
    assert_raises(ArgumentError) { Htmseek::Document.new(title: "A") }
    assert_raises(ArgumentError) { Htmseek::Document.new(title: "A", text: "a", pmid: 1) }
  end

  def test_what_is_left_out_has_a_harmless_value
    assert_equal [ nil, nil, false, nil, nil ], Htmseek::Entry.new(key: "a").to_h.values.drop(1)
    assert_equal [ nil ], Htmseek::Enrichment.new.to_h.values.uniq
    assert_equal [], Htmseek::Person.new(name: "Ann").places
  end

  def test_a_source_that_says_too_little_about_itself
    info = Htmseek::SourceInfo.new(kind: "Pub Med", title: " ", description: "x", noun: "x", where_label: "x", key_scope: :world, every: 0)

    assert_equal [ "kind must be lower case letters, digits and _", "title is empty", "key_scope must be one of collection, source", "every must be more than 0 hours" ],
                 info.problems
  end

  def test_an_enricher_that_says_something_impossible_about_itself
    info = Htmseek::EnricherInfo.new(name: "x", title: "", description: "x", kinds: [], batch: 0, every: 0)

    assert_equal 4, info.problems.size
    assert_empty enricher_class("x").about.problems
  end

  def test_an_enricher_is_needed_unless_it_says_otherwise = assert(enricher_class("x").new.needs?(nil))

  def test_a_domain_of_three_words_has_neutral_wording_and_no_relations
    plain = Htmseek::Domain.new(name: "a", title: "A", profiles: %w[a])

    assert_equal "documents", plain.wording.documents
    assert_empty plain.relations.cues
    assert_equal [ [], nil, nil ], [ plain.files, plain.wording.subject, plain.briefing.listing ]
  end

  def test_a_view_that_cannot_be_placed
    problems = view("noplugin", slot: :attic, kinds: []).with(script: "x.js", title: "").problems

    assert_equal 5, problems.size
    assert_match(/has the unknown slot :attic/, problems.join)
    assert_empty view("a.b").problems
  end

  def test_a_source_says_which_setting_is_its_limit
    about = source_class("x").about.with(limit_setting: "limit")

    assert_equal 5, about.limit({ "limit" => 5 })
    assert_nil source_class("x").about.limit({ "limit" => 5 })
    assert_equal [ "limit_setting must be the key of a setting" ], about.with(limit_setting: :limit).problems
  end

  def test_a_view_suits_a_collection_by_domain_and_kinds
    assert view("a.b").suits?("sea", [])
    refute view("a.b", domain: "land").suits?("sea", [])
    refute view("a.b", kinds: %w[waves]).suits?("sea", %w[shelf])
  end
end

# What a source may say beside the texts of its documents
class SourceSaysTest < Minitest::Test
  include PluginFixtures

  def entry(**)      = Htmseek::Entry.new(key: "a", **)
  def vocabulary(**) = Htmseek::Vocabulary.new(name: "tags", title: "Tags", **)
  def about(**)      = source_class("x", **).about

  def test_a_skip_is_an_ordinary_error_with_a_reason
    skipped = assert_raises(Htmseek::Skip) { raise Htmseek::Skip, "no text in it" }

    assert_equal [ "no text in it", "there is nothing here to keep" ], [ skipped, Htmseek::Skip.new ].map(&:message)
    assert_equal StandardError, Htmseek::Skip.superclass
  end

  def test_who_cannot_be_reached_may_say_for_how_long_and_an_error_raised_over_it_says_the_same
    assert_nil assert_raises(Htmseek::Unavailable) { raise Htmseek::Unavailable, "away" }.wait
    over = assert_raises(Htmseek::Unavailable) do
      raise Htmseek::Unavailable.new("closed", wait: 60)
    rescue Htmseek::Unavailable
      raise Htmseek::Unavailable, "could not be read"
    end

    assert_equal [ "could not be read", 60 ], [ over.message, over.wait ]
    assert_equal "Htmseek::Unavailable", Htmseek::Unavailable.new.message
  end

  def test_unchanged_is_no_document = refute_kind_of(Htmseek::Document, Htmseek::UNCHANGED)

  def test_a_source_knows_nothing_unless_it_is_told
    assert_equal({}, Htmseek::Attached.new(id: 1, name: "a", where: "b").known)
    assert_equal({ stamp: nil, note: nil, asked_at: nil, gone: false }, Htmseek::KnownEntry.new.to_h)
  end

  def test_what_a_source_is_told_cannot_be_changed
    known = Htmseek::Attached.new(id: 1, name: "a", where: "b", known: { "k" => Htmseek::KnownEntry.new(note: { "etag" => +"x" }) }).known

    assert_raises(FrozenError) { known["other"] = 1 }
    assert_raises(FrozenError) { known["k"].note["etag"] << "y" }
  end

  def test_a_note_is_a_small_json_value
    [ nil, "x", 1, true, [ 1, nil ], { "etag" => "x" }, "x" * 2046 ].each { assert_empty Htmseek::Note.problems(it), it.inspect }
    [ :x, { etag: "x" }, Date.new(2026, 1, 2), Float::NAN, "\xFF" ].each { assert_equal [ "has a note that is no plain JSON value" ], Htmseek::Note.problems(it), it.inspect }
    assert_equal [ "has a note of more than 2048 bytes" ], Htmseek::Note.problems("x" * 2047)
  end

  def test_an_entry_and_a_document_say_what_is_wrong_with_their_notes
    document = Htmseek::Document.new(title: "A", text: "a")

    assert_empty entry(note: { "etag" => "x" }).problems + document.with(note: "x").problems + entry.problems + document.problems
    assert_equal [ 'The entry "a" has a note that is no plain JSON value' ], entry(note: :x).problems
    assert_equal [ 'The document "A" has a note that is no plain JSON value' ], document.with(note: :x).problems
  end

  def test_doubt_is_a_reason_in_words_about_something_that_is_not_gone
    assert_empty entry(doubt: "it may not be read").problems
    [ "", " ", true ].each { assert_equal [ 'The entry "a" has a doubt that is no reason in words' ], entry(doubt: it).problems }
    assert_equal [ 'The entry "a" is in doubt and gone at once' ], entry(doubt: "it may not be read", gone: true).problems
  end

  def test_a_source_is_read_every_six_hours_at_most_and_gives_plain_text
    assert_equal [ 6, :plain ], [ about.shortest, about.format ]
    assert_empty about(shortest: 1/12r, format: :markdown).problems
  end

  # A new source begins with the longer of the two, see Source::Intervals
  def test_a_first_interval_below_the_shortest_is_not_refused = assert_empty(about(every: 1).problems)

  def test_an_interval_or_a_format_that_is_not_possible
    [ 0, -1, nil, "6", Float::NAN ].each { assert_equal [ "shortest must be a number of hours, more than 0" ], about(shortest: it).problems, it.inspect }
    [ :html, "markdown", nil ].each { assert_equal [ "format must be one of plain, markdown" ], about(format: it).problems, it.inspect }
  end

  def test_a_vocabulary_is_closed_unless_it_says_otherwise
    refute vocabulary.open
    assert_empty vocabulary.problems + vocabulary(open: true, prefix: "my-notes:tags").problems
  end

  def test_an_open_vocabulary_needs_a_prefix_that_a_tag_can_begin_with
    [ nil, "", "My Notes", "notes:", ":notes" ].each do |prefix|
      assert_equal [ "is open, but has no prefix of lower case letters, digits and -" ], vocabulary(open: true, prefix:).problems, prefix.inspect
    end
    assert_equal [ "has an open that is neither true nor false" ], vocabulary(open: "yes").problems
  end

  def test_a_facet_may_say_what_a_value_stands_for
    assert_nil facet("x").means
    assert_equal %w[a A], facet("x", means: ->(_collection, value) { [ value, value.upcase ] }).means.call(nil, "a")
    assert_empty facet("x", means: ->(_collection, value) { [ value ] }).problems
    assert_equal [ 'The facet "x" has a means that is no Proc' ], facet("x", means: %w[a]).problems
    [ :means, :ids ].each { |way| assert_match(/is to narrow by and has ids or means/, facet("x", narrow: true, way => ->(*) { [] }).problems.sole) }
  end

  def test_lacks_is_a_facet_of_the_core = assert_equal([ 'The facet "lacks" is reserved for the core' ], facet("lacks", :list).problems)
end

class FrozenValuesTest < Minitest::Test
  # A value of every kind, with something mutable wherever it takes one
  def values
    lists = ->(*names) { names.to_h { [ it, [ +"x" ] ] } }
    [ Htmseek::Attached.new(id: 1, name: +"a", where: +"b", settings: { "x" => [ +"y" ] }, known: { +"k" => Htmseek::KnownEntry.new(stamp: +"s", note: { "x" => +"y" }) }),
      Htmseek::Entry.new(key: +"a", stamp: +"b", note: { "x" => +"y" }, doubt: +"c"), Htmseek::Listing.new(entries: [], complete: true),
      Htmseek::Document.new(title: +"a", text: +"b", facets: { "x" => [ +"y" ] }, details: { "x" => { "y" => [ +"z" ] } }, **lists[:people, :terms, :links]),
      Htmseek::Person.new(name: +"a", places: [ +"b" ]), Htmseek::Term.new(vocabulary: +"a", code: +"b", name: +"c"), Htmseek::Link.new(to: +"a"),
      Htmseek::Enrichment.new(facets: { "x" => +"y" }, **lists[:terms, :people]), Htmseek::Stored.new(id: 1, kind: "a", key: "b", title: +"c", text: +"d", details: { "x" => +"y" }),
      Htmseek::SourceInfo.new(kind: +"a", title: +"b", description: "c", noun: "d", where_label: "e"),
      Htmseek::EnricherInfo.new(name: +"a", title: "b", description: "c", kinds: [ +"d" ]),
      Htmseek::EntityKind.new(type: +"a", label: +"b", plural: +"c"), Htmseek::Cue.new(predicate: +"a", pattern: /b/),
      Htmseek::Relations.new(cues: [], labels: { "x" => +"y" }, tried: +"z"), Htmseek::Cohort.new(kind: +"a", predicate: +"b", before: /c/),
      Htmseek::Briefing.new(topic: +"a", named: { +"b" => +"c" }, sought: [ +"d" ]), Htmseek::Offer.new(text: +"%s %s", of: +"a", beside: +"b"), Htmseek::Wording.new(examples: [ +"a" ]), Htmseek::Vocabulary.new(name: +"a", title: +"b"),
      Htmseek::QuestionForm.new(pattern: /(?<name>a)/, asks: +"b", answers: +"c", text: +"d"),
      Htmseek::Domain.new(name: +"a", title: +"b", profiles: [ +"c" ], authorities: { "x" => +"y" }),
      Htmseek::Facet.new(key: +"a", label: +"b", type: :text), Htmseek::View.new(id: +"a", slot: :page, title: +"b", script: +"c", kinds: [ +"d" ]),
      Htmseek::Setting.new(key: +"a", type: "choice", default: +"b", choices: [ +"b" ]), Htmseek::Section.new(name: +"a", title: "b", group: "Core", keys: []),
      Htmseek::Theme.new(name: +"a", title: "b", scheme: :dark, tokens: { "x" => +"y" }, palette: [ +"z" ]),
      Htmseek::Extension.new(name: +"a", title: +"b"), Htmseek::Tables.new(prefix: +"a", migrations: Pathname("b")),
      Htmseek::Reading::Known.new(key: +"a", forgotten_by: +"b"),
      Htmseek::Reading::Plan.for(listing: Htmseek::Listing.new(entries: [ Htmseek::Entry.new(key: "a") ], complete: true), known: []) ]
  end

  # Everything in it that Ruby lets one change
  def loose(thing)
    case thing
    when Hash, Array then (thing.frozen? ? [] : [ thing ]) + [ *(thing.is_a?(Hash) ? thing.keys + thing.values : thing) ].flat_map { loose(it) }
    when String then thing.frozen? ? [] : [ thing ]
    when Data   then thing.to_h.values.flat_map { loose(it) }
    else []
    end
  end

  def test_nothing_in_any_value_can_be_changed
    values.each { |value| assert_empty value.to_h.values.flat_map { loose(it) }, "in #{value.class}" }
  end

  def test_changing_what_was_supplied_raises
    document = Htmseek::Document.new(title: "A", text: "a", facets: { "keywords" => [ +"x" ] }, details: { "a" => {} })

    assert_raises(FrozenError) { document.facets["source_ids"] = [ 1 ] }
    assert_raises(FrozenError) { document.facets["keywords"] << "y" }
    assert_raises(FrozenError) { document.facets["keywords"].first << "y" }
    assert_raises(FrozenError) { document.details["a"]["b"] = 1 }
  end

  def test_changing_a_default_raises
    document = Htmseek::Document.new(title: "A", text: "a")

    assert_raises(FrozenError) { document.facets["x"] = 1 }
    assert_raises(FrozenError) { document.people << 1 }
    assert_raises(FrozenError) { Htmseek::Wording.new.examples << "x" }
    assert_raises(FrozenError) { Htmseek::Person.new(name: "Ann").places << "Oslo" }
  end

  def test_with_freezes_too = assert_raises(FrozenError) { Htmseek::Document.new(title: "A", text: "a").with(facets: { "x" => [] }).facets["x"] << 1 }

  def test_what_the_plugin_gave_stays_its_own
    facets = { "keywords" => [ +"x" ] }
    document = Htmseek::Document.new(title: "A", text: "a", facets:)
    facets["keywords"] << "y"
    facets["room"] = "hall"

    assert_equal({ "keywords" => %w[x] }, document.facets)
  end

  def test_the_settings_of_an_enricher_are_frozen = assert_raises(FrozenError) { Htmseek::Enricher.new({ "a" => 1 }).settings["a"] = 2 }
end

class RelationsTest < Minitest::Test
  def relations(**) = Htmseek::Relations.new(**)
  def cohort(**)    = Htmseek::Cohort.new(kind: "plant", predicate: "grows_on", before: /with\s\z/, **)

  def test_plain_english_denials_are_known_without_a_domain
    assert(%w[no not never without cannot doesn't].all? { relations.denial.match?("it #{it} eats") })
    refute relations.denial.match?("a notable knot")
  end

  def test_a_predicate_is_said_as_its_name_unless_there_are_other_words
    assert_equal [ "feeds on", "grows in" ], relations(labels: { "eats" => "feeds on" }).then { |words| [ words.label(:eats), words.label("grows_in") ] }
  end

  def test_the_predicates_are_those_of_cues_cohort_and_words
    cue = Htmseek::Cue.new(predicate: "eats", pattern: /eats/)

    assert_equal %w[eats grows_on likes], relations(cues: [ cue, cue ], cohort:, labels: { "likes" => "likes" }).predicates
  end

  def test_a_cohort_that_cannot_be_used
    assert_empty relations(cohort:).problems
    assert_equal [ "the cohort has no kind", "after of the cohort is no Regexp" ], relations(cohort: cohort(kind: "", after: "people")).problems
    assert_equal [ "before of the cohort is no Regexp" ], cohort(before: nil).problems
  end

  def test_a_cue_is_forward_unless_it_says_otherwise = assert_equal(:forward, Htmseek::Cue.new(predicate: "eats", pattern: /eats/).direction)

  def test_a_cue_that_cannot_be_used
    wrong = Htmseek::Relations.new(cues: [ Htmseek::Cue.new(predicate: "", pattern: "eats", direction: :sideways) ], cohort: "people", denial: "no").problems

    assert_equal [ 'the cue "" has no predicate', 'the cue "" has a pattern that is no Regexp', 'the cue "" must be forward or reverse', "cohort is no Cohort", "denial is no Regexp" ], wrong
  end
end

class WordingTest < Minitest::Test
  def offer(**)  = Htmseek::Offer.new(text: "What do %s do to %s?", of: "pest", beside: "plant", **)
  def domain(**) = Htmseek::Domain.new(name: "a", title: "A", profiles: [ "a" ], **)
  def kind(type, place, **) = Htmseek::EntityKind.new(type:, label: type, plural: "#{type.capitalize}s", place:, **)

  def test_the_noun_is_the_last_word = assert_equal(%w[notes documents], [ "garden notes", "documents" ].map { Htmseek::Wording.new(documents: it).noun })

  def test_a_kind_is_asked_for_by_its_plural_or_by_other_words
    assert_equal [ "pests", "animals" ], [ kind("pest", 1), kind("pest", 1, asked: "animals") ].map(&:asked)
  end

  def test_an_offer_fits_some_names
    assert offer.fits?("slug")
    assert_equal [ true, false ], %w[slug ant].map { offer(only: /slug/).fits?(it) }
    assert_equal [ false, true ], %w[slug ant].map { offer(except: /slug/).fits?(it) }
  end

  def test_an_offer_that_cannot_be_made
    assert_empty offer.problems
    assert_equal [ 'the offer "What of %s?" does not have %s twice', 'the offer "What of %s?" has an only that is no Regexp' ], offer(text: "What of %s?", only: "x").problems
  end

  def test_a_briefing_that_cannot_be_used
    assert_empty Htmseek::Briefing.new.problems
    assert_equal [ "closing is no Regexp", "subjects must be two or none" ], Htmseek::Briefing.new(closing: "x", subjects: %w[a]).problems
  end

  def test_a_briefing_has_words
    assert_equal [ "topic must be words, and not empty", "act must be words, and not empty", "sought must be words, and not empty" ],
                 Htmseek::Briefing.new(topic: nil, act: " ", sought: [ nil ]).problems
    assert_equal [ "named must be words, and not empty", "listing must be words, and not empty" ], Htmseek::Briefing.new(named: { "a" => 1 }, listing: "").problems
  end

  # A percent sign is no place, and a name may have one
  def test_an_offer_is_filled_by_position
    half = offer(text: "Does %s help 50% of people with %s? 100%d")

    assert_empty half.problems
    assert_equal "Does 5%s help 50% of people with %d? 100%d", half.fill("5%s", "%d")
    assert_equal "What do slugs do to hostas?", offer.fill("slugs", "hostas")
  end

  def test_a_domain_without_offers_asks_about_its_kinds_in_their_places
    made = domain(kinds: [ kind("soil", 2), kind("rock", nil), kind("plant", 1) ], wording: Htmseek::Wording.new(documents: "garden notes"))

    assert_equal %w[plant soil], made.placed.map(&:type)
    assert_equal [ [ "What do the notes say about %s and %s?", :topic, "plant" ], [ "What do the notes say about %s and %s?", :topic, "soil" ] ],
                 made.offers.map { it.to_h.values_at(:text, :of, :beside) }
    assert_equal [ offer ], made.with(offers: [ offer ]).offers
    assert_equal "soil", made.kind("soil").type
  end
end

class QuestionFormTest < Minitest::Test
  def question(**) = Htmseek::QuestionForm.new(pattern: /\Awhat eats (?<name>.+)\?\z/i, asks: "plant", answers: "pest", text: "What eats %s?", **)

  def test_the_name_is_captured
    assert_equal "hosta", question.name_in("what eats hosta?")
    assert_nil question.name_in("Who eats hosta?")
    assert_empty question.problems
  end

  def test_what_is_not_possible
    assert_match(/no named capture "name"/, question(pattern: /what eats (.+)/).problems.join)
    assert_match(/no named capture "name"/, question(pattern: "what").problems.join)
    assert_match(/without %s/, question(text: "What eats it?").problems.join)
    assert_match(/does not recognise its own text/, question(text: "Who eats %s?").problems.join)
  end
end

class FacetTest < Minitest::Test
  include PluginFixtures

  FITTING = { text: "x", list: %w[x], number: 2.5, date: Date.new(2024, 5, 1), boolean: false }.freeze
  UNFIT   = { text: 1, list: [ 1 ], number: "2024", date: "2024-05-01", boolean: "true" }.freeze

  def test_values_fit_their_type
    assert(FITTING.all? { |type, value| facet("x", type).fits?(value) })
    assert(UNFIT.none? { |type, value| facet("x", type).fits?(value) })
    refute facet("x", :number).fits?(Float::NAN)
    assert facet("x", :number).fits?(nil)
  end

  def test_a_value_is_made_into_its_type_or_is_none
    day = Date.new(2026, 1, 2)
    { text: [ [ 5, "5" ], [ :a, "a" ], [ [ "a" ], nil ] ], list: [ [ "a", %w[a] ], [ [ 1, "b" ], %w[1 b] ], [ [ nil ], nil ], [ { "a" => 1 }, nil ] ],
      number: [ [ "5", 5 ], [ "1.5", 1.5 ], [ "many", nil ], [ Float::NAN, nil ] ], boolean: [ [ "false", false ], [ 1, nil ] ],
      date: [ [ "2026-01-02", day ], [ Time.utc(2026, 1, 2, 9), day ], [ DateTime.new(2026, 1, 2), day ], [ "2024-13", nil ], [ "2024-02-30", nil ], [ 2024, nil ] ] }.each do |type, pairs|
      pairs.each { |given, made| made.nil? ? assert_nil(facet("x", type).cast(given), given.inspect) : assert_equal(made, facet("x", type).cast(given)) }
      assert_nil facet("x", type).cast(nil)
    end
  end

  # HTM keeps its own beside the facets
  def test_what_htm_writes_into_the_metadata_is_reserved
    assert_empty %w[enrichment write_gate robot_review cursor speaker].reject { facet(it).reserved? }
  end

  def test_a_value_is_read_from_the_facets_or_worked_out
    document = Htmseek::Document.new(title: "A", text: "a", facets: { "room" => "hall" }, people: [ Htmseek::Person.new(name: "Ann") ])

    assert_equal "hall", facet("room").value(document)
    assert_equal [ "Ann" ], facet("authors", :list, read: -> { it.people.map(&:name) }).value(document)
  end

  def test_a_date_is_stored_as_text = assert_equal([ "2024-05-01", 3 ], [ Htmseek::Facet.stored(FITTING[:date]), Htmseek::Facet.stored(3) ])

  def test_what_is_not_possible
    assert_match(/reserved/, facet("kind").problems.join)
    assert_match(/unknown type/, facet("x", :colour).problems.join)
    assert_match(/without %s/, facet("x", address: "https://a.example").problems.join)
    assert_match(/not lower case/, facet("Key X").problems.join)
  end
end
