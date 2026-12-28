# frozen_string_literal: true

module Htmseek
  module Http
    # What a server's robots.txt says to whoever asks (RFC 9309)
    class Robots
      # It asks for the first 500 kibibytes at least
      FILE    = Want.new(largest: 512_000, cut: true)
      LONGEST = 60 # seconds; a server that wants a longer wait is not read

      # Rules for one client. Whoever has more is not read, as nobody could say which of them do not matter
      MOST = 1_000

      # @param client [Client]
      # @param root [String] such as "https://example.org"
      # @param name [String] what the rules may call the client
      # @return [Robots] one that is not there, or that nobody may see, allows everything
      # @raise [Htmseek::Unavailable] when nothing can be known of it now, or when it wants too long a wait
      def self.ask(client, root, name:)
        new(text(client, root), agent: name).tap do |robots|
          server = Address.server(root)
          raise Unavailable, "#{server} asks for more than #{LONGEST} seconds between requests. That is too slow to read it" if robots.delay > LONGEST
          raise Unavailable, "The robots.txt of #{server} has more than #{MOST} rules. That is too many to obey" if robots.rules.size > MOST
        end
      end

      def self.text(client, root)
        text = client.get("#{root}/robots.txt", FILE).body
        text.bytesize == FILE.largest ? Letters.up_to_last(text, /\n/) : text # half a rule would say something else
      rescue Gone
        ""
      rescue Refused, Trouble => e
        raise Unavailable, e.message unless e.is_a?(Refused) && e.status&.start_with?("4")

        ""
      end
      private_class_method :text

      # Allows or forbids the addresses whose path and query begin with the first part and have
      # the others after it, in this order. The longer rule counts.
      # No regular expression: with many stars that could take hours
      #
      # whole - whether the last part must be the end
      Rule = Data.define(:allow, :length, :parts, :whole) do
        # @param text [String] a path. "*" is anything, "$" at the end is the end
        # @return [Rule, nil] of a rule that is too long, or has too many stars, only the beginning counts
        #   if it forbids, and nothing if it allows: so it closes too much rather than too little
        def self.of(allow, text)
          path  = spell(text)
          parts = path.delete_suffix("$").split("*", -1)
          short = path.length <= self::LONGEST && parts.size <= self::STARS + 1
          return new(allow:, length: path.length, parts:, whole: path.end_with?("$")) if short

          new(allow:, length: path.length, parts: [ parts.first[0, self::LONGEST] ], whole: false) unless allow
        end

        def self.spell(text)
          path = Address.even(Address.escape(text)).squeeze("*")
          path.match?(%r{\A/(?:.*/)?\.\.?/}) ? Address.straight(path) : path
        end

        # @param path [String]
        def fits?(path)
          first, *others = parts
          return false unless path.start_with?(first)
          return others.any? ? ends?(path, first.length, others) : path == first if whole

          !after(path, first.length, others).nil?
        end

        # @return [Integer, nil] where the last of these parts ends, when each comes after the one before
        def after(path, at, parts)
          parts.each do |part|
            at = path.index(part, at) or return
            at += part.length
          end
          at
        end

        def ends?(path, at, parts)
          *others, last = parts
          at = after(path, at, others)
          !at.nil? && path.length - last.length >= at && path.end_with?(last)
        end
      end
      Rule::LONGEST = 2_000 # letters
      Rule::STARS   = 10

      # The names that some lines are for, and what those say. `open` while only names were read
      Group = Struct.new(:agents, :rules, :delay, :open) do
        def for?(agent) = agents.include?(agent)

        # @param name [String] "allow", "disallow" or "crawl-delay"
        def say(name, value)
          self.open = false
          if name == "crawl-delay"
            self.delay = Float(value, exception: false)
          else
            rules << Rule.of(name == "allow", value) unless value.empty?
          end
        end
      end

      # @return [Array<String>] the sitemaps it names
      attr_reader :sitemaps

      # @param text [String]
      # @param agent [String] the name that its groups are looked up by
      def initialize(text, agent:)
        @agent    = agent.downcase
        @sitemaps = []
        @groups   = []
        text.dup.force_encoding("UTF-8").scrub("").delete_prefix("\uFEFF").each_line { read(it) }
      end

      # @param address [String]
      def allowed?(address)
        path = Address.rest(address)
        hits = rules.select { it.fits?(path) }
        hits.max_by { [ it.length, it.allow ? 1 : 0 ] }&.allow != false
      end

      # @return [Float] seconds to wait between requests; 0.0 when it says nothing
      def delay = own.filter_map(&:delay).max || 0.0

      # @return [Array<Rule>] those for this client
      def rules = @rules ||= own.flat_map(&:rules).compact

      private

      # The groups for this client, or else those for everybody
      def own = @own ||= [ @agent, "*" ].lazy.map { |name| @groups.select { it.for?(name) } }.find(&:any?) || []

      # @param line [String]
      def read(line)
        name, value = line.sub(/#.*/, "").split(":", 2).map(&:strip)
        return unless value

        name = name.downcase
        case name
        when "sitemap" then @sitemaps << value
        when "user-agent" then name_agent(value.downcase[%r{\A[^\s/]*}])
        when "allow", "disallow", "crawl-delay" then @groups.last&.say(name, value)
        end
      end

      # Several names in a row share what follows
      def name_agent(agent)
        group = @groups.last
        @groups << group = Group.new([], [], nil, true) unless group&.open
        group.agents << agent
      end
    end
  end
end
