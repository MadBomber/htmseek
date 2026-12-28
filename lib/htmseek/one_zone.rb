# frozen_string_literal: true

require "fileutils"

module Htmseek
  # A document's date is stored as midnight in the time zone of the process that reads
  # it, and asked for in that of the web server. In two zones a document of 1 January
  # counts in the year before. So each process notes its zone when it starts, and
  # says so when another one has a different one.
  #
  #   Htmseek::OneZone.new("tmp/zones").check("jobs")  # => nil, or a sentence for the log
  class OneZone
    # @param folder [String, Pathname] where the zones are noted
    # @param zone [Array<Integer>] seconds from UTC in winter and in summer
    def initialize(folder, zone: self.class.here)
      @folder = folder.to_s
      @zone   = zone.join(" ")
    end

    # @return [Array<Integer>]
    def self.here(year = Time.now.year) = [ 1, 7 ].map { Time.new(year, it, 1).utc_offset }

    # @param process [String] "web" or "jobs"
    # @return [String, nil] what is wrong
    def check(process)
      note(process)
      other = others(process).find { |_, zone| zone != @zone }&.first
      "The time zone of #{process} is not that of #{other}: documents of 1 January may count in the year before. Start both with the same TZ." if other
    end

    private

    def note(process)
      FileUtils.mkdir_p(@folder)
      File.write(File.join(@folder, process), @zone)
    end

    def others(process) = Dir.children(@folder).sort.without(process).to_h { [ it, File.read(File.join(@folder, it)) ] }
  end
end
