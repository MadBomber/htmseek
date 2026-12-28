require "test_helper"

# What a finder is asked, and what is made of its answers
class DrawingFindersTest < ActiveSupport::TestCase
  Place = Struct.new(:facets, :collection)

  test "spellings that find the same are one, which says what else it is" do
    of = finders({ "Lee" => [ 1, 2 ], "Lee A" => [ 1, 2 ], "Cy" => [ 1, 2 ] })

    made = of.of([ author("Lee", [ 1 ]), author("Lee A", [ 2 ]), author("Cy", [ 1, 2 ]) ])

    assert_equal [ [ "Cy", [ 1, 2 ], [] ], [ "Lee", [ 1, 2 ], [ "facet.authors.Lee A" ] ] ], made.map { [ it[:text], it[:documents], it[:also] ] }.sort
  end

  test "no more than so many values are looked up, those on two documents first and then what they may be one with" do
    found = { "Ann" => [ 1, 2, 3 ], "Zed" => [ 1, 2, 3 ] }
    single = %w[Bo Cy Di].map { author(it, [ 9 ]) }

    made = finders(found, calls: 2, drawn: [ 1, 2, 3, 9 ]).of([ *single, author("Zed", [ 3 ]), author("Ann", [ 1, 2 ]) ])

    assert_equal [ "Ann", "Zed" ], @looked
    assert_equal [ [ "Ann", [ 1, 2, 3 ] ] ], made.map { it.values_at(:text, :documents) }
  end

  test "those on two documents that there are no calls for are told as not asked about" do
    of = finders({ "Ann" => [ 1, 2 ] }, calls: 1)

    made = of.of([ author("Bo", [ 1, 2 ]), author("Cy", [ 1, 2 ]), author("Di", [ 1 ]), author("Ann", [ 1, 2 ]) ])

    assert_equal [ [ "Ann", nil ], [ "Bo", true ], [ "Cy", true ] ], made.map { it.values_at(:text, :unasked) }
  end

  test "a value that finds more than a search lists is left out" do
    of = finders({ "Lee" => (1..(Htmseek::ResultSet::KEPT + 1)).to_a })

    assert_empty of.of([ author("Lee", [ 1, 2 ]) ])
  end

  test "what is stored is left as it is" do
    stored = { kind: :name, group: "plant", text: "fern", filter: "name.plant.fern", documents: [ 1, 2 ] }

    assert_equal [ stored ], finders({}).of([ stored ])
  end

  private
    def finders(found, calls: Htmseek::Drawing::Finders::CALLS, drawn: [ 1, 2 ])
      @looked = []
      ids = ->(_, value, limit) { @looked << value and found[value]&.first(limit) }
      facet = Htmseek::Facet.new(key: "authors", label: "Authors", type: :list, ids:)
      Htmseek::Drawing::Finders.new(Place.new([ facet ], nil), drawn, calls:)
    end

    def author(name, documents)
      { kind: :facet, group: "authors", text: name, filter: Htmseek::Query::Filter.new(kind: :facet, key: "authors", value: name).to_s, documents: }
    end
end
