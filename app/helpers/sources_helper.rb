# How the pages of the sources say things
module SourcesHelper
  include TipsHelper # a band and a time say more in a tooltip

  STATES = { "done" => "in HTMseek", "waiting" => "waiting", "failed" => "failed" }.freeze
  LEFTOVERS = { changed: "%<count>d of them changed", gone: "%<count>d gone", left_over: "%<count>d left for the next time", skipped: "%<count>d not taken", failed: "%<count>d could not be read (%<error>s)" }.freeze

  REFUSALS  = { "skip" => "Nothing to keep", "withdrawn" => "Nothing there any more", "failed" => "Could not be read", "gone" => "Not there", "doubt" => "In doubt" }.freeze

  # The heading over the bands of a source, which are the newest only when it has very many
  #
  # @param shown [Integer]
  # @param total [Integer]
  def documents_shown(shown, total)
    all = pluralize(number_with_delimiter(total), "document")
    shown < total ? "The newest #{number_with_delimiter(shown)} of #{all}" : "#{all}, the newest first"
  end

  # A document as a small mark, coloured by its state
  #
  # @param state [String] one of STATES
  # @param reach [Boolean] whether the Tab key stops at it: not in a strip of hundreds
  def band(document, state, reach: true) = tipped(:i, "#{document.title.truncate(120)} (#{STATES[state]})", reach:, class: "band #{state}")

  # How a step is spread over its states, as a line
  #
  # @param step [Pipeline::Tally]
  def share(step)
    parts = step.to_h.slice(:done, :waiting, :failed).select { |_, count| count.positive? }
    bands, words = parts.map { |state, count| [ tag.i(class: state, style: "flex-grow: #{count}"), "#{count} #{state}" ] }.transpose
    tag.div(safe_join(bands.to_a), class: "share", role: "img", "aria-label": words.to_a.join(", "))
  end

  # Where a document is shown: in the graph once it is in the memory
  def place_of(document)
    shown_as = document.shown_as
    shown_as ? graph_path_of(shown_as, collection) : document.web_address
  end

  # A time as "3 minutes ago". The exact time, in the time zone of the server as all times of the pages, is its tooltip, for the mouse; it is no stop of the Tab key (there is one
  # in every row of a table, and some stand in a link), so the exact time is also in its text, unseen, for who reads
  # the page with a screen reader or without the style sheet.
  #
  # @return [String]
  def ago(time, none: "never")
    return none unless time

    words, exact = distance_of_time_in_words_to_now(time), l(time.to_time.getlocal, format: :long)
    tipped(:time, exact, reach: false, datetime: time.iso8601) do
      safe_join([ time.future? ? "in #{words}" : "#{words} ago", tag.span(" (#{exact})", class: "sr") ])
    end
  end

  # @return [String] what becomes of the documents when the source is removed
  def what_goes_with(source)
    own = source.own_documents.count
    own.zero? ? "Its documents stay in the collection." : "Its #{pluralize(own, "document")} will be removed with it, from the memory too."
  end

  # When a source is read again, or why it is not
  def next_reading(source)
    case at = source.next_reading
    when :no_plugin then tag.span("plugin not installed", class: "bad")
    when :paused    then "paused"
    else ago(at)
    end
  end

  # @param source [Source]
  # @return [String] the longest pause that failures make, such as "a day" or "3 days"
  def longest_pause(source) = Source::Intervals.name_of([ source.interval, Source::Failing::LONGEST ].max).delete_prefix("every ").sub(/\A(?=\D)/, "a ")

  # When a document that was not taken is asked for again, if its source does not say before that it has
  # changed. One in doubt is looked at with every reading: of that, since when it is
  #
  # @param refusal [Refusal]
  def next_try(refusal)
    return safe_join([ "in doubt since ", ago(refusal.updated_at) ]) if refusal.what == "doubt"

    at = refusal.next_try_at
    at&.future? ? ago(at) : "at the next reading"
  end

  # Where a source reads. Only an administrator is told all of it, see Source::Place
  #
  # @param source [Source]
  # @return [String]
  def whereabouts(source)
    Current.user&.admin? ? source.where : Source::Place.new(source.where, source.plugin&.about&.where_label || "Place").short
  end

  # @param text [String, nil] something that may name the place of the source, as what went wrong
  # @return [String] for who reads the page
  def discreet(text, source) = Current.user&.admin? ? text.to_s : Source::Place.new(source&.where).hide_in(text)

  # The key of a document that was not taken: its own name for those who are no administrators
  #
  # @param key [String]
  def refused_key(key) = (Current.user&.admin? ? key : Source::Place.name_of(key)).truncate(120)

  # How many documents were not taken, by what came instead: also of those that the page does not list
  #
  # @param tally [Hash{String => Integer}] see Refusal.tally
  def refusal_counts(tally)
    REFUSALS.filter_map { |what, words| "#{number_with_delimiter(tally[what])} #{words.downcase}" if tally[what].to_i.positive? }.to_sentence
  end

  # That a source cannot say of some entries whether they are there, beside what its last reading came to
  #
  # @param doubt [Source::Overview::Doubt, nil]
  # @return [String, nil]
  def doubt_line(source, doubt)
    return unless doubt

    more = " and #{pluralize(doubt.count - 1, "other")}" if doubt.count > 1
    words = [ "#{pluralize(doubt.count, "entry")} in doubt since ", ago(doubt.since), ": #{refused_key(doubt.key)}#{more}, #{discreet(doubt.reason, source)}. What is in doubt is not taken for deleted." ]
    tag.div(safe_join(words), class: "bad doubt")
  end

  # What one reading of a source came to
  #
  # @param source [Source] its own, so that nobody asks for it once more
  def reading_result(reading, source = reading.source)
    state, error = reading.values.values_at(:state, :error)
    case state
    when "queued"  then "Waits to be read"
    when "running" then "Being read"
    when "failed"  then discreet(error, source)
    else reading_counts(reading, source)
    end
  end

  # What a reading that is finished found
  def reading_counts(reading, source = reading.source)
    found, added, present = %i[found added present].map { reading.public_send(it) }
    new   = added.zero? ? "nothing new" : "#{added} new"
    error = discreet(reading.error, source)
    [ "#{pluralize(found, "document")}: #{new}", "#{present} already here", *reading.leftovers.map { |what, count| format(LEFTOVERS[what], count:, error:) } ].join(", ")
      .then { reading.held? ? "#{it}. #{reading.verdict}" : it }
  end
end
