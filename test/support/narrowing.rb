require_relative "shelves"

# Two collections to search in. Nothing here needs a model: names are written into
# HTM's tables, and every embedding is the same until a test says otherwise.
#
#   @shelf  twelve books from two sources, public, about gardens
#   @attic  private, with some of the same titles and words
#
# In @shelf: rooms hall 5, attic 4, cellar 2, none 1; "shade" is in 6 texts. The sizes
# are written down in result_set_test.rb.
module Narrowing
  extend ActiveSupport::Concern
  include Shelves

  # key => room, year, keywords, people, bed, names, text. A year makes the date; nil: it has none
  BOOKS = {
    ferns:   [ "hall",   1998, %w[shade damp], %w[Ann Bo], "N", { "fern" => "plant", "slug" => "pest" },  "Ferns like deep shade. A slug eats them at night." ],
    hostas:  [ "hall",   2001, %w[shade],      %w[Ann],    "N", { "hosta" => "plant", "slug" => "pest" }, "Hostas grow in shade, and a slug finds every one." ],
    mosses:  [ "hall",   2001, %w[damp],       %w[Bo],     "S", { "moss" => "plant" },                    "Moss covers stones where shade stays damp." ],
    lilies:  [ "hall",   2005, %w[sun],        %w[Cy],     "S", { "lily" => "plant" },                    "Lilies turn to the light." ],
    roses:   [ "hall",   2005, %w[sun prune],  %w[Ann Cy], nil, { "rose" => "plant", "aphid" => "pest" }, "Roses are pruned in March. An aphid sits on the buds." ],
    ivies:   [ "attic",  1998, %w[shade],      %w[Bo],     "E", { "ivy" => "plant" },                     "Ivy climbs a wall in the shade." ],
    clover:  [ "attic",  2001, %w[lawn],       %w[Cy],     nil, { "clover" => "plant" },                  "Clover feeds the lawn." ],
    thyme:   [ "attic",  2005, %w[sun herb],   %w[Ann],    "S", { "thyme" => "plant" },                   "Thyme wants sun and poor ground." ],
    mint:    [ "attic",  2005, %w[damp herb],  %w[Bo Cy],  "E", { "mint" => "plant", "loam" => "soil" },  "Mint spreads in loam, also in half shade." ],
    leeks:   [ "cellar", 1998, %w[winter],     %w[Ann],    nil, { "leek" => "plant", "loam" => "soil" },  "Leeks stand in loam until the frost." ],
    beets:   [ "cellar", 2001, %w[winter],     %w[Bo],     nil, { "beet" => "plant" },                    "Beets are kept in sand." ],
    notes:   [ nil,      nil,  [],             [],         nil, {},                                       "Loose notes on shade and tools." ]
  }.freeze

  BEDS = { "N" => [ "North bed", "beds:north" ], "S" => [ "South bed", "beds:south" ], "E" => [ "East corner", "beds:north:east" ] }.freeze

  # @return [void]
  def fill_shelves
    make_beds
    @shelf = make_collection("Garden shelf", domain: "garden")
    @main, @other = attach_shelf(collection: @shelf), attach_shelf(collection: @shelf, where: "other")
    BOOKS.each { |key, book| shelve(key, book, where: key.in?(%i[leeks beets notes]) ? "other" : "main") }
    [ @main, @other ].each { read(it) }
    list_in_both(:ferns)
    BOOKS.each { |key, book| name_in(key, book[5]) }
    @shelf.refresh
  end

  # The same titles and words in a private collection
  def fill_attic
    @attic = make_collection("Attic", domain: "garden", public: false)
    source = attach_shelf(collection: @attic, where: "attic")
    BOOKS.first(4).each { |key, book| shelve(key, book, where: "attic") }
    read(source)
    @attic.refresh
  end

  # A book of several pieces: "shade" is in all of them, "orchid" in the last one, and "fern" is named in the third
  #
  # @return [Document]
  def shelve_long(key = :almanac)
    part = ->(number) { "## Part #{number}\n\n#{Array.new(60) { "Line #{number}.#{it} says that shade is worth having in a garden." }.join(" ")}" }
    Htmseek::Shelf.items["#{key}"] = { title: "#{key}".capitalize, text: [ *(1..12).map(&part), "## Last\n\nThe orchid blooms in shade." ].join("\n\n"), room: "hall", date: Date.new(2010, 5, 1) }
    read(@main)
    book(key.to_s, @main).tap { |long| mention(long.node_ids[2], "fern" => "plant") }
  end

  # Many books of several pieces, each piece with the same word: none may take the place of another
  #
  # @return [Collection] public, with nothing else in it
  def fill_long_shelf(books: 120)
    Htmseek::Settings.set("core", "whole_up_to", 1000, by: "me@example.org")
    make_collection("Long shelf", domain: "garden").tap do |collection|
      source = attach_shelf(collection:, where: "long", limit: 50)
      books.times do |number|
        text = Array.new(4) { |part| "## Part #{part}\n\n#{"Volume #{number}, part #{part}, is about compost and what it is good for. " * 14}" }.join("\n\n")
        Htmseek::Shelf.items("long")["volume-#{number}"] = { title: "Volume #{number}", text:, date: Date.new(1900 + number, 1, 1) }
      end
      books.ceildiv(50).times { read(source) }
    end
  end

  # @param keys [Array<Symbol>]
  # @return [Array<Integer>] what the views know them by, in that order
  def ids(*keys) = keys.map { titled[it.to_s.capitalize] }

  # @return [Array<String>] titles in small letters, in the order of the ids
  def keys(ids) = ids.map { titled.key(it).downcase.to_sym }

  # @param string [String] as in the address
  # @return [Htmseek::ResultSet]
  def result(string = "", collection = @shelf) = Htmseek::ResultSet.new(Htmseek::Query.read(string), collection)

  # Writes that a memory names something
  def mention(node_id, names)
    @shelf.within do
      names.each do |name, type|
        entity = HTM::Models::Entity.first(name:, entity_type: type) || HTM::Models::Entity.create(name:, entity_type: type)
        HTM.db[:node_entities].insert(node_id:, entity_id: entity.id, surface_text: name)
      end
    end
  end

  # Gives a book's first memory a place of its own among the meanings
  #
  # @param numbers [Hash{Integer => Float}] dimension => value
  def mean(key, numbers) = HTM.db[:nodes].where(id: named(key).node_id).update(embedding: "{#{numbers.map { it.join(":") }.join(",")}}/2000")

  def named(key) = Document.first(id: ids(key).first)

  # Lets a book of the main shelf lead to others
  #
  # @param to [Hash{Symbol => String, nil}] key => kind of the link
  def lead(key, **to)
    Htmseek::Shelf.items("main")[key.to_s][:links] = to.map { |other, kind| Htmseek::Link.new(to: other.to_s, kind:) }
    read(@main)
    @shelf.refresh
  end

  private
    def titled = @titled ||= Hash.new.tap { |known| known.default_proc = ->(all, title) { all[title] = Document.where(collection_id: @shelf.id, title:).get(:id) } }

    def shelve(key, book, where:)
      room, year, keywords, people, bed, _, text = book
      terms = bed ? [ Htmseek::Term.new(vocabulary: "beds", code: bed, name: BEDS[bed].first) ] : []
      Htmseek::Shelf.items(where)[key.to_s] = { title: key.to_s.capitalize, text:, room:, year:, keywords:, terms:, isbn: "isbn-#{key}",
                                              people: people.map { Htmseek::Person.new(name: it) }, date: (Date.new(year, 4, 1) if year) }.compact
    end

    def make_beds
      BEDS.each { |code, (label, path)| HTM::Models::VocabularyTerm.create(vocabulary: "beds", external_id: code, label:, path:, names: Sequel.pg_array([ label.downcase ], :text)) }
    end

    # Each shelf has books of its own. This one is on both
    def list_in_both(key)
      id = named(key).id
      Listing.note(@other.id, { id => nil })
      Htmseek::Memory::Store.new(@shelf).annotate([ id ])
    end

    def name_in(key, names) = mention(named(key).node_id, names)
end
