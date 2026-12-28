require "test_helper"

class CollectionTest < ActiveSupport::TestCase
  test "a new one has a place of its own, is private, and is read as its domain says" do
    garden = Collection.start(name: " Garden notes ", domain: "garden")

    assert_equal [ "Garden notes", "garden-notes", "htmseek/garden-notes", "htmseek/garden-notes/answers", false, 0 ],
                 garden.refresh.values.values_at(:name, :slug, :namespace, :answers_namespace, :public, :revision)
    assert_equal %w[plant pest soil], garden.within { HTM::Domain.active.type_names }
    assert_equal %w[plant pest soil], garden.answers { HTM::Domain.active.type_names }
  end

  test "names that look the same in an address get different ones, and one without letters gets one" do
    assert_equal %w[a-b a-b-2 a-b-3], [ "A b", "A-B", "a.b" ].map { make_collection(it).slug }
    assert_equal "collection", make_collection("研究").slug
  end

  test "what is wrong is said in sentences" do
    make_collection("Garden")
    [ [ { name: " " }, "Name is not present" ], [ { name: "gARDEN" }, "Name is already taken" ], [ { name: "x" * 81 }, "Name is longer than 80 characters" ],
      [ { name: "Sea", domain: "sea" }, "Domain is not installed" ] ].each do |given, said|
      one = Collection.new(domain: "general", **given)

      refute_predicate one, :valid?
      assert_equal [ said ], one.errors.full_messages
    end
  end

  test "a private one is as good as missing to a visitor" do
    open, closed = make_collection("Open"), make_collection("Closed", public: false)

    assert_equal [ open, nil, nil ], [ open.slug, closed.slug, "missing" ].map { Collection.visible(it, nil) }
    assert_equal closed, Collection.visible(closed.slug, User.new)
  end

  test "every change raises the revision, also when two have the same record" do
    one   = make_collection
    other = Collection[one.id]

    assert_equal [ 1, 2, 3 ], [ one.changed!, other.changed!, one.changed! ]
    assert_equal 3, one.revision
  end

  test "within and answers are where HTM reads and writes, and HTM is as before after them" do
    one = make_collection("Sea")

    assert_equal [ "htmseek/sea", "htmseek/sea/answers", Htmseek::NOWHERE ], [ one.within { HTM::Namespace.home }, one.answers { HTM::Namespace.home }, HTM::Namespace.home ]
    assert_equal "htmseek/sea", one.memory("Tester").namespace
  end
end
