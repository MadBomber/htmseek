# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Hits
      # What is shown of each document's text: the place that the words found, or its beginning
      class Passages
        LENGTH = 320 # characters of a beginning
        OPEN   = "\u{E000}" # around what was found. No text has these: they are for private use
        CLOSE  = "\u{E001}"
        CUT    = "…"

        # The words are matched as HTM does it. The title stands above the passage, so it is not looked at.
        SQL = <<~SQL
          SELECT body.id, ts_headline('english', body.text, plainto_tsquery('english', :words), :options) AS found,
            left(body.text, 40) AS beginning, right(body.text, 40) AS ending
          FROM (
            SELECT node.id, btrim(CASE WHEN starts_with(node.content, document.title || chr(10))
                                  THEN substr(node.content, length(document.title) + 2) ELSE node.content END, E' \\n\\r\\t') AS text
            FROM nodes node
            JOIN htmseek_pieces piece ON piece.node_id = node.id
            JOIN htmseek_versions version ON version.id = piece.version_id AND version.current
            JOIN htmseek_documents document ON document.id = version.document_id
            WHERE node.id IN :nodes
          ) body
        SQL

        # @param matching [Matching]
        # @param asking [Asking]
        # @param pieces [Hash{Integer => Array<Integer>}] the memories of each document, in order
        def initialize(matching, asking, pieces)
          @matching = matching
          @asking   = asking
          @pieces   = pieces
        end

        # @param id [Integer] of a document
        # @return [Array(Array, Integer)] the passage, see Hit, and which piece it is from
        def of(id)
          node = chosen.fetch(id)
          [ texts.fetch(node, []), @pieces.fetch(id).index(node) + 1 ]
        end

        # @param text [String] with marks around what was found
        # @return [Array<Array(String, Boolean)>]
        def self.parts(text)
          text.split(/#{OPEN}(.*?)#{CLOSE}/mo).each_with_index.map { |part, at| [ part, at.odd? ] }.reject { |part, _| part.empty? }
        end

        # @param parts [Array<Array(String, Boolean)>] a passage of a text that is written in Markdown
        # @return [Array<Array(String, Boolean)>] the same without its signs: what was found is still found
        def self.unsigned(parts)
          parts(Markdown.plain(parts.map { |text, found| found ? "#{OPEN}#{text}#{CLOSE}" : text }.join))
        end

        # @param row [Hash] of the query above
        # @return [String] with a sign where the text goes on
        def self.framed(row)
          found, beginning, ending = row.values_at(:found, :beginning, :ending)
          plain = found.delete(OPEN + CLOSE).strip
          "#{CUT unless plain.start_with?(beginning) || beginning.start_with?(plain)}#{found}#{CUT unless plain.end_with?(ending) || ending.end_with?(plain)}"
        end

        # @param text [String]
        # @return [String] its beginning, to the end of a word
        def self.beginning(text)
          return text if text.size <= LENGTH

          "#{text[0, LENGTH].sub(/\s+\S*\z/, "")}#{CUT}"
        end

        private

        # HTM says which piece matches best, where there is a choice
        #
        # @return [Hash{Integer => Integer}] document => memory
        def chosen
          @chosen ||= begin
            cut  = @pieces.select { |_, nodes| nodes.size > 1 }
            best = words && cut.any? ? @asking.best_pieces(@matching, cut.keys) : []
            @pieces.transform_values { |nodes| (best & nodes).first || nodes.first }
          end
        end

        def words = @matching.query.words

        # @return [Hash{Integer => Array}] memory => its passage
        def texts = @texts ||= words ? found : beginnings

        def found
          kind = self.class
          rows = HTM.db.fetch(SQL, words:, nodes: chosen.values.uniq, options: "StartSel=#{OPEN},StopSel=#{CLOSE},MaxWords=50,MinWords=30")
          rows.to_h { |row| [ row[:id], kind.parts(kind.framed(row)) ] }
        end

        def beginnings
          rows = HTM.db[:htmseek_versions].join(:htmseek_documents, id: :document_id).where(document_id: chosen.keys, current: true)
          text = Sequel.function(:left, :text, Sequel.function(:length, :title) + (2 * LENGTH)).as(:text)
          rows.select(:document_id, :title, text).to_h do |row|
            text = Described::Row.below(*row.values_at(:title, :text))
            [ chosen.fetch(row[:document_id]), [ [ self.class.beginning(text), false ] ].reject { |part, _| part.empty? } ]
          end
        end
      end
    end
  end
end
