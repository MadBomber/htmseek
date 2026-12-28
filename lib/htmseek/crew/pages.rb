# frozen_string_literal: true

require "fileutils"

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

      # Pages from before there were collections lay in the folder itself. They become those of one.
      #
      # @param slug [String] of the collection
      # @return [Integer] how many were moved
      def self.move_into(slug, folder: FOLDER)
        loose = Dir[File.join(folder, "*.json")]
        place = File.join(folder, slug)
        FileUtils.mkdir_p(place)
        FileUtils.mv(loose, place)
        loose.size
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
      def find(id) = path(id)&.then { read(it) }&.then { doubted(it) }

      # @return [Array<Hash>] id:, question:, asked:, parent:, at:, state:, seconds:, kept:, run_id:, crew:, articles: of each, the newest first
      def list(limit: 60)
        Dir[File.join(@folder, "*.json")].max(limit).filter_map { read(it) }.map do |page|
          page.slice(:id, :question, :asked, :parent, :at, :state, :seconds, :kept, :run_id, :crew).merge(articles: page.dig(:answer, :article_ids).to_a.size)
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
