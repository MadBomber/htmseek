# frozen_string_literal: true

require_relative "domain_folder"

module Htmseek
  # Keeps a collection readable while the plugin of its domain is not installed.
  #
  # HTM remembers for each namespace the names of its profiles, and raises for one
  # that it cannot find. Such a name gets a stand-in here: HTM's profile "general"
  # under that name. Nothing is assigned, so nothing counts as read with another
  # domain, and when the plugin is back its own profile is found under the name.
  #
  # The folder HTM reads is another one then, for this process only; the one that
  # is made at start-up never has a stand-in.
  module StandIns
    PLAIN  = "general"
    FOLDER = "stand-ins"
    LOCK   = Mutex.new

    @names = []

    class << self
      # @param namespace [String] of a collection whose domain is not installed
      # @return [void]
      def make(namespace, registry: Htmseek.registry)
        lacking = missing(HTM::Domain.assigned.fetch(namespace, []), registry)
        LOCK.synchronize { put(lacking, registry) } if lacking.any?
      end

      # A profile that HTM brings itself is missing too when no domain that is
      # installed reads it: the pages would say "general", and HTM something else.
      #
      # @param profiles [Array<String>]
      # @return [Array<String>] those that no installed domain reads
      def missing(profiles, registry) = profiles - registry.domains.flat_map(&:profiles)

      # @param name [String]
      # @param plain [String] the text of the profile "general"
      # @return [String] the same under another name
      def text(name, plain) = YAML.dump(YAML.safe_load(plain).merge("name" => name, "describe_in_prompt" => false))

      private

      def put(lacking, registry)
        config = HTM.config.domain
        path   = config.path
        return if (lacking - @names).empty? && path == @path

        root        = Pathname(path).dirname
        @names      = missing(@names | lacking, registry)
        config.path = @path = DomainFolder.build(registry.domains, into: root, more: files(@names, root.join(FOLDER), HTM::Domain.library)).to_s
      end

      # @return [Hash{String => Pathname}] see DomainFolder.files
      def files(names, folder, library)
        plain = File.read(library.files.fetch(PLAIN))
        folder.mkpath
        names.to_h do |name|
          file = folder.join("#{File.basename(name)}.yml")
          file.write(text(name, plain))
          [ file.basename.to_s, file ]
        end
      end
    end
  end
end
