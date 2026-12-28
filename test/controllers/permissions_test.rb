require "test_helper"
require "support/shelves"

# Who may do what with the collections, their sources and the plugins, in one table
class PermissionsTest < ActionDispatch::IntegrationTest
  include Shelves

  # action => [verb, address, the least one must be, what is sent]
  SOURCE = { source: { kind: "shelf", name: "Attic", where: "attic", every_minutes: 1440, limit: 5 } }.freeze

  # In this order: what removes the source comes last
  ACTIONS = {
    "see the collections"      => [ :get,    ->(t) { t.collections_path },                        :visitor ],
    "see a new collection"     => [ :get,    ->(t) { t.new_collection_path },                     :administrator ],
    "make a collection"        => [ :post,   ->(t) { t.collections_path },                        :administrator, { collection: { name: "Other", domain: "general", public: "false" } } ],
    "see a collection's form"  => [ :get,    ->(t) { t.edit_collection_path(t.mine) },            :administrator ],
    "change a collection"      => [ :patch,  ->(t) { t.change_collection_path(t.mine) },          :administrator, { collection: { name: "Mine" } } ],
    "see the sources"          => [ :get,    ->(t) { t.collection_sources_path(t.mine) },         :user ],
    "see a source"             => [ :get,    ->(t) { t.of_source },                               :user ],
    "read a source now"        => [ :post,   ->(t) { "#{t.of_source}/readings" },                 :user ],
    "read again what was not taken" => [ :delete, ->(t) { "#{t.of_source}/refusals" },           :user ],
    "pause a source"           => [ :post,   ->(t) { "#{t.of_source}/pause" },                    :user ],
    "let a source go on"       => [ :delete, ->(t) { "#{t.of_source}/pause" },                    :user ],
    "try failures again"       => [ :post,   ->(t) { "#{t.of_source}/retry" },                    :user ],
    "see the form of a source" => [ :get,    ->(t) { t.new_collection_source_path(t.mine) },      :administrator ],
    "attach a source"          => [ :post,   ->(t) { t.collection_sources_path(t.mine) },         :administrator, SOURCE ],
    "see a source's form"      => [ :get,    ->(t) { "#{t.of_source}/edit" },                     :administrator ],
    "set a source's policies"  => [ :patch,  ->(t) { t.of_source },                               :administrator, { source: { name: "Shelf main" } } ],
    "take documents for gone"  => [ :post,   ->(t) { "#{t.of_source}/loss" },                     :administrator ],
    "keep the missing ones"    => [ :delete, ->(t) { "#{t.of_source}/loss" },                     :administrator ],
    "ask an enricher again"    => [ :patch,  ->(t) { t.collection_enricher_path(t.mine, "watering") }, :administrator ],
    "see the plugins"          => [ :get,    ->(t) { t.plugins_path },                            :user ],
    "remove a source"          => [ :delete, ->(t) { t.of_source },                               :administrator ]
  }.freeze

  RANKS = %i[visitor user administrator].freeze

  setup do
    @collection = make_collection("Mine", domain: "garden")
    @source = attach_shelf
  end

  def mine = @collection
  def of_source = collection_source_path(@collection, @source)

  def become(who)
    return if who == :visitor

    User.create!(email_address: "#{who}@example.org", password: "long enough", admin: who == :administrator)
    post session_path, params: { email_address: "#{who}@example.org", password: "long enough" }
  end

  # @return [Symbol, Integer] :allowed when it was done or led on, :login, :forbidden, else the status
  def try(verb, address, sent)
    process verb, address.call(self), params: sent
    return :forbidden if response.status == 403
    return :login if response.location.to_s.end_with?(new_session_path)

    response.successful? || response.redirect? ? :allowed : response.status
  end

  RANKS.each do |who|
    test "what a #{who} may do" do
      become(who)
      ACTIONS.each do |what, (verb, address, least, sent)|
        expected = RANKS.index(who) >= RANKS.index(least) ? :allowed : { visitor: :login }.fetch(who, :forbidden)

        assert_equal expected, try(verb, address, sent), "#{who}: #{what}"
      end
    end
  end

  test "of a private collection a visitor learns nothing, not even that it is there" do
    mine.update(public: false)

    assert_equal 404, try(:patch, ->(t) { t.collection_enricher_path(t.mine, "watering") }, nil)
    assert_equal 404, try(:get, ->(t) { t.collection_sources_path(t.mine) }, nil)
    assert_equal :login, try(:get, ->(t) { t.edit_collection_path(t.mine) }, nil)
  end
end
