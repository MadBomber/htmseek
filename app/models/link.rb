# That a document leads to another. Of the other end only the key is kept, as the source gave it: the
# document may come with a later reading, or go and come back. So it is looked up whenever links are read.
#
# Both ends are of one collection and one kind of source, and of one source where keys mean something
# in it only (key_scope: :source). Both are in the memory: one that waits or was forgotten is no end.
class Link < HtmseekRecord
  LONGEST = 2000 # bytes; no document can have a longer key, as the index has no place for it
  KIND    = 50   # characters
  MOST    = 10_000 # links that are read among some documents

  # The other end of a link. id: of the document; kind: of the link, such as "embed", or nil
  End = Data.define(:id, :title, :kind)

  # A link with both ends, from: and to: being numbers of documents
  Between = Data.define(:from, :to, :kind)

  # Links among some documents. left_out: how many more there are than links has
  Among = Data.define(:links, :left_out)

  many_to_one :document

  class << self
    # Writes down what a document leads to now, in place of what it led to before
    #
    # @param document [Document]
    # @return [void]
    def note(document)
      document_id = document.id
      own  = where(document_id:)
      rows = rows(document)
      return if own.order(:id).select_map(%i[to_key kind]) == rows

      own.delete
      dataset.import(%i[document_id to_key kind], rows.map { [ document_id, *it ] })
    end

    # @param document [Document]
    # @param limit [Integer]
    # @return [Array<End>] what it leads to, in its own order
    def from(document, limit:) = ends(whole.where(Sequel[:from][:id] => document.id).order(Sequel[:link][:id]), :to, limit)

    # @param document [Document]
    # @param limit [Integer]
    # @return [Array<End>] what leads to it, by title
    def to(document, limit:) = ends(whole.where(Sequel[:to][:id] => document.id).order(Sequel[:from][:title], Sequel[:link][:id]), :from, limit)

    # @param document [Document]
    # @return [Integer] all that .from would give without a limit
    def count_from(document) = whole.where(Sequel[:from][:id] => document.id).count
    def count_to(document)   = whole.where(Sequel[:to][:id] => document.id).count

    # @param ids [Array<Integer>] documents
    # @param limit [Integer] of the links, those written down first. They are counted only when there may be more
    # @return [Among] the links that begin and end among them, each a Between
    def among(ids, limit: MOST)
      from, to = %i[from to].map { Sequel[it][:id] }
      link     = Sequel[:link]
      links    = inside(ids).order(link[:id]).limit(limit).select_map([ from.as(:from), to.as(:to), link[:kind] ]).map { Between.new(*it) }
      found    = links.size
      Among.new(links:, left_out: found < limit ? 0 : count_among(ids) - found)
    end

    # @param ids [Array<Integer>] documents
    # @return [Integer] all that .among would give without a limit
    def count_among(ids) = inside(ids).count

    private
      # @return [Sequel::Dataset]
      def inside(ids) = whole.where(Sequel[:from][:id] => ids, Sequel[:to][:id] => ids)

      # @return [Array<Array(String, String)>] key and kind of each, once
      def rows(document)
        links = document.links.map { [ it["to"].to_s, it["kind"].to_s.first(KIND).presence ] }.uniq
        links.reject { |key, _| key.empty? || key == document.key || key.bytesize > LONGEST }
      end

      # @return [Sequel::Dataset] every link that has both ends, with the documents from and to
      def whole
        from, to, link = %i[from to link].map { Sequel[it] }
        there = Document.live.stored.naked
        scope = ->(table) { Sequel.function(:coalesce, table[:scope_source_id], 0) }
        same  = { to[:collection_id] => from[:collection_id], to[:kind] => from[:kind], scope[to] => scope[from], to[:key] => link[:to_key] }
        naked.from_self(alias: :link).join(there.as(:from), id: link[:document_id]).join(there.as(:to), Sequel.&(*same.map { |one, other| { one => other } }))
      end

      def ends(links, side, limit)
        other = Sequel[side]
        links.limit(limit).select_map([ other[:id], other[:title], Sequel[:link][:kind] ]).map { End.new(*it) }
      end
  end
end
