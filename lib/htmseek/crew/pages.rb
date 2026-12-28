# frozen_string_literal: true

require "fileutils"
require_relative "remark"

module Htmseek
  module Crew
    # The pages the crew wrote about a collection, one JSON file each. They are not memories: an
    # answer goes to HTM only when someone keeps it.
    class Pages
      FOLDER = File.join(STORAGE, "pages")
      ID     = /\A\d{8}-\d{6}-\h{6}\z/

      # @param answer [Hash] see Answer#to_h
      # @return [Hash] the same with no verdict on any claim
      def self.unchecked(answer)
        claims = answer[:blocks].flat_map { it[:claims] }.each { it.merge!(verdict: nil, was: nil, why: nil) }
        stated = claims.size
        answer.merge(counts: { stated:, supported: 0, corrected: 0, partly: 0, unchecked: stated, removed: answer[:removed].to_a.size })
      end

      # A page from before a remark of the skeptic was told from a correction may show one as a
      # statement. The file stays as it was written, and so does a memory that was kept of it.
      #
      # @param page [Hash] see Run#page
      # @return [Hash] the same, or with the claim's own words where such a remark is; no Markdown then, which has it too
      def self.without_remarks(page)
        answer = page[:answer] or return page
        blocks = answer[:blocks].to_a
        mended = blocks.map { |block| block.merge(claims: block[:claims].map { restored(it) }) }
        return page if mended == blocks

        page.merge(markdown: nil, answer: answer.merge(blocks: mended, counts: recounted(answer[:counts], mended.flat_map { it[:claims] })))
      end

      # @param counts [Hash] see Answer#counts
      # @param claims [Array<Hash>] the statements as they are shown now
      # @return [Hash] the counts with as many corrected and supported in part as there are
      def self.recounted(counts, claims) = counts.merge(%w[corrected partly].to_h { |verdict| [ verdict.to_sym, claims.count { it[:verdict] == verdict } ] })

      # Which verdict the claim had is not on the page. It was shown, so "partly" is the least that is true of it.
      #
      # @param claim [Hash] one statement of a page
      # @return [Hash] the same, or what it said before as supported in part, when the correction is a remark
      def self.restored(claim)
        was = claim[:was]
        return claim unless claim[:verdict] == "corrected" && was && Remark.in(claim[:text]).shown_for?(Remark.in(was).words)

        claim.merge(text: was, verdict: "partly", was: nil)
      end

      # @param folder [String]
      def initialize(folder) = @folder = folder

      # @param page [Hash] see Run#page
      # @return [Hash] the page
      def save(page)
        FileUtils.mkdir_p(@folder)
        file = path(page[:id])
        File.write("#{file}.new", JSON.generate(page))
        File.rename("#{file}.new", file) # never half a page
        page
      end

      # @return [Hash, nil] with Symbol keys; nil for an id that does not exist or is none
      def find(id) = path(id)&.then { read(it) }&.then { doubted(it) }&.then { self.class.without_remarks(it) }

      # @return [Array<Hash>] id:, question:, asked:, query: (none on a page from before 4.5), parent:, at:, state:, seconds:, kept:, run_id:, crew:, articles: of each, the newest first
      def list(limit: 60)
        Dir[File.join(@folder, "*.json")].max(limit).filter_map { read(it) }.map do |page|
          page.slice(:id, :question, :asked, :query, :parent, :at, :state, :seconds, :kept, :run_id, :crew).merge(articles: page.dig(:answer, :article_ids).to_a.size)
        end
      end

      # @return [Boolean] whether there was one
      def remove(id) = path(id)&.then { File.exist?(it) && File.delete(it) == 1 } || false

      private

      def path(id) = (File.join(@folder, "#{id}.json") if id.to_s.match?(ID))

      # Pages from before each claim had to show its words in the source called too much
      # supported, and have no counts: nothing on them counts as checked
      def doubted(page)
        answer = page[:answer]
        return page if answer.nil? || answer[:counts]

        page.merge(markdown: nil, answer: self.class.unchecked(answer))
      end

      def read(file)
        JSON.parse(File.read(file), symbolize_names: true)
      rescue Errno::ENOENT, JSON::ParserError
        nil
      end
    end
  end
end
