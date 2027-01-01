# frozen_string_literal: true

module Htmseek
  module Core
    # What something else than HTMseek wrote into the same database of HTM, above all the command htm and
    # its MCP server: the memories of one namespace that no document holds. Each comes as a document, and
    # the pieces of a file that HTM has loaded as one.
    #
    # The documents are copies. What is in the other namespace is read and never written to, so nothing that
    # happens to a document here reaches it. What HTM has worked out of it goes with the copy, see
    # Memory::HandingOn.
    #
    # It is the core's and no plugin's: a plugin sees no database, and this asks nothing else.
    class Memories < Source
      KIND     = "memories"
      SETTINGS = Pathname(__dir__).join("memories.yml")
      ABOUT    = SourceInfo.new(
        kind: KIND, title: "Memories of HTM", noun: "namespaces of HTM",
        description: "What the htm command and its MCP server have written into this database",
        where_label: "Namespace", where_hint: "Where the htm command writes: default, unless it is told another with --namespace",
        # A copy is of no use without its source, and the original is still there
        key_scope: :source, when_changed: "replace", when_deleted: "forget",
        every: 1, shortest: 1/12r, limit_setting: "limit", format: :markdown, text: "memory"
      )

      class << self
        def about = ABOUT

        # Unlike a plugin's, it asks the database: nothing but that knows the namespaces
        #
        # @param where [String]
        # @return [Array<String>]
        def check(where)
          problem = HTM::Namespace::Name.problem(where)
          return [ problem ] if problem
          return [ "holds what the robots keep about a collection" ] if ::Collection.where(answers_namespace: where).any?

          Memory::Originals.any?(where) ? [] : [ "has no memories in this database. There are some in: #{Memory::Originals.namespaces.join(", ").presence || "none"}" ]
        end

        # HTM keeps equal texts of a namespace as one memory. A copy in the same one would be the original, and be written to
        #
        # @param source [::Source]
        # @return [Boolean] whether it is to read where its collection writes
        def circular?(source) = source.kind == KIND && source.where == source.collection&.namespace
      end

      # @return [Listing] all there are, so that one which is missing was forgotten
      def list = Listing.new(complete: true, entries: originals.stamps.map { |key, stamp| Entry.new(key:, stamp:) })

      # @param entry [Entry]
      # @return [Document]
      def fetch(entry)
        found = originals.of(entry.key) or raise Gone, "It was forgotten"

        Document.new(title: found.title, text: found.text, date: found.date)
      end

      private

      def originals = @originals ||= Memory::Originals.new(attached.where)
    end
  end
end
