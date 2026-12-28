# frozen_string_literal: true

module Htmseek
  class Dataset
    # One article of PubMed, with the ids of what it and its propositions name.
    # affiliations: { author's name => where they work }
    Article     = Data.define(:id, :pmid, :title, :abstract, :date, :journal, :authors, :doi, :pmcid, :url,
                              :topic, :entity_ids, :tag_ids, :proposition_ids, :affiliations) do
      def year = date&.year
    end

    # One statement read from an article
    Proposition = Data.define(:id, :text, :article_id, :entity_ids)

    # Something the articles name: a gene, a disease, a chemical
    Entity      = Data.define(:id, :name, :type, :aliases, :article_ids, :proposition_ids)

    # A tag of articles.
    # mesh: whether it is a MeSH heading; name is the whole path ("diseases:...:down-syndrome")
    Tag         = Data.define(:id, :name, :mesh, :article_ids) do
      def levels = name.split(":")
      def label = levels.last.tr("-", " ")
    end

    # A group of articles that are about the same; id is its position
    Topic       = Data.define(:id, :name, :article_ids)
  end
end
