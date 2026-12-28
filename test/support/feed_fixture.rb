require "json"

# Sources that the articles of the fixture came from (test/fixtures/feeds.json).
# They are invented, and of a kind that the tests have themselves. One article is in two of them, one is paused, and one
# article waits.
module FeedFixture
  FILE = File.expand_path("../fixtures/feeds.json", __dir__)

  # Makes the sources, inside the transaction of the test that asks for them
  #
  # @param collection [Collection] with the fixture in it
  # @return [Array<Source>]
  def self.load!(collection)
    all = JSON.parse(File.read(FILE)).map { source(it, collection) }
    waiting = Document.create(collection_id: collection.id, kind: "catalogue", key: "99999999", title: "An article that waits")
    Version.receive(waiting, "Nobody has read it yet.")
    Listing.note(all.first.id, { waiting.id => nil })
    all
  end

  # @param row [Hash] of the file
  # @return [Source]
  def self.source(row, collection)
    pmids  = row["pmids"]
    made   = Source.create(collection_id: collection.id, kind: "catalogue", name: row["name"], every_hours: row["interval_hours"], paused: row["paused"],
                           where: row["token"].tr("-", "_"))
    Listing.note(made.id, collection.documents_dataset.where(key: pmids).select_map(:id).to_h { [ it, nil ] })
    made.add_reading(state: "finished", found: pmids.size, added: pmids.size, finished_at: MemoryFixture::NOW - 3540)
    made
  end
end
