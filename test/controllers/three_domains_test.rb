require "test_helper"
require_relative "../htmseek/crew_fakes"

# Three collections with the same document, each of another domain: what is
# looked for in a text, what it is called and what the robots are told is of the
# collection's own domain, and nothing is of the others
class ThreeDomainsTest < ActionDispatch::IntegrationTest
  TEXT = "Slugs eat hostas. Cytarabine treats leukemia. The Rhine flows through Basel."
  # Names in the text, as the reader of each domain would find them
  NAMED = { "garden" => { "slugs" => "pest", "hostas" => "plant" }, "ward" => { "cytarabine" => "chemical", "leukemia" => "disease" },
            "general" => { "Rhine" => "location", "Basel" => "location" } }.freeze

  setup do
    @places = NAMED.keys.to_h { |domain| [ domain, make_collection("Of #{domain}", domain:) ] }
    @places.each { |domain, place| name_things(fact(place), NAMED[domain]) }
    @source = nil
    [ Htmseek::Dataset.shelves, Htmseek::Crew.offices, Htmseek::Caretakers.offices ].each(&:clear)
  end

  teardown { [ Htmseek::Dataset.shelves, Htmseek::Crew.offices, Htmseek::Caretakers.offices ].each(&:clear) }

  def body = JSON.parse(response.body)
  # @return [Object] what the block finds out of the relations between the names of a collection
  def known(domain, &) = @places[domain].then { |place| place.within { yield Htmseek::Knowledge.for(Htmseek::Dataset.for(place)) } }
  def ask(path, domain) = get(at("/api/#{path}", @places[domain])) && body

  def called(entity) = HTM.db[:entities].where(id: entity).get(:name)

  # The document, and one fact from it with the whole text
  #
  # @return [Integer] the memory of the fact
  def fact(place)
    source   = Source.create(collection_id: place.id, kind: "shelf", name: "Shelf", where: "main", every_hours: 24)
    document = remember_document("one", collection: place, source:, kind: "shelf", title: "Notes", text: TEXT)
    HTM.db[:nodes].insert(namespace: place.namespace, content: TEXT, content_hash: SecureRandom.hex(32), epistemic_status: "extracted").tap do |node|
      HTM.db[:node_links].insert(from_node_id: node, to_node_id: document.node_id, kind: "derived_from")
      @namespace = place.namespace
    end
  end

  def name_things(node, named)
    named.each do |name, entity_type|
      entity = HTM.db[:entities].insert(namespace: @namespace, name:, entity_type:)
      HTM.db[:node_entities].insert(node_id: node, entity_id: entity, surface_text: TEXT[/#{name}/i], start_offset: TEXT.index(/#{name}/i))
    end
  end

  test "HTM looks for the things of the collection's domain" do
    types = @places.transform_values { |place| place.within { HTM::Domain.entity_types.map(&:name) } }

    assert_includes types["garden"], "pest"
    assert_includes types["ward"], "gene"
    assert_includes types["general"], "person"
    assert_not_includes types["garden"], "gene"
    assert_not_includes types["general"], "gene"
  end

  test "relations are read with the rules of the domain, and called what it calls them" do
    read = NAMED.keys.to_h { |domain| [ domain, known(domain) { |graph| graph.relations.map { [ called(it[:subject]), it[:predicate].to_s, called(it[:object]) ] } } ] }
    assert_equal({ "garden" => [ %w[slugs eats hostas] ], "ward" => [ %w[cytarabine treats leukemia] ], "general" => [] }, read)

    metas = NAMED.keys.to_h { |domain| [ domain, known(domain) { { "predicates" => it.predicates.map(&:stringify_keys), "precision" => it.precision.stringify_keys } } ] }
    assert_equal "feeds on", metas["garden"]["predicates"].find { it["name"] == "eats" }["label"]
    assert_not_includes metas["garden"].to_s, "treats"
    assert_equal [ true, true, false ], metas.values.map { it["precision"]["readable"] }
    assert_nil metas["garden"]["precision"]["tried"], "nobody has tried the rules of the garden"
  end

  test "a matrix has the kinds that it is asked for, by their names" do
    { "garden" => %w[pest plant], "ward" => %w[chemical disease] }.each do |domain, kinds|
      sides = known(domain) { it.matrix(*kinds) }.values_at(:rows, :cols).map { |side| side.pluck(:name) }
      assert_equal NAMED[domain].keys.map { [ it ] }, sides
    end
  end

  test "the page of each names its own kinds, and none another's" do
    pages = NAMED.keys.to_h { |domain| [ domain, get(collection_path(@places[domain])) && JSON.parse(css_select("script#htmseek").first.text) ] }

    assert_equal [ nil, nil, nil ], pages.values.map { it["wording"]["corpus"] }
    assert_equal [ %w[plant pest soil], %w[disease chemical gene] ], pages.values.first(2).map { |page| page["kinds"].map { it["type"] } }
  end

  test "health speaks of the published lists of the domain only" do
    sign_in
    HTM.db[:authority_records].insert(authority: "hgnc", external_id: "HGNC:1", entity_type: "gene", name: "GATA1")
    reports = NAMED.keys.to_h { |domain| [ domain, ask("memory/health", domain) ] }

    assert_match(/HGNC/, reports["ward"]["findings"].to_s)
    %w[garden general].each { assert_no_match(/HGNC|MeSH|gene\b/i, reports[it].to_s) }
    assert_equal [ "Beds terms", "MeSH terms", nil ], reports.values.map { |report| report["coverage"].find { it["id"] == "filed" }&.fetch("name") }
  end

  # The same kind of tag in each: only where the vocabulary belongs has it a title
  test "a vocabulary is called by its title in the collections it is for" do
    term  = HTM.db[:vocabulary_terms].insert(vocabulary: "mesh", external_id: "D1", label: "Shade", path: "mesh:shade")
    notes = NAMED.keys.to_h do |domain|
      tag = HTM.db[:tags].insert(namespace: @places[domain].namespace, name: "mesh:shade", vocabulary_term_id: term)
      HTM.db[:node_tags].insert(node_id: HTM.db[:nodes].where(namespace: @places[domain].namespace, epistemic_status: "asserted").get(:id), tag_id: tag)
      [ domain, ask("find?q=shade", domain)["found"].find { it["kind"] == "tag" }["note"] ]
    end

    assert_equal({ "garden" => "mesh, in mesh", "ward" => "MeSH, in mesh", "general" => "mesh, in mesh" }, notes)
  end

  test "the robots are told of the domain's own things, and never see the other collections" do
    told = NAMED.keys.to_h do |domain|
      data  = Htmseek::Dataset.for(@places[domain].refresh)
      words = Htmseek::Crew::Words.of(data)
      assert_equal NAMED[domain].keys.sort, data.entities.map(&:name).sort
      [ domain, words.put(Htmseek::Crew::Writer::PROMPT) ]
    end

    assert_match(/for a gardener.*the same plant/m, told["garden"])
    assert_match(/for a nurse.*the same disease/m, told["ward"])
    assert_no_match(/disease|gardener|plant/, told["general"])
  end

  # Any source may be in a collection of the ward, and only its own texts are cards from the catalogue
  test "what the texts are from is said by the sources, and by none when they differ" do
    place = @places["ward"]
    told  = -> { Htmseek::Crew::Words.of(Htmseek::Dataset.read(place.namespace)).put(Htmseek::Crew::Planner::PROMPT, count: 2, years: "2026", topics: "x") }
    assert_match(/2 case notes.*the words a document would use/m, told.call)
    remember_document("two", collection: place, source: make_source(collection: place), text: "Exercise helps.")
    assert_match(/2 case notes.*the words a document would use/m, told.call)
    get collection_path(place)
    assert_nil JSON.parse(css_select("script#htmseek").first.text)["wording"]["corpus"]
  end
end
