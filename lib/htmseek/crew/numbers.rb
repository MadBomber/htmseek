# frozen_string_literal: true

module Htmseek
  module Crew
    # The numbers in a text, however they are written
    module Numbers
      DIGITS  = /(?<![\w.])\d+(?:[.,]\d+)*(?!\w)/
      # The numbers of these are names, unless a domain says otherwise
      NAMED   = Briefing.new.numbered
      UNITS   = %w[zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen].freeze
      TENS    = %w[twenty thirty forty fifty sixty seventy eighty ninety].freeze
      SPELLED = /\b(?:(#{TENS.join('|')})(?:[- ](#{UNITS[1..9].join('|')}))?|(#{UNITS.join('|')}))\b/i

      module_function

      # @param numbered [Regexp] names that a number is a part of
      # @return [Array<String>] numbers as digits, each once
      def digits(text, numbered = NAMED) = text.to_s.gsub(numbered, " ").scan(DIGITS).map { normal(it) }.uniq

      # @param number [String]
      # @return [String] "1,093" as "1093" and "75.0" as "75"
      def normal(number) = number.gsub(/,(?=\d{3}(?!\d))/, "").sub(/(\.\d*?)0+\z/, '\1').delete_suffix(".")

      # @return [Array<String>] those written in words, as digits
      def spelled(text) = text.to_s.downcase.scan(SPELLED).map { |ten, unit, small| (small ? UNITS.index(small) : tens(ten, unit)).to_s }.uniq

      # @param ten [String] a word of TENS
      # @param unit [String, nil] a word of UNITS
      # @return [Integer]
      def tens(ten, unit) = ((TENS.index(ten) + 2) * 10) + UNITS.index(unit).to_i
    end
  end
end
