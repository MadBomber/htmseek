# frozen_string_literal: true

require "digest"

module Htmseek
  module Memory
    # The memories of a namespace that no document holds, for Core::Memories and for what Health tells of them.
    # Propositions are left out, as they belong to what they were taken from, and so is what a robot concluded:
    # as a document it would be cited like something that was told or read. Nothing here writes.
    class Originals
      FILE   = "file"   # a key is "file:3", of HTM's list of files,
      SINGLE = "memory" # or "memory:41"
      NODE   = Sequel[:nodes][:id] # HTM loads its models later

      # A memory, or the pieces of one file in their order
      #
      # nodes - Array of HTM::Models::Node, never empty
      # file  - HTM::Models::FileSource, or nil
      Found = Data.define(:nodes, :file) do
        # @return [String]
        def title = file ? (file.title.to_s.strip.presence || File.basename(file.file_path)) : Originals.title(text)

        # @return [String]
        def text = Originals.joined(nodes)

        # @return [Date, nil] when it happened; of what does not say that, when it was written down
        def date = nodes.first.occurred_at&.to_date

        # @return [Array<Integer>]
        def ids = nodes.map(&:id)
      end

      TOLD   = HTM::Epistemics::DIRECT # how HTM came to know what is taken: it was told or read, and not concluded

      class << self
        LONGEST = 80 # characters of a title

        # @param text [String]
        # @return [String] its first line without the signs of a heading, cut after a word when it is long. No sign
        #   says so: the title is then how the text begins, and is not put before it again (Draft#whole)
        def title(text)
          line = text.each_line.map { it.sub(/\A\s*\#{1,6}\s+/, "").strip }.find(&:present?).to_s
          line.size <= LONGEST ? line : line[0, LONGEST + 1].sub(/\s+\S*\z/, "")[0, LONGEST]
        end

        # HTM notes where in the file each piece begins. One may begin with the end of the one before
        #
        # @param nodes [Array<#content, #metadata>]
        # @return [String]
        def joined(nodes)
          nodes.each_cons(2).reduce(nodes.first.content.dup) { |text, (before, node)| text << following(before, node) }
        end

        # @return [String] what comes after the piece before
        def following(before, node)
          start, from = [ before, node ].map { it.metadata.to_h["cursor"] }
          text  = node.content
          blank = from - (start + before.content.size) if start && from
          return "\n\n#{text}" if blank.nil? || blank > 1

          blank.positive? ? "\n#{text}" : text[-blank..].to_s
        end

        # @param namespace [String]
        # @return [Boolean] whether anything to take was ever written there, as all may be forgotten now
        def any?(namespace)
          HTM.with_namespace(namespace) { told(HTM::Models::Node.with_deleted).where(namespace:).any? }
        end

        # @return [Array<String>] where there are some, without what is HTMseek's alone
        def namespaces
          own = ::Collection.select_map(:answers_namespace)
          HTM::Namespace.reading(HTM::Namespace::ALL) { loose.distinct.select_map(:namespace) }.reject { own.include?(it) || it.start_with?("htmseek/") }.sort
        end

        # Asked within a namespace
        #
        # @return [Sequel::Dataset] of HTM::Models::Node
        def loose = told(HTM::Models::Node.dataset).exclude(NODE => ::Piece.select(:node_id))

        # @param nodes [Sequel::Dataset] of HTM::Models::Node
        # @return [Sequel::Dataset] without conclusions, and without propositions
        def told(nodes) = nodes.with_status(*TOLD).not_extracted_propositions
      end

      # @param namespace [String]
      def initialize(namespace) = @namespace = namespace

      # @return [Hash{String => String}] key => what differs when the document may
      def stamps
        HTM.with_namespace(@namespace) do
          titles = HTM::Models::FileSource.as_hash(:id).transform_values(&:title)
          rows   = ordered.select_map([ NODE, :source_id, :content_hash, :occurred_at ])
          rows.group_by { |id, file, *| file ? "#{FILE}:#{file}" : "#{SINGLE}:#{id}" }.transform_values do |pieces|
            Digest::SHA256.hexdigest([ titles[pieces.first[1]], *pieces.flat_map { |_, _, hash, at| [ hash, at&.to_date ] } ].join("\n"))
          end
        end
      end

      # @param key [String] of stamps
      # @return [Found, nil] nil when nothing of it is there
      def of(key)
        kind, id = key.split(":")
        HTM.with_namespace(@namespace) do
          nodes = ordered.where(kind == FILE ? { source_id: id.to_i } : { NODE => id.to_i, source_id: nil }).all
          Found.new(nodes:, file: (HTM::Models::FileSource.first(id: id.to_i) if kind == FILE)) if nodes.any?
        end
      end

      private

      def ordered = self.class.loose.order(:source_id, :chunk_position, NODE)
    end
  end
end
