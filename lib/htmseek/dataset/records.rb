# frozen_string_literal: true

module Htmseek
  class Dataset
    # One document, with the ids of what it and its propositions name.
    #
    # kind      - of the source it is from, and key its name there
    # text      - what it says, without the title
    # facets    - Hash: key => value, of those declared for its kind, see Described
    # venue     - where it appeared, see Described#venue
    # people    - Array<Person>, who made it and where they work
    # node_ids  - the memories of its text, in order
    Article     = Data.define(:id, :kind, :key, :title, :text, :date, :url, :facets, :venue, :people, :node_ids,
                              :topic, :entity_ids, :tag_ids, :proposition_ids) do
      def year = date&.year

      # @return [Integer] the memory that its text begins with
      def node_id = node_ids.first

      # @return [Array<String>] names
      def authors = people.map(&:name)
    end

    # One statement read from an article. id is its memory's
    Proposition = Data.define(:id, :text, :article_id, :entity_ids)

    # Something the articles name: a gene, a disease, a chemical
    Entity      = Data.define(:id, :name, :type, :aliases, :article_ids, :proposition_ids)

    # A tag of articles.
    # name is the whole path ("diseases:...:down-syndrome"); vocabulary: the name of
    # the one it is a term of (Htmseek::Vocabulary), nil for a tag that HTM made
    # names: what is written at each level of one that came with the documents, nil for any other
    Tag         = Data.define(:id, :name, :vocabulary, :article_ids, :names) do
      def initialize(names: nil, **) = super
      def levels = name.split(":")
      def words = names || TagPath.in_words(name)
      def label = words.last
    end

    # A group of articles that are about the same; id is its position
    Topic       = Data.define(:id, :name, :article_ids)
  end
end
