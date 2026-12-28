require "test_helper"
require "support/shelves"

# Who may do what with the collections, their sources and the plugins, in one table
class PermissionsTest < ActionDispatch::IntegrationTest
  include Shelves

  # action => [verb, address, the least one must be]
  ACTIONS = {
    "see the collections"      => [ :get,    ->(t) { t.collections_path },                        :visitor ],
    "see a new collection"     => [ :get,    ->(t) { t.new_collection_path },                     :administrator ],
    "make a collection"        => [ :post,   ->(t) { t.collections_path },                        :administrator ],
    "see a collection's form"  => [ :get,    ->(t) { t.edit_collection_path(t.mine) },            :administrator ],
    "change a collection"      => [ :patch,  ->(t) { t.change_collection_path(t.mine) },          :administrator ],
    "see the sources"          => [ :get,    ->(t) { t.collection_sources_path(t.mine) },         :user ],
    "see a source"             => [ :get,    ->(t) { t.of_source },                               :user ],
    "read a source now"        => [ :post,   ->(t) { "#{t.of_source}/readings" },                 :user ],
    "pause a source"           => [ :post,   ->(t) { "#{t.of_source}/pause" },                    :user ],
    "let a source go on"       => [ :delete, ->(t) { "#{t.of_source}/pause" },                    :user ],
    "try failures again"       => [ :post,   ->(t) { "#{t.of_source}/retry" },                    :user ],
    "see the form of a source" => [ :get,    ->(t) { t.new_collection_source_path(t.mine) },      :administrator ],
    "attach a source"          => [ :post,   ->(t) { t.collection_sources_path(t.mine) },         :administrator ],
    "see a source's form"      => [ :get,    ->(t) { "#{t.of_source}/edit" },                     :administrator ],
    "set a source's policies"  => [ :patch,  ->(t) { t.of_source },                               :administrator ],
    "take documents for gone"  => [ :post,   ->(t) { "#{t.of_source}/loss" },                     :administrator ],
    "keep the missing ones"    => [ :delete, ->(t) { "#{t.of_source}/loss" },                     :administrator ],
    "remove a source"          => [ :delete, ->(t) { t.of_source },                               :administrator ],
    "ask an enricher again"    => [ :patch,  ->(t) { t.collection_enricher_path(t.mine, "watering") }, :administrator ],
    "see the plugins"          => [ :get,    ->(t) { t.plugins_path },                            :user ]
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

  # @return [Symbol] :allowed, :login or :forbidden
  def try(verb, address)
    process verb, address.call(self)
    return :forbidden if response.status == 403

    response.location.to_s.end_with?(new_session_path) ? :login : :allowed
  end

  RANKS.each do |who|
    test "what a #{who} may do" do
      become(who)
      ACTIONS.each do |what, (verb, address, least)|
        expected = RANKS.index(who) >= RANKS.index(least) ? :allowed : { visitor: :login }.fetch(who, :forbidden)
        # removing is last for those who may, so that the others find the source
        next if what == "remove a source" && expected == :allowed

        assert_equal expected, try(verb, address), "#{who}: #{what}"
      end
    end
  end
end
