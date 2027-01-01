require "test_helper"
require "support/narrowing"
require "support/blind_index"

# The documents that match, and how they spread. In a database, without a model
class ResultSetTest < ActiveSupport::TestCase
  include Narrowing
  include BlindIndex

  Query   = Htmseek::Query
  QUERIES = [ "", "q=shade", "q=shade&f=facet.room.hall", "f=facet.keywords.shade&f=facet.room.attic", "f=term..beds%3Anorth", "f=name.plant.fern",
              "f=name.pest.slug&y=1998-2001", "y=2005", "f=facet.source.OTHER", "q=shade&f=facet.room.hall&f=facet.room.attic&y=2001-", "f=facet.year.2001",
              "f=facet.lacks.room", "f=facet.room.hall&f=facet.lacks.room", "q=shade&f=facet.room.attic&f=facet.lacks.room&f=facet.lacks.keywords", "f=facet.year.2001&f=facet.lacks.room",
              "f=facet.lacks.keywords", "f=facet.keywords.shade&f=facet.lacks.keywords" ].freeze

  setup { fill_shelves }

  def found(...) = keys(result(...).ids).sort
  def number_of(name) = @shelf.sources_dataset.first(name: "Shelf #{name}").id
  def each_query = QUERIES.each { yield it.sub("OTHER", number_of("other").to_s) }

  # @return [Hash{String => Integer}] what a value counts, by its text
  def counted(groups, of) = groups.find { it.of == of }&.values.to_a.to_h { [ it.text, it.count ] }

  # The statements that are run while the block does its work
  def statements
    list = []
    log  = Logger.new(IO::NULL)
    log.define_singleton_method(:add) { |_severity, message = nil, said = nil, &block| list << (message || said || block&.call).to_s }
    HTM.db.loggers << log
    yield
    list.grep(/SELECT/)
  ensure
    HTM.db.loggers.delete(log)
  end

  test "what the filters and the words find" do
    assert_equal BOOKS.size, result.total
    assert_equal %i[ferns hostas ivies mint mosses notes], found("q=shade")
    assert_equal %i[ferns hostas mosses], found("q=shade&f=facet.room.hall")
    assert_equal %i[ferns hostas ivies mint mosses], found("q=shade&f=facet.room.hall&f=facet.room.attic")
    assert_equal %i[ferns], found("f=facet.keywords.shade&f=facet.keywords.damp")
    assert_equal %i[ferns hostas ivies mint], found("f=term..beds%3Anorth")
    assert_equal %i[ferns hostas], found("f=name.pest.slug")
    assert_equal %i[ferns], found("f=name.pest.slug&f=name..fern")
    assert_equal %i[clover hostas mosses beets].sort, found("y=2001")
    assert_equal %i[hostas], found("f=facet.year.2001&f=facet.authors.Ann")
    assert_equal %i[beets ferns leeks notes], found("f=facet.source.#{number_of("other")}")
    assert_equal %i[ferns hostas], found("f=only..#{ids(:hostas, :ferns).join("-")}")
    assert_equal %i[ferns], found("q=slug+eats")
  end

  test "no number at a value is another than the total after choosing it" do
    each_query do |string|
      set = result(string)
      [ *set.counts.facets, *set.counts.terms, *set.counts.names ].each do |group|
        group.values.each do |value|
          filter = Query::Filter.read(value.filter)
          chosen = set.narrowed { |query| only_this(query, filter).with(filter) }
          assert_equal chosen.total, value.count, "#{string} and #{value.filter}"
        end
      end
      set.counts.years.now.each do |year, count|
        assert_equal set.narrowed { it.in_years(year..year) }.total, count, "#{string} and the year #{year}"
      end
    end
  end

  # A facet with a single value counts the others as if none was chosen: they are what one can switch to
  def only_this(query, filter)
    of = filter.key == "lacks" ? filter.value : filter.key
    return query unless filter.kind == :facet && of.in?(%w[room year])

    [ *query.filters_of(:facet, of), Query::Filter.read("facet.lacks.#{of}") ].reduce(query) { |all, one| all.without(one) }
  end

  test "beside a chosen value of a single one the others keep their count, beside one of a list they do not" do
    counts = result("f=facet.room.hall&f=facet.keywords.shade").counts

    assert_equal({ "hall" => 2, "attic" => 1 }, counted(counts.facets, "facet.room"))
    assert_equal 1, counted(result("f=facet.room.hall").counts.facets, "facet.room")["none"]
    assert_equal({ "shade" => 2, "damp" => 1 }, counted(counts.facets, "facet.keywords"))
    assert_equal %w[hall], counts.facets.find { it.of == "facet.room" }.values.select(&:on).map(&:text)
  end

  test "what is chosen is always there, also when nothing has it" do
    Htmseek::Settings.set("core", "column_values", 3, by: "me@example.org")
    set = result("q=nowhere&f=facet.room.cellar&f=facet.keywords.lawn&f=term..beds%3Anorth%3Aeast&f=name.plant.rose&f=name.plant.zinnia")

    assert_equal [ 0, 1 ], [ set.total, set.unknown.size ]
    set = result("q=nowhere&f=facet.room.cellar&f=facet.keywords.lawn&f=term..beds%3Anorth%3Aeast&f=name.plant.rose")
    assert_equal [ { "cellar" => 0 }, { "lawn" => 0 } ], %w[facet.room facet.keywords].map { counted(set.counts.facets, it) }
    assert_equal({ "East corner" => 0 }, counted(set.counts.terms, "term.beds."))
    assert_equal 1, counted(result("f=facet.keywords.lawn").counts.facets, "facet.keywords")["lawn"]
  end

  test "there is more when there is more" do
    Htmseek::Settings.set("core", "column_values", 3, by: "me@example.org")
    keywords, plants = result.counts.then { |counts| [ counts.facets.find { it.of == "facet.keywords" }, counts.names.first ] }

    assert_equal [ 4, "none", true, 3, true ], [ keywords.values.size, keywords.values.last.text, keywords.more, plants.values.size, plants.more ]
    assert_not result.counts.facets.find { it.of == "facet.room" }.more
  end

  test "the years, with the ones beside those that are chosen, and what has none" do
    years = result("q=shade&y=2001").counts.years

    assert_equal({ 1998 => 2, 2001 => 2, 2005 => 1 }, years.now)
    assert_equal({ 1998 => 3, 2001 => 4, 2005 => 4 }, years.all)
    assert_equal [ 0, 1, 1 ], [ years.undated, result("q=shade").counts.years.undated, result.counts.years.undated ]
  end

  test "a search that is narrowed by the only source has its name" do
    fill_attic
    only = @attic.sources_dataset.first

    assert_equal({ only.name => 4 }, counted(result("f=facet.source.#{only.id}", @attic).counts.facets, "facet.source"))
    source = Htmseek::ResultSet::Answer.new(result("f=facet.source.#{only.id}", @attic)).to_h.dig(:counts, :facets).first
    assert_equal [ "Source", only.name, true ], [ source[:label], *source[:values].first.values_at(:text, :on) ]
  end

  test "none: the documents that have no value of a facet, or no date" do
    rooms = counted(result.counts.facets, "facet.room")

    assert_equal [ 1, BOOKS.size ], [ rooms["none"], rooms.values.sum ]
    assert_equal 1, counted(result.counts.facets, "facet.keywords")["none"]
    assert_equal [ %i[notes] ] * 3, %w[room authors date].map { found("f=facet.lacks.#{it}") }
    assert_equal %i[clover roses], found("f=facet.lacks.room").then { found("f=facet.room.hall&f=facet.lacks.isbn") + found("y=2001-2005&f=facet.lacks.keywords") + found("f=facet.keywords.sun&f=facet.keywords.prune") + found("f=facet.room.attic&f=facet.keywords.lawn") }.uniq.sort
    assert_nil counted(result("f=facet.room.hall").counts.facets, "facet.keywords")["none"]
  end

  test "none is chosen as any other value" do
    chosen = result("f=facet.lacks.room").counts.facets.find { it.of == "facet.room" }

    assert_equal({ "hall" => 5, "attic" => 4, "cellar" => 2, "none" => 1 }, chosen.values.to_h { [ it.text, it.count ] })
    assert_equal [ "facet.lacks.room" ], chosen.values.select(&:on).map(&:filter)
  end

  test "none and a value of a facet with a single one find the documents of either, and both can be taken back" do
    both = result("f=facet.room.cellar&f=facet.lacks.room")

    assert_equal [ %i[beets leeks notes], 3 ], [ keys(both.ids).sort, both.total ]
    assert_equal %w[cellar none], both.counts.facets.find { it.of == "facet.room" }.values.select(&:on).map(&:text)
    assert_equal %i[ferns hostas mosses notes], found("q=shade&f=facet.lacks.room&f=facet.room.hall")
    assert_equal %i[ivies mint], found("q=shade&f=facet.room.attic&f=facet.lacks.room&f=term..beds%3Anorth")
    assert_equal %w[facet.room], both.narrowing(result.counts.facets).then { |left| result.counts.facets.map(&:of) - left.map(&:of) }
  end

  test "none and a value of a list find nothing, as two values that no document has both do, and both stay" do
    both = result("f=facet.keywords.shade&f=facet.lacks.keywords")

    assert_equal [ 0, 0 ], [ both.total, result("f=facet.keywords.sun&f=facet.keywords.lawn").total ]
    assert_equal({ "shade" => 0, "none" => 0 }, counted(both.counts.facets, "facet.keywords"))
  end

  test "none is gone when the document has a value" do
    Htmseek::Shelf.items("other")["notes"].merge!(room: "cellar", people: [ Htmseek::Person.new(name: "Ann") ])
    read(@other)
    @shelf.refresh
    assert_equal [ [], [], %i[notes] ], %w[room authors date].map { found("f=facet.lacks.#{it}") }
    assert_nil counted(result.counts.facets, "facet.room")["none"]
  end

  SPELLINGS = { "Ann" => %w[Ann Annie], "Bo" => %w[Bo Bob], "Dee Fox" => [ "Dee Fox", "D Fox", "Fox D" ] }.freeze

  # A set of the shelf whose authors are found by all their spellings, and by their documents when those are too many
  def spelled(string, ids: nil)
    place   = Htmseek::ResultSet::Place.new(@shelf, Htmseek.registry)
    writers = Htmseek::Facet.new(key: "authors", label: "Authors", type: :list, means: ->(_collection, name) { SPELLINGS[name] }, ids:)
    place.define_singleton_method(:facets) { [ writers ] }
    Htmseek::ResultSet.new(Query.read(string), @shelf, place:)
  end

  test "a value that stands for several stored ones is counted by HTM, beyond what it lists" do
    HTM.db.run(<<~SQL)
      INSERT INTO nodes (content, content_hash, namespace, occurred_at, metadata)
      SELECT 'Paper ' || n, md5('paper ' || n), #{HTM.db.literal(@shelf.namespace)}, now(),
             jsonb_build_object('document_id', 900000 + n, 'authors', (ARRAY['Dee Fox', 'D Fox', 'Fox D', 'Dee Fox'])[n % 3 + 1:n % 3 + CASE WHEN n <= 300 THEN 2 ELSE 1 END]) FROM generate_series(1, 1500) n
    SQL
    set = spelled("f=facet.authors.Dee+Fox")

    assert_equal [ 1_500, true, [] ], [ set.total, set.exact?, set.unknown ], "300 of them have two of the spellings, and count once"
    assert_equal({ "Dee Fox" => 600, "D Fox" => 600, "Fox D" => 600 }, set.facets(by: { metadata: { "authors" => { limit: 10 } } })[:metadata]["authors"])
  end

  test "two such values are one spelling of each, and who is unknown finds nothing" do
    Htmseek::Shelf.items["hostas"][:people] = [ Htmseek::Person.new(name: "Annie"), Htmseek::Person.new(name: "Bob") ]
    read(@main)
    @shelf.refresh

    assert_equal [ %i[ferns hostas], %i[ferns hostas mosses ivies mint beets].sort ], [ keys(spelled("f=facet.authors.Ann&f=facet.authors.Bo").ids).sort, keys(spelled("f=facet.authors.Bo").ids).sort ]
    assert_equal [ 0, %w[facet.authors.Zed] ], spelled("f=facet.authors.Zed", ids: ->(*) { }).then { [ it.total, it.unknown.map(&:to_s) ] }
  end

  test "of more combinations than HTM is asked about, the next value is found by its documents" do
    stub_const(Htmseek::ResultSet::Found, :MOST_MEANT, 2) do
      set = spelled("f=facet.authors.Ann&f=facet.authors.Bo", ids: ->(_collection, name, _limit) { ids(:ferns, :mosses) if name == "Bo" })

      assert_equal [ %i[ferns], false ], [ keys(set.ids), set.asked.nothing? ]
      assert_equal %i[ferns], keys(spelled("f=facet.authors.Ann&f=facet.authors.Bo").ids), "without ids: Bo as it is written"
    end
  end

  test "sources are counted when there are two" do
    fill_attic
    assert_equal({ "Shelf main" => 9, "Shelf other" => 4 }, counted(result.counts.facets, "facet.source"))
    assert_empty counted(result("", @attic).counts.facets, "facet.source")
  end

  test "the terms, and what is below the deepest that is chosen" do
    assert_equal({ "North bed" => 4, "South bed" => 3 }, counted(result.counts.terms, "term.beds."))
    assert_equal [ true, false ], result.counts.terms.first.values.map(&:below)
    north = result("f=term..beds%3Anorth").counts.terms
    assert_equal [ { "North bed" => 4 }, { "East corner" => 2 } ], [ counted(north, "term.beds."), counted(north, "term..beds:north") ]
    assert_equal [ "beds", "beds:north" ], north.last.about.values_at(:vocabulary, :under)
  end

  test "only the terms that are shown are looked up for what is below them" do
    leaves = (1..20).map { "beds:north:leaf-#{it}" }
    @shelf.within { HTM::Models::NodeTag.link_names(node_id: named(:ferns).node_id, names: leaves) }
    groups = nil
    seen = statements { groups = result("f=term..beds%3Anorth").counts.terms }
    looked = seen.grep(/starts_with/).sum { it[/ARRAY\[(.*?)\]/m, 1].to_s.scan("'beds").size }

    assert_operator looked, :>, 0
    assert_operator looked, :<=, groups.sum { it.values.size }
    assert_equal [ true ], groups.first.values.map(&:below)
  end

  test "equal numbers go by the text without case and accents, then by the text and the filter" do
    values = [ %w[Zed z], %w[berry b], %w[Émile e], %w[Cherry c], %w[apple a2], %w[apple a1] ].map do |text, filter|
      Htmseek::ResultSet::Counts::Value.new(text:, count: 1, filter:)
    end

    assert_equal %w[a1 a2 b c e z], Htmseek::ResultSet::Counts::Listing.ranked(values).map(&:filter)
    group = Htmseek::ResultSet::Counts::Group.new(of: "facet.x", label: "X", values:)
    assert_equal %w[a1 a2 b c e z], Htmseek::Charts::Bars.new(nil).chart(group)[:values].pluck(:filter)
  end

  test "a vocabulary without a prefix leaves out tags that are none of its terms" do
    @shelf.within { HTM::Models::NodeTag.link_names(node_id: named(:beets).node_id, names: %w[storage:sand]) }
    plain = [ Htmseek::Vocabulary.new(name: "beds", title: "Beds") ]
    Htmseek.registry.stub(:vocabularies_for, plain) do
      assert_equal({ "beds" => 7 }, counted(result.counts.terms, "term.beds."))
      assert_equal({ "North bed" => 4, "South bed" => 3 }, counted(result("f=term..beds").counts.terms, "term..beds"))
    end
  end

  test "the names by type, in the order of the domain" do
    groups = result.counts.names

    assert_equal [ %w[name.plant name.pest name.soil], %w[Plants Pests Soils] ], [ groups.map(&:of), groups.map(&:label) ]
    assert_equal({ "slug" => 2, "aphid" => 1 }, counted(groups, "name.pest"))
  end

  test "a name with two types stands once, and its filter means both" do
    mention(named(:beets).node_id, "loam" => "plant")
    set = result
    soil = set.counts.names.find { it.of == "name.soil" }.values.sole

    assert_equal [ "name..loam", 3 ], [ soil.filter, soil.count ]
    assert_equal [ 3, 1 ], [ result("f=name..loam").total, result("f=name.plant.loam").total ]
    assert_not_includes set.counts.names.first.values.map(&:text), "loam"
  end

  test "all values of one of them, and those with a text in them" do
    counts = result("f=facet.room.hall").counts

    assert_equal({ "hall" => 5, "attic" => 4, "cellar" => 2, "none" => 1 }, counted([ counts.all_of("facet.room") ], "facet.room"))
    assert_equal [ 1, nil ], [ result.counts.all_of("facet.keywords", like: "NO"), counts.all_of("facet.keywords") ].map { counted([ it ], "facet.keywords")["none"] }
    assert_equal %w[attic], counts.all_of("facet.room", like: "TT").values.map(&:text)
    assert_equal({ "isbn-ferns" => 1 }, counted([ counts.all_of("facet.isbn", like: "fern") ], "facet.isbn"))
    assert_equal({ "East corner" => 2 }, counted([ result.counts.all_of("term..beds:north") ], "term..beds:north"))
    assert_equal({ "North bed" => 2, "South bed" => 2 }, counted([ counts.all_of("term.beds.") ], "term.beds."))
    assert_equal({ "slug" => 2, "aphid" => 1 }, counted([ counts.all_of("name.pest") ], "name.pest"))
    assert_equal [ nil ], %w[facet.color term.none. name mood.x].map { counts.all_of(it) }.uniq
  end

  test "all first levels of a vocabulary, not only as many as the column shows" do
    names = (1..9).map { "beds:row-#{it}" }
    @shelf.within { HTM::Models::NodeTag.link_names(node_id: named(:notes).node_id, names:) }
    limit = Htmseek::Settings.section("core")["column_values"]
    assert_operator names.size, :>, limit

    column = result.counts.terms.first
    assert_equal [ limit, true ], [ column.values.size, column.more ]
    assert_equal [ 11, false ], result.counts.all_of("term.beds.").then { [ it.values.size, it.more ] }
    assert_equal 9, result.counts.all_of("term.beds.", like: "row").values.size
  end

  test "the first levels of a vocabulary without a prefix of its own come with the most documents first too" do
    vocabulary = Htmseek::Vocabulary.new(name: "trees", title: "Trees", item: "tree")
    place = Data.define(:vocabularies, :settings).new([ vocabulary ], { "column_values" => 6 })
    set   = Data.define(:query, :first).new(Query.new, { tags: { "oaks" => 9, "made-by-htm" => 7, "ashes" => 3 } })

    Htmseek::ResultSet::Counts::Tags.stub(:roots, %w[ashes elms oaks]) do
      assert_equal({ "oaks" => 9, "ashes" => 3 }.to_a, Htmseek::ResultSet::Counts::Terms.new(set, place).roots(vocabulary).counts.to_a)
    end
  end

  test "of the whole collection only the first answer is kept, whatever a visitor asks for" do
    Htmseek::ResultSet::Asking.reset!
    paths = (1..30).map { "term..beds:no-#{it}" }
    2.times { paths.each { |path| result.counts.all_of(path) } }

    kept = Htmseek::ResultSet::Asking::ANSWERS[@shelf].at(@shelf.revision).instance_variable_get(:@slots)
    assert_operator kept.size, :<=, 2, kept.keys.inspect
  end

  test "suggestions narrow well, are not chosen yet, and come only when there is too much to draw" do
    assert_empty result.suggestions
    Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
    given = result.suggestions

    assert_equal 5, given.size
    assert_equal given.map(&:filter).uniq, given.map(&:filter)
    assert given.all? { it.count.between?(3, 7) }
    assert_operator given.map(&:of).tally.values.max, :<=, 2
    assert_empty result("f=facet.room.hall").suggestions
  end

  test "a suggestion does not widen what is chosen, and a second value of a list still narrows" do
    rooms = fill_two_rooms(hall: 20, attic: 10)
    offered = ->(string) { result(string, rooms).suggestions.map(&:filter) }

    assert_equal 30, result("f=facet.room.hall&f=facet.room.attic", rooms).total
    assert_empty offered.("f=facet.room.hall").grep(/\Afacet\.room\./)
    assert_includes offered.("f=facet.room.hall"), "facet.keywords.damp"
    assert_includes offered.("f=facet.keywords.shade"), "facet.keywords.damp"
  end

  test "equal numbers stand in one order, by their text as a reader has it, also where the list is cut" do
    Htmseek::Settings.set("core", "column_values", 3, by: "me@example.org")
    collection = make_collection("Ties", domain: "garden")
    source = attach_shelf(collection:, where: "ties")
    Htmseek::Shelf.items("ties")["one"] = { title: "One", text: "A bed.", keywords: %w[apple berry Cherry date Elder] }
    read(source)
    collection.refresh
    counts = result("", collection).counts
    keywords = ->(group) { group.values.map(&:text) }

    assert_equal %w[apple berry Cherry date Elder], keywords.(counts.all_of("facet.keywords"))
    assert_equal %w[apple berry Cherry], keywords.(counts.facets.find { it.of == "facet.keywords" })
  end

  test "the page of results, with what the words found" do
    hit = result("q=deep+shade").hits.sole

    assert_equal [ "Ferns", "1998-04-01", 1998, "hall", "shelf", 1, nil ], hit.to_h.values_at(:title, :date, :year, :venue, :kind, :pieces, :piece)
    assert_equal [ [ "Ferns like ", false ], [ "deep", true ], [ " ", false ], [ "shade", true ] ], hit.passage.first(4)
    assert_equal %w[name.plant.fern name.pest.slug term..beds:north].sort, hit.marks.map(&:filter).sort
  end

  test "without words the text begins below its title, and a chosen mark is not said again" do
    hit = result("f=name.plant.fern").hits.sole

    assert_equal [ [ BOOKS[:ferns].last, false ] ], hit.passage
    assert_not_includes hit.marks.map(&:filter), "name.plant.fern"
  end

  test "pages, and none beyond the last" do
    Htmseek::Settings.set("core", "results_shown", 5, by: "me@example.org")
    pages = (1..4).map { |number| result("p=#{number}").hits.map(&:id) }

    assert_equal [ 5, 5, 2, 0 ], pages.map(&:size)
    assert_equal [ result.ids, 3 ], [ pages.flatten, result.pages ]
  end

  test "by date, or in natural order" do
    newest = result("q=shade&s=newest")

    assert_equal [ :mint, :notes ], keys(newest.ids).values_at(0, -1)
    assert_equal [ :newest, :best, :newest ], [ newest.sort, result("q=shade").sort, result.sort ]
    assert_equal [ 1998, nil ], result("q=shade&s=oldest").hits.values_at(0, -1).map(&:year)
  end

  test "what has no date comes last also when no order is asked for" do
    assert_equal [ 2005, :notes ], [ result.hits.first.year, keys(result.ids).last ]
    assert_equal result("s=newest").ids, result.ids
  end

  test "when nothing has a date, the latest to arrive come first and no year is told" do
    Document.dataset.where(collection_id: @shelf.id).each do |document|
      document.update(date: nil)
      HTM.db[:nodes].where(id: document.node_ids).update(metadata: Sequel.lit("metadata - 'dated'"))
    end
    set = result

    assert_equal Document.where(collection_id: @shelf.id).reverse(:id).select_map(:id), set.ids
    assert_equal [ {}, :newest, [ nil ] ], [ set.counts.years.all, set.sort, set.hits.map(&:date).uniq ]
  end

  # HTM lists the first thousand, for which a document without a date is as new as its import
  test "when not all are listed, they are the newest only if each has a date" do
    { "s=newest" => nil, "s=oldest" => nil, "" => nil, "y=1990-2020" => :newest, "q=shade&s=newest" => :best }.each do |query, order|
      set = result(query)
      set.stub(:complete?, false) do
        order.nil? ? assert_nil(set.sort, query) : assert_equal(order, set.sort, query)
        assert_equal :notes, keys(set.ids).last, query if order.nil?
      end
    end
  end

  test "like another one, the nearest first, and not that one itself" do
    { ferns: { 1 => 1 }, mosses: { 1 => 1, 2 => 1 }, roses: { 1 => 1, 2 => 5 } }.each { |key, numbers| mean(key, numbers) }
    BOOKS.keys.without(:ferns, :mosses, :roses).each { mean(it, 3 => 1) }
    like = result("f=like..#{ids(:ferns).first}")

    assert_equal %i[mosses roses], keys(like.ids).first(2)
    assert_not_includes like.ids, ids(:ferns).first
    assert_equal [ :best, 11 ], [ like.sort, like.total ]
    assert_equal %i[mosses hostas], keys(result("q=shade&f=facet.room.hall&f=like..#{ids(:ferns).first}").ids)
  end

  test "like another one, also when the index of the vectors does not see the others" do
    BOOKS.each_key.with_index { |key, at| mean(key, 3 => 1, 10 + at => 0.1) }
    with_blind_index { assert_equal 11, result("f=like..#{ids(:ferns).first}").ids.size }
  end

  # Its own pieces are the nearest to it, and are left out
  test "like another one, when the index sees nothing but its own pieces" do
    BOOKS.each_key.with_index { |key, at| mean(key, 3 => 1, 10 + at => 0.1) }
    long = shelve_long
    long.node_ids.each_with_index { |id, at| HTM.db[:nodes].where(id:).update(embedding: "{1:1,#{100 + at}:0.01}/2000") }
    with_blind_index(finds: long.node_ids.size) { assert_equal BOOKS.size, result("f=like..#{long.id}").ids.size }
  end

  test "what means nothing here is named, and nothing is found" do
    fill_attic
    elsewhere = Document.first(collection_id: @attic.id).id
    HTM.db[:nodes].where(id: named(:mint).node_id).update(embedding: nil)
    unknown = [ "facet.color.red", "facet.year.soon", "term..North Bed", "name.plant.zinnia", "name..12", "like..#{elsewhere}", "like..#{ids(:mint).first}", "like..999999999" ]

    unknown.each do |filter|
      set = result("q=shade&f=#{filter}")
      assert_equal [ [ filter ], 0, [], [] ], [ set.unknown.map(&:to_s), set.total, set.ids, set.hits ]
    end
    assert_equal [ [], 0 ], result("f=only..#{elsewhere}").then { [ it.unknown, it.total ] }
  end

  test "nobody has to be asked when nothing can match" do
    set = Htmseek::ResultSet.new(Query.read("q=shade&f=facet.color.red&f=facet.room.hall"), @shelf, memory: -> { flunk "asked" })

    assert_equal [ 0, true, {} ], [ set.total, set.exact?, set.counts.years.now ]
    assert_equal({ total: 0, total_is: :exact, capped: [], ids: [], metadata: { "room" => {} }, time: {} }, set.facets(by: { metadata: "room", time: :year }))
  end

  test "a facet that finds its documents itself" do
    seen = []
    finds = ->(collection, value, limit) { seen << [ collection.id, value, limit ] && (value == "x" ? ids(:ferns, :roses) : nil) }
    facet = Htmseek::Facet.new(key: "maker", label: "Maker", type: :text, ids: finds)
    Htmseek.registry.stub(:facets_for, [ *Htmseek.registry.facets_for(kinds: %w[shelf]), facet ]) do
      assert_equal %i[ferns roses], found("f=facet.maker.x")
      assert_equal [ [ @shelf.id, "x", 1001 ] ], seen.uniq
      assert_equal %i[ferns], found("q=shade&f=facet.maker.x")
      assert_equal %w[facet.maker.y], result("f=facet.maker.y").unknown.map(&:to_s)
      assert_predicate result("f=facet.maker.x"), :exact?
    end
  end

  test "what a facet finds itself is all of it up to a thousand" do
    { 1000 => false, 1001 => true }.each do |size, more|
      facet = Htmseek::Facet.new(key: "maker", label: "Maker", type: :text, ids: ->(_, _, limit) { (1..size).first(limit) })
      place = Struct.new(:collection, :facets).new(@shelf, [ facet ])
      found = Htmseek::ResultSet::Found.new(Query.read("f=facet.maker.x"), place)
      assert_equal [ more, 1000 ], [ found.capped?, found.to_h.values.sole.size ]
    end
  end

  test "a value that stands for too many, of a facet that finds nothing itself, is not all of it" do
    { 100 => false, 101 => true }.each do |size, more|
      facet = Htmseek::Facet.new(key: "maker", label: "Maker", type: :list, means: ->(_, _) { Array.new(size) { "m#{it}" } })
      place = Struct.new(:collection, :facets).new(@shelf, [ facet ])
      assert_equal more, Htmseek::ResultSet::Found.new(Query.read("f=facet.maker.x"), place).capped?
    end
  end

  test "the passage of a text that is written in Markdown has no signs, and what was found is still marked" do
    long = shelve_long
    hit  = ->(query) { result(query).hits.sole.passage }
    assert_match(/\A## Part 1\n/, hit["f=only..#{long.id}"].sole.first, "as it is written")

    Htmseek::Markdown.stub(:written?, ->(kind) { kind == "shelf" }) do
      assert_match(/\APart 1\n\nLine 1\.0 says/, hit["f=only..#{long.id}"].sole.first)
      found = hit["q=orchid+last"]
      assert_equal [ [ "Last", true ], [ "orchid", true ] ], found.select(&:last)
      assert_no_match(/#/, found.map(&:first).join)
    end
  end

  test "the signs of a passage go whole, also where a found word stands between them" do
    passages = Htmseek::ResultSet::Hits::Passages

    assert_equal [ [ "…in ", false ], [ "deep", true ], [ " shade, see the list", false ] ],
                 passages.unsigned([ [ "…in **", false ], [ "deep", true ], [ "** shade, see [the list](https://example.org/list)", false ] ])
    assert_equal [], passages.unsigned([])
  end

  test "a long book is one document, with the passage of the piece that has the word" do
    long = shelve_long
    assert_operator long.node_ids.size, :>, 5

    assert_equal [ BOOKS.size + 1, 7 ], [ result.total, result("q=shade").total ]
    hit = result("q=orchid").hits.sole
    assert_equal [ long.id, long.node_ids.size, long.node_ids.size ], [ hit.id, hit.pieces, hit.piece ]
    assert_includes hit.passage, [ "orchid", true ]
    assert_not hit.passage.last.first.end_with?("…")
    assert_equal [ "…", false ], result("q=line+7.30").hits.sole.passage.then { [ it.first.first.first, it.last.last ] }
    assert_equal 3, result("q=shade&f=name.plant.fern&f=facet.room.hall&y=2010").hits.sole.piece
    assert_equal 0, result("q=orchid&f=name.plant.fern").total
  end

  test "among many long books none takes the place of another" do
    set  = result("q=compost", fill_long_shelf)
    hits = set.hits

    assert_equal [ 120, 120, 25, 25 ], [ set.total, set.ids.uniq.size, hits.size, hits.map(&:id).uniq.size ]
    assert hits.all? { it.pieces > 1 && it.passage.include?([ "compost", true ]) }
  end

  test "what was forgotten, or was only in an older text, is not found" do
    Htmseek::Memory::Store.new(@shelf).forget(named(:ferns), by: "me@example.org")
    books["mosses"][:text] = "Moss covers stones."
    read(@main)
    @shelf.refresh

    assert_equal %i[hostas ivies mint notes], found("q=shade")
    assert_equal %w[like..%d], [ result("f=like..#{ids(:ferns).first}").unknown.sole.to_s.sub(/\d+/, "%d") ]
  end

  test "a change is seen by the next one who asks, and one answer is about one revision" do
    before = result
    assert_equal [ 12, 5 ], [ before.total, result("q=shade&f=facet.keywords.damp&f=facet.room.hall").total + 3 ]
    books["ferns"][:room] = "attic"
    read(@main)
    HTM.db[:htmseek_collections].where(id: @shelf.id).update(revision: Sequel[:revision] + 1)
    @shelf.refresh

    assert_equal({ "hall" => 4, "attic" => 5, "cellar" => 2, "none" => 1 }, counted(result.counts.facets, "facet.room"))
    assert_equal [ before.revision + 1, 12 ], [ result.revision, before.total ]
  end

  test "the whole collection is counted once for everybody" do
    result.counts.years.all
    seen = statements { result.first }

    assert_empty seen.grep(/matches_0/)
  end

  test "a page takes few statements, and none reads all there is" do
    result.counts.years.all
    seen = statements { result("q=shade&f=facet.room.hall&f=facet.keywords.shade&y=1998-2005").then { |set| [ set.counts.facets, set.counts.terms, set.counts.names, set.counts.years.all, set.hits ] } }

    # One of them asks which kinds of sources the collection has, for the tags that come with documents (Htmseek::FreeTags);
    # one counts "none" beside the chosen room, as if no room was chosen
    assert_operator seen.size, :<=, 14, seen.join("\n\n")
    own = seen.reject { it.include?("matches_0") }
    assert own.all? { it.match?(/LIMIT|\bIN \(|= 'core'|collection_id" = \d|unnest/) }, own.join("\n\n")
  end

  test "the documents of another collection are never in it" do
    fill_attic
    attic = Document.where(collection_id: @attic.id).select_map(:id)

    assert_equal [ 4, 3 ], [ result("", @attic).total, result("q=shade", @attic).total ]
    assert_empty result.ids & attic
    assert_equal 0, result("f=only..#{attic.join("-")}").total
  end

  test "what whoever asks HTM themselves needs" do
    words, options = result("q=shade&f=facet.room.hall").matching
    rows = @shelf.within { Htmseek::Memory.with("Atlas Test") { |htm| htm.recall(words, raw: true, observe: false, limit: 10, **options) } }

    assert_equal %i[ferns hostas mosses], keys(Document.where(id: rows.map { |row| Version.first(id: Piece.first(node_id: row["id"]).version_id).document_id }).select_map(:id)).sort
    assert_equal({ time: { "1998-04" => 1, "2001-04" => 2 } }, result("q=shade&f=facet.room.hall").facets(by: { time: :month }).slice(:time))
  end

  test "a dataset of these documents, in which nothing else exists" do
    set  = result("q=shade&f=facet.room.hall")
    data = set.dataset

    assert_equal set.ids.sort, data.articles.map(&:id).sort
    assert_equal %w[fern hosta moss slug], data.entities.map(&:name).sort
    assert_equal [ 2, set.ids.first(1) ], [ data.entities.find { it.name == "slug" }.article_ids.size, set.dataset(limit: 1).articles.map(&:id) ]
    assert_same data, result("q=shade&f=facet.room.hall").dataset
    assert_empty result("q=nowhere").dataset.articles
  end

  test "whether they are few enough" do
    assert_equal [ true, true, false ], [ result.complete?, result.at_most?(12), result.at_most?(11) ]
  end

  private
    # A collection with so many books in each room. The first 14 have the keyword "shade", the first 7 "damp" too.
    # More than 10 are too many to draw
    def fill_two_rooms(rooms)
      Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
      make_collection("Two rooms", domain: "garden").tap do |collection|
        source = attach_shelf(collection:, where: "rooms", limit: 50)
        rooms.flat_map { |room, held| [ room.to_s ] * held }.each_with_index do |room, number|
          keywords = [ ("shade" if number < 14), ("damp" if number < 7) ].compact
          Htmseek::Shelf.items("rooms")["room-#{number}"] = { title: "Room #{number}", text: "Bed #{number} is one of many.", room:, keywords: }
        end
        read(source)
        collection.refresh
      end
    end
end
