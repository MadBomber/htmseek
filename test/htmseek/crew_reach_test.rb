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
    lone   = Crew::Reach.new(data:, query: "f=only..#{twin.id}", total: 1)

    assert_equal [ twin.id ], [ memory, @kept ].map { lone.evidence(it).article_id }.uniq
    assert_equal [ twin.id ], found(library(lone), :search_words, "ferns").map(&:article_id).uniq
    assert lone.holds?([ twin.id ], [ memory ])
    refute lone.holds?(ids(:ferns), [ memory ]) # written about the other one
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

  test "what says nothing of where it is from does not hold" do
    refute reach.holds?([], [])
    assert reach("").holds?([], [ 0 ])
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
    @office.pages.save({ id: "20260101-120000-aaaaaa", question: "What eats hostas?", state: "answered", answer: answer.(ids(:hostas).first, @eaten) })
    @office.pages.save({ id: "20260101-120000-bbbbbb", question: "What eats ferns?", state: "answered", answer: answer.(ids(:ferns).first, @kept) })
    earlier = ->(id, reach) { Crew::Brief.new(question: "And?", reach:, library: nil, model: nil, parent: @office.send(:parent, id, reach)).earlier }

    assert_equal "Earlier question: What eats hostas?", earlier.("20260101-120000-aaaaaa", reach)
    assert_match(/Slugs do/, earlier.("20260101-120000-aaaaaa", reach("")))
    assert_match(/Slugs do/, earlier.("20260101-120000-bbbbbb", reach))
  end

  # ── by construction ──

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
    assert_equal [ "q=shade", 6 ], Crew::Reach.of(result("q=shade&p=2")).card.values_at(:query, :total)
  end

  private
    def run_of(question, text: "Slugs eat ferns [#{@kept}].")
      Crew.model = ScriptedCrew.model(plan: { question:, searches: [ "slugs eat hostas", "shade" ], names: %w[slug hosta], chart: true }, text:,
                                      catalogue: { look_up: [ { name: "slug" }, { name: "hosta" } ], list_entities: [ { about: "shade", type: "plant" } ] }, chart: { shows: "articles_by_year", about: "" })
      with_models do
        @shelf.within do
          on_one_connection { @office.ask(question) { reach }.tap { |run| run.follow { |_, _| nil } }.page }
        end
      end
    end

    def keep(question, article_ids, memories)
      claims = memories.map { { text: "Slugs do.", verdict: "supported", cites: [ it ] } }
      @office.kept.keep({ id: "p", asked: question, answer: { blocks: [ { type: "p", claims: } ], article_ids:, counts: { supported: claims.size, corrected: 0, stated: claims.size, removed: 0 } } })
    end

    # Another document with the same text: it has the same memory
    def remember_twin(key)
      Htmseek::Shelf.items["twin"] = { **Htmseek::Shelf.items[key.to_s], isbn: "isbn-twin" }
      read(@main)
      book("twin", @main)
    end
end
