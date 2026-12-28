# frozen_string_literal: true

require "digest"
require "fileutils"
require "pathname"
require "securerandom"

module Htmseek
  # HTM reads its own profiles and those of one folder, and several plugins
  # bring some. So they are put together in a folder that is named after what
  # is in it: processes that start at once make the same one, and a changed
  # profile is never read from the old place.
  module DomainFolder
    module_function

    # A domain may name a profile that another plugin brings, or HTM; whether
    # there is one is seen when HTM reads it. A file with the name of one of
    # HTM's own takes its place, for every domain.
    #
    # @param domains [Array<Domain>] of all plugins
    # @return [Hash{String => Pathname}] file name => where it is
    # @raise [PluginError] when two plugins bring files of the same name
    def files(domains)
      found = domains.flat_map(&:files).uniq.group_by { it.basename(".*").to_s }.values
      wrong = found.reject(&:one?).map { "Two plugins bring the same HTM profile: #{it.join(" and ")}" }
      raise PluginError, wrong.join("\n") if wrong.any?

      found.flatten.to_h { [ it.basename.to_s, it ] }
    end

    # @param files [Hash{String => Pathname}]
    # @return [String] another one for other names or contents
    def digest(files)
      files.sort.each_with_object(Digest::SHA256.new) do |(name, file), sum|
        sum << name << "\0" << Digest::SHA256.file(file).digest
      end.hexdigest[0, 16]
    end

    # @param domains [Array<Domain>]
    # @param into [String, Pathname] where the folder is made
    # @param more [Hash{String => Pathname}] other profiles, see StandIns
    # @return [Pathname] the folder, for HTM's domain.path
    # @raise [PluginError]
    def build(domains, into:, more: {})
      files  = files(domains).merge(more)
      folder = Pathname(into).join(digest(files))
      fill(folder, files) unless folder.directory?
      folder
    end

    # Copied beside it and then renamed, so that nobody sees it half full
    #
    # @param folder [Pathname]
    # @param files [Hash{String => Pathname}]
    # @return [void]
    def fill(folder, files)
      draft = folder.dirname.join(".#{folder.basename}-#{SecureRandom.hex(4)}").tap(&:mkpath)
      files.each { |name, file| FileUtils.cp(file, draft.join(name)) }
      draft.rename(folder)
    rescue Errno::ENOTEMPTY, Errno::EEXIST # another process was faster
      draft.rmtree
    end
  end
end
