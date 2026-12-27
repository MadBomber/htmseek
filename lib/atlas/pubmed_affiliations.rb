# frozen_string_literal: true

require "json"
require_relative "pubmed_mesh"

# Adds to the stored articles where their authors work. The RSS feed has only
# names, so PubMed's records are asked for by PMID, as for the MeSH headings.
#
# parse and clean need neither HTM nor a database.
module PubmedAffiliations
  # The key in an article's metadata: { "Ann Lee" => ["Dept. of ..., Boston, USA"] }.
  # An empty one says that PubMed was asked and has none.
  KEY = "affiliations"

  MAIL = /\s*(?:Electronic address:\s*)?\S+@\S+/i

  module_function

  # @param xml [String]
  # @return [Hash{String => Hash{String => Array<String>}}] PMID => name, as the feed has it => affiliations
  # @raise [REXML::ParseException] when +xml+ is not XML
  def parse(xml)
    REXML::Document.new(xml).get_elements("/PubmedArticleSet/PubmedArticle/MedlineCitation").to_h do |citation|
      [ citation.elements["PMID"].text, of_authors(citation.get_elements("Article/AuthorList/Author")) ]
    end
  end

  # @param authors [Array<REXML::Element>]
  # @return [Hash{String => Array<String>}] only the authors with an affiliation
  def of_authors(authors)
    authors.each_with_object({}) do |author, found|
      places = author.get_elements("AffiliationInfo/Affiliation").filter_map { clean(it.text) }
      found[name(author)] = found.fetch(name(author), []) | places if places.any?
    end
  end

  # @return [String] "Lauren T Ptomey", or the name of a group
  def name(author)
    %w[ForeName LastName].filter_map { author.elements[it]&.text }.join(" ").then { it.empty? ? author.elements["CollectiveName"]&.text.to_s.strip : it }
  end

  # @param text [String, nil]
  # @return [String, nil] without mail addresses, which are nobody's business here
  def clean(text)
    text.to_s.gsub(MAIL, "").gsub(/\s+/, " ").strip.sub(/[\s.;,]+\z/, "").then { it unless it.empty? }
  end

  # @param mark [Hash] metadata that marks the articles
  # @return [Array<Hash>] :id and :pmid of the articles PubMed was not asked about yet
  def missing(mark, db = HTM.db)
    db[:nodes].where(deleted_at: nil).where(Sequel.lit("metadata @> ?::jsonb", JSON.generate(mark)))
              .exclude(Sequel.function(:jsonb_exists, :metadata, KEY)).order(:id)
              .select(:id, Sequel.lit("metadata->>'pmid'").as(:pmid)).all
  end

  # Asks PubMed, a batch at a time. An article without a record is asked about again next time.
  #
  # @param rows [Array<Hash>] see missing
  # @param reader [#call] gives the XML of an Array of PMIDs
  # @return [Integer] articles that were written to
  # @raise [*PubmedMesh::ERRORS] the batches before keep what they got
  def add(rows, db = HTM.db, reader: PubmedMesh.method(:fetch))
    rows.each_slice(PubmedMesh::BATCH).sum do |batch|
      found = parse(reader.call(batch.map { it[:pmid] }))
      known = batch.select { found.key?(it[:pmid]) }
      db.transaction { known.each { store(it[:id], found[it[:pmid]], db) } }
      known.size
    end
  end

  def store(id, places, db)
    db[:nodes].where(id:).update(metadata: Sequel.lit("metadata || ?::jsonb", JSON.generate(KEY => places)))
  end
end
