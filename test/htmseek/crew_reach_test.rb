require "test_helper"
require "support/narrowing"
require "support/one_connection"
require "support/scripted_models"
require "support/scripted_crew"

# With a query that leaves a few documents, nothing the crew does brings, cites or
# counts another one: not a search, not a name, not a chart, not a kept answer
class CrewReachTest < ActiveSupport::TestCase
  include Narrowing
  include OneConnection
  include ScriptedModels

  Crew = Htmseek::Crew
  OPENED_BY_A_CHART = "The plant in the most books here is %<leading>s [chart 1].\n\n- Slugs eat ferns [%<kept>s]."

  setup do
    fill_shelves
    @folder = Dir.mktmpdir
    Crew.offices[@shelf] = @office = Crew::Office.new("reach", @shelf.answers_namespace, pages: Crew::Pages.new(@folder))
    @eaten  = take_from(:hostas, "Slugs eat hostas in shade, shade, shade.", "hosta" => "plant", "slug" => "pest")
    @kept   = take_from(:ferns, "Slugs eat ferns.", "fern" => "plant", "slug" => "pest")
  end

  teardown do
    Crew.model = nil
    [ Crew.offices, Htmseek::Dataset.shelves ].each(&:clear)
    Htmseek::Memory.reset!
    FileUtils.remove_entry(@folder)
  end

  def reach(string = "f=only..#{ids(:ferns, :mosses).join("-")}") = @shelf.within { Crew::Reach.of(result(string)) }
  def library(reach = self.reach) = Crew::Library.new(reach, kept: @office.kept)
  def inside = ids(:ferns, :mosses)

  # What hangs on a book, and names something
  def take_from(key, content, names)
    HTM.db[:nodes].insert(content:, namespace: @shelf.namespace, content_hash: SecureRandom.hex(32), epistemic_status: "extracted", occurred_at: Time.now, metadata: Sequel.pg_jsonb({})).tap do |id|
      HTM::Models::NodeLink.dataset.insert(from_node_id: id, to_node_id: named(key).node_id, kind: "derived_from")
      mention(id, names)
    end
  end

  def found(library, way, words) = with_models { @shelf.within { library.public_send(way, words) } }

  # ── searches ──

  test "a search finds in these documents only, propositions too" do
    %i[search search_words].each do |way|
      all  = found(library(reach("")), way, "shade")
      some = found(library, way, "shade")

      assert_includes all.map(&:id), @eaten
      assert_operator all.map(&:article_id).uniq.size, :>, 2
      assert_equal inside.sort, some.map(&:article_id).uniq.sort, way.to_s
    end
  end

  test "the best of the others take no place" do
    rows = with_models { @shelf.within { reach.recall("shade", strategy: :fulltext, limit: 1) } }

    assert_equal 1, rows.size
    assert_includes inside.map { Document[it].node_id } << @kept, rows.first["id"]
  end

  test "every way of HTM to search is kept to them, and an answer for others is not given again" do
    mine = inside.map { Document[it].node_id } << @kept
    [ {}, { sources: %i[fulltext vector entities tags] } ].each do |more|
      with_models do
        @shelf.within do
          wide = reach("").recall("Slugs eat hostas in the shade", strategy: :hybrid, limit: 50, **more)
          near = reach.recall("Slugs eat hostas in the shade", strategy: :hybrid, limit: 50, **more)
          assert_includes wide.map { it["id"] }, @eaten
          assert_empty near.map { it["id"] } - mine
          assert_not_empty near
          assert_empty reach.recall("Slugs eat hostas in the shade", strategy: :vector, limit: 50).map { it["id"] } - mine
          assert_equal wide.size, reach("").recall("Slugs eat hostas in the shade", strategy: :hybrid, limit: 50, **more).size
        end
      end
    end
  end

  # ── names and numbers ──

  test "a name is known from these documents, with what stands beside it there" do
    all, some = library(reach("")), library
    assert_equal [ 2, %w[fern hosta] ], all.entity("slug", about: "shade").then { [ it[:articles], it[:related] ] }
    assert_equal [ 1, %w[fern], [ @kept ] ], some.entity("slug", about: "shade").then { [ it[:articles], it[:related], it[:evidence].map(&:id) ] }
    assert_nil some.entity("hosta", about: "shade")
    assert_equal %w[fern moss], some.entities(about: "shade", type: "plant").map { it[:entity].name }.sort
  end

  test "a memory is read again only when it is of these" do
    assert_equal [ @kept ], library.memories([ @eaten, @kept, Document[ids(:roses).first].node_id ]).map(&:id)
  end

  test "of two documents with the same text the one that was asked about is cited" do
    memory = named(:ferns).node_id
    twin   = remember_twin(:ferns)
    data   = Htmseek::Dataset.part(@shelf, [ twin.id ], revision: @shelf.revision + 1)
    lone   = Crew::Reach.new(data:, query: "f=only..#{twin.id}", total: 1, exact: true, sort: :newest, namespace: @shelf.namespace, revision: @shelf.revision + 1)

    assert_equal [ twin.id ], [ memory, @kept ].map { lone.evidence(it).article_id }.uniq
    assert_equal [ twin.id ], found(library(lone), :search_words, "ferns").map(&:article_id).uniq
    assert lone.holds?(footing([ twin.id ], [ memory ]))
    refute lone.holds?(footing(ids(:ferns), [ memory ])) # written about the other one
  end

  # ── kept answers ──

  test "a kept answer is shown when all it rests on is among these" do
    with_models do
      @shelf.within do
        inner = keep("What eats ferns in the shade?", ids(:ferns), [ @kept ])
        outer = keep("What eats hostas in the shade?", ids(:ferns, :hostas), [ @kept, @eaten ])
        ask   = ->(reach) { library(reach).kept("What eats ferns and hostas in the shade?").map(&:id).sort }

        assert_equal [ inner, outer ].sort, ask.(reach(""))
        assert_equal [ inner ], ask.(reach)
        assert_empty ask.(reach("f=facet.room.attic"))
      end
    end
  end

  # The writer is told to do just this: what a chart counts first, then a finding of one document in each bullet
  test "an answer whose opening rests on a chart is not shown or told where other documents were asked about" do
    page = run_of("What do slugs eat in the shade?", text: OPENED_BY_A_CHART, reach: reach(""), leading: "hosta")
    assert_equal ids(:ferns), page.dig(:answer, :article_ids) # which are all within
    assert_match(/hosta/, Crew::Kept.sound(page[:answer]).first[:text])
    with_models { @shelf.within { @office.keep(page) } }

    assert_equal [ page[:kept] ], kept_for(reach(""), page[:question])
    assert_empty kept_for(reach, page[:question])
    assert_equal "Earlier question: #{page[:question]}", earlier(page[:id], reach)
    assert_match(/hosta/, earlier(page[:id], reach("")))
    asked = planner_of(run_of("And at night?", after: page[:id]))
    assert_match(/And at night\?/, asked)
    assert_no_match(/hosta/i, asked)
  end

  test "what a chart counted holds for the same search only, and not for all either" do
    page = run_of("What do slugs eat in the shade?", text: OPENED_BY_A_CHART, leading: "fern")
    with_models { @shelf.within { @office.keep(page) } }

    assert_equal [ page[:kept] ], kept_for(reach, page[:question])
    assert_match(/fern/, earlier(page[:id], reach))
    assert_empty kept_for(reach("f=only..#{ids(:ferns).first}"), page[:question])
    assert_empty kept_for(reach(""), page[:question])
  end

  test "what a chart counted does not hold any more after an import" do
    { "q=shade" => "What do slugs eat in the shade?", "" => "Do slugs eat at night in the shade?" }.each do |query, question| # the same answer would be one memory
      page = run_of(question, text: OPENED_BY_A_CHART, reach: reach(query), leading: "fern")
      with_models { @shelf.within { @office.keep(page) } }
      assert_equal [ page[:kept] ], kept_for(reach(query), page[:question]), query

      add_a_book("Nettles #{query.size} stand in the shade.")
      assert_empty kept_for(reach(query), page[:question]), query
      assert_equal "Earlier question: #{page[:question]}", earlier(page[:id], reach(query)), query
    end
  end

  test "what no chart counted holds after an import, too" do
    page = run_of("What do slugs eat in the shade?", reach: reach("q=shade"))
    with_models { @shelf.within { @office.keep(page) } }
    add_a_book("Nettles stand in the shade.")

    assert_equal [ page[:kept] ], kept_for(reach("q=shade"), page[:question])
    assert_match(/Slugs eat/, earlier(page[:id], reach("q=shade")))
  end

  test "the order of the filters makes no other search" do
    here = reach("f=facet.room.hall&f=name.pest.slug")

    assert here.same?("f=name.pest.slug&f=facet.room.hall&p=2")
    refute here.same?("f=name.pest.slug")
    refute here.same?("f=nonsense")
    assert reach("").same?(nil)
  end

  test "of a kept answer that does not say whether a chart counted, its page says it" do
    page = run_of("What do slugs eat in the shade?", text: OPENED_BY_A_CHART, reach: reach(""), leading: "fern")
    with_models { @shelf.within { @office.keep(page) } }
    forget_note(page[:kept], "charts", "revision", "query", "bound")
    assert_equal [ page[:kept] ], kept_for(reach(""), page[:question])

    add_a_book("Nettles stand in the shade.")
    assert_empty kept_for(reach(""), page[:question])
  end

  test "an answer that somebody forgot does not come back" do
    id = with_models { @shelf.within { keep("What eats ferns in the shade?", ids(:ferns), [ @kept ]) } }
    assert_equal [ id ], kept_for(reach(""), "What eats ferns in the shade?")
    forget = ->(at) { assert_equal 1, HTM.db[:nodes].where(id:).update(deleted_at: at) } # as another process does, of which HTM here hears nothing

    forget.(Time.now)
    assert_empty kept_for(reach(""), "What eats ferns in the shade?")
    forget.(nil)
    assert_equal [ id ], kept_for(reach(""), "What eats ferns in the shade?")
  end

  test "a recall from before an answer was forgotten shows nothing of it" do
    gone  = RobotLab::Durable::Entry.from_node({ "id" => 0, "content" => "What eats ferns?\n\nSlugs do.", "metadata" => {} })
    stale = Object.new.tap { |one| one.define_singleton_method(:recall) { |**| [ gone ] } }
    kept  = Crew::Kept.new(@shelf.answers_namespace).tap { |one| one.define_singleton_method(:adapter) { |&block| block.call(stale) } }

    assert_empty kept.recall("What eats ferns?", reach: reach(""))
  end

  test "answers that do not hold do not use up the places of one that does" do
    good = with_models do
      @shelf.within do
        keep("What eats ferns in the shade?", ids(:ferns), [ @kept ], charts: false).tap do
          8.times { |each| keep("What eats ferns in the shade?", ids(:ferns), [ @kept ], text: "Count #{each}.", charts: true) }
        end
      end
    end

    assert_equal [ good ], kept_for(reach(""), "What eats ferns in the shade?")
  end

  test "a kept answer from before it was noted what it was asked of holds for the whole collection only" do
    with_models do
      @shelf.within do
        id    = keep("What eats ferns in the shade?", ids(:ferns), [ @kept ])
        forget_note(id, "query", "bound", "charts", "revision")
      end
    end

    assert_empty kept_for(reach, "What eats ferns in the shade?")
    assert_equal 1, kept_for(reach(""), "What eats ferns in the shade?").size
  end

  test "a kept question that the planner made of an answer to others is not shown" do
    with_models { @shelf.within { keep("Do slugs that eat hostas eat ferns in the shade?", ids(:ferns), [ @kept ], question: "And ferns?") } }

    assert_empty kept_for(reach, "Do slugs eat ferns in the shade?")
    assert_equal 1, kept_for(reach(""), "Do slugs eat ferns in the shade?").size
  end

  test "what says nothing of where it is from does not hold" do
    refute reach.holds?(footing([], []))
    assert reach("").holds?(footing([], [ 0 ]))
  end

  # ── a whole run ──

  test "a run cites and counts these documents only, and says what it was asked of" do
    page = run_of("What eats plants in the shade?")
    told = page[:evidence].map { it[:article_id] }

    assert_equal "answered", page[:state], page[:message]
    assert_empty told - inside
    assert_empty page.dig(:answer, :article_ids) - inside
    assert_not_empty page[:charts]
    page[:charts].each do |chart|
      assert_empty chart[:article_ids] - inside
      assert_match(/Counted in what was asked about: \d of its 2 articles/, chart[:caption])
    end
    assert_equal [ reach.query, 2, 2 ], page.values_at(:query, :total, :read)
    assert_no_match(/hosta|rose|loam/i, JSON.generate(page.except(:plan, :steps))) # the robots asked for hostas
    assert_equal reach.query, @office.pages.list.first[:query]
  end

  test "a citation of another document is dropped" do
    page = run_of("What eats hostas?", text: "Slugs eat them [#{@eaten}]. Slugs eat ferns [#{@kept}].")

    assert_equal [ @eaten ], page.dig(:answer, :dropped)
    assert_equal ids(:ferns), page.dig(:answer, :article_ids)
  end

  test "a question that follows up is told the answer before it only when that is of these" do
    answer = ->(document, memory) { { blocks: [ { type: "p", claims: [ { text: "Slugs do [#{memory}].", verdict: "supported", cites: [ memory ] } ] } ], article_ids: [ document ], counts: { stated: 1 } } }
    @office.pages.save({ id: "20260101-120000-aaaaaa", question: "What eats them?", asked: "What eats hostas?", state: "answered", answer: answer.(ids(:hostas).first, @eaten) })
    @office.pages.save({ id: "20260101-120000-bbbbbb", question: "What eats ferns?", state: "answered", answer: answer.(ids(:ferns).first, @kept) })

    assert_equal "Earlier question: What eats them?", earlier("20260101-120000-aaaaaa", reach)
    assert_match(/Slugs do/, earlier("20260101-120000-aaaaaa", reach("")))
    assert_match(/Slugs do/, earlier("20260101-120000-bbbbbb", reach))
  end

  # ── by construction ──

  test "what is tied to a memory brings nothing from outside" do
    from, out, near = %i[ferns hostas mosses].map { named(it).node_id }
    { out => 0.9, near => 0.8 }.each { |to, weight| HTM.db[:node_relationships].insert(source_id: from, target_id: to, origin: "embedding_similarity", weight:) }
    walked = lambda do |reach|
      with_models { @shelf.within { reach.recall("Slugs eat ferns.", strategy: :hybrid, limit: 50, sources: %i[vector relationships]) } }.select { it["relationship_weight"].to_f.positive? }.map { it["id"] }
    end

    # All are as close to the question, so each has to be a place where the walk may start
    walk = HTM::LongTermMemory::RelationshipWalk.new(seed_limit: 50, min_similarity: -1, max_neighbors: 5)
    HTM::LongTermMemory::RelationshipWalk.stub(:configured, walk) do
      assert_includes walked.(reach("")), out
      assert_equal [ from, near ].sort, walked.(reach).sort
    end
  end

  test "the collection and its revision go along, whatever the thread is within" do
    told, reach = nil, self.reach
    Htmseek::Memory.stub(:with, ->(*, **given) { (told = given) && [] }) { reach.recall("shade", strategy: :fulltext) }

    assert_equal({ namespace: @shelf.namespace, revision: @shelf.revision }, told)
  end

  test "nothing else in the crew asks the memory" do
    asks = /Memory\.with|HTM\.db|Dataset\.(?:for|part|read)|Evidence\.of\(|\.recall\(|related_entities|Models::/
    lines = Rails.root.glob("lib/htmseek/crew/**/*.rb").flat_map do |file|
      file.readlines.reject { it.match?(/^\s*#/) }.grep(asks).map { [ file.basename.to_s, it.strip ] }
    end

    assert_equal({ "kept.rb" => 3, "library.rb" => 3, "reach.rb" => 4 }, lines.map(&:first).tally, "It goes through Htmseek::Crew::Reach, and answers that were kept through Kept.")
    assert lines.select { it.first == "library.rb" }.all? { it.last.match?(/@reach\.recall|@kept\.recall/) }
  end

  test "a collection is read whole, however large; of a query the first thousand" do
    set  = ->(string, complete) { result(string).tap { |one| one.define_singleton_method(:complete?) { complete } } }
    all  = Object.new
    Htmseek::Dataset.stub(:for, all) do
      assert_same all, Crew::Reach.of(set.("", false)).data
      assert_not_same all, Crew::Reach.of(set.("", true)).data
      assert_not_same all, Crew::Reach.of(set.("q=shade", false)).data
    end
    assert_equal({ query: "q=shade", total: 6, exact: true, read: 6, sort: :best }, Crew::Reach.of(result("q=shade&p=2")).card)
  end

  private
    # leading: a name that the first sentence begins with
    def run_of(question, text: "Slugs eat ferns [#{@kept}].", reach: self.reach, after: nil, leading: nil)
      text = format(text, leading:, kept: @kept) if leading
      Crew.model = ScriptedCrew.model(plan: { question:, searches: [ "slugs eat hostas", "shade" ], names: %w[slug hosta], chart: true }, text:,
                                      catalogue: { look_up: [ { name: "slug" }, { name: "hosta" } ], list_entities: [ { about: "shade", type: "plant" } ] }, chart: { shows: "articles_by_year", about: "" })
      with_models do
        @shelf.within do
          on_one_connection { @office.ask(question, after:) { reach }.tap { |run| run.follow { |_, _| nil } }.page }
        end
      end
    end

    def footing(documents, memories) = Crew::Footing.new(documents:, memories:, query: "", bound: false, charts: false, revision: nil)

    # As it was before that was noted
    def forget_note(id, *fields)
      older = HTM.db[:nodes].where(id:).get(:metadata).to_h.except(*fields)
      HTM.db[:nodes].where(id:).update(metadata: Sequel.pg_jsonb(older))
    end

    # One more document, some time later
    def add_a_book(text)
      key = "book#{Htmseek::Shelf.items.size}"
      Htmseek::Shelf.items[key] = { title: text, text:, room: "hall", date: Date.new(2011, 5, 1) }
      travel(Collection::TELL_EVERY + 1) { read(@main) }
      @shelf.refresh
    end
    def kept_for(reach, question) = with_models { @shelf.within { library(reach).kept(question).map(&:id) } }
    def earlier(id, reach) = Crew::Brief.new(question: "And?", reach:, library: nil, model: nil, parent: reach.told(@office.pages.find(id))).earlier
    # What the planner was told
    def planner_of(_page) = Crew.model.asked[:planner].join("\n")

    def keep(asked, article_ids, memories, question: asked, text: "Slugs do.", charts: false)
      claims = memories.map { { text:, verdict: "supported", cites: [ it ], charts: charts ? [ 1 ] : [] } }
      @office.kept.keep({ id: "p", question:, asked:, answer: { blocks: [ { type: "p", claims: } ], article_ids:, counts: { supported: claims.size, corrected: 0, stated: claims.size, removed: 0 } } })
    end

    # Another document with the same text: it has the same memory
    def remember_twin(key)
      Htmseek::Shelf.items["twin"] = { **Htmseek::Shelf.items[key.to_s], isbn: "isbn-twin" }
      read(@main)
      book("twin", @main)
    end
end
