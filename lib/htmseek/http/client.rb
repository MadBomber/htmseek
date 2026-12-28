# frozen_string_literal: true

module Htmseek
  module Http
    # Asks web servers, one address after the other. Made anew for each reading, as it
    # remembers what it was told: the numbers of the servers, their robots.txt, their troubles
    class Client
      HOPS = 5 # redirects

      # @param pause [Numeric] seconds between two requests to one server
      # @param longest [Numeric] seconds for one answer, from the name of the server to the last byte, with all redirects on the way
      # @param quiet [Numeric] seconds to connect, and to wait for more
      # @param redirects [Hash] elsewhere: and spelling:, see Redirects
      def initialize(pause: 0, longest: 60, quiet: 20, **redirects)
        @pause     = pause
        @longest   = longest
        @exchange  = Exchange.new(quiet:)
        @redirects = Redirects.new(**redirects)
        @servers   = {}
      end

      # @param address [String]
      # @param want [Want]
      # @param note [Object, nil] Reply#note of an earlier answer: only something new is wanted
      # @yieldparam address [String] where a redirect leads, before it is asked; raise to stop
      # @return [Reply, :unchanged] Htmseek::UNCHANGED only when a note was given
      # @raise [Htmseek::Gone] there is no such page
      # @raise [Htmseek::Unavailable] the server is down, or wants to be left alone
      # @raise [Htmseek::Skip] it is of another type, or robots.txt asks not to read it
      # @raise [Refused, Trouble] this address cannot be read
      def get(address, want, note: nil, &)
        question  = Question.new(address: tidy(address), want:, note:)
        allowance = Allowance.new(@longest)
        (HOPS + 1).times do
          reply  = ask(question, allowance)
          onward = onward(question, reply, &) or return reply
          question = question.with(address: onward, way: reply.way)
        end
        raise Refused, "#{Address.shown(address)} leads from one address to the next without end"
      end

      # Sends a form. No redirect is followed
      # @param address [String]
      # @param form [Hash]
      # @param want [Want]
      # @return [Reply]
      # @raise as get
      def post(address, form, want)
        ask(Question.new(address: tidy(address), want:, form:), Allowance.new(@longest)).tap do |reply|
          raise Refused, "#{Address.shown(address)} leads to another address, and a form is sent to one only" if reply.onward
        end
      end

      # Asked for once
      # @param address [String] any one of the server
      # @return [Robots]
      # @raise [Htmseek::Unavailable] without its rules a site is not read
      def robots(address)
        address = tidy(address)
        server(address).robots { Robots.ask(self, Address.root(address), name: @exchange.agent[%r{\A[^\s/]*}]) }
      end

      # @param address [String] any one of the server
      # @return [Pace]
      def pace(address) = server(tidy(address)).pace

      private

      # One spelling, whoever asks: robots.txt forbids "/x", and nobody gets past it with "/./x" or "/%78"
      # @return [String]
      # @raise [Refused]
      def tidy(address) = Address.tidy(address) || Question.new(address:, want: nil).refuse

      def server(address)
        root = Address.root(address)
        @servers[root] ||= Server.new(Address.server(root), @pause)
      end

      # @return [String, nil] where a redirect leads; nil for an answer that is none
      def onward(question, reply)
        target = reply.onward unless reply == UNCHANGED
        return unless target

        @redirects.follow(question.address, target).tap { yield it if block_given? }
      end

      def ask(question, allowance)
        address = question.address
        raise Skip, "The robots.txt of #{Address.server(address)} asks not to read #{Address.shown(address)}" if question.want.robots && !robots(address).allowed?(address)

        server(address).ask(address) { @exchange.call(question, allowance) }
      end
    end
  end
end
