# How the pages of the sources say things
module SourcesHelper
  STATES = { "done" => "in HTMseek", "waiting" => "waiting", "failed" => "failed" }.freeze
  LEFTOVERS = { changed: "%<count>d of them changed", gone: "%<count>d gone", left_over: "%<count>d left for the next time", failed: "%<count>d could not be read (%<error>s)" }.freeze

# The heading over the bands of a source, which are the newest only when it has very many
#
# @param shown [Integer]
# @param total [Integer]
def documents_shown(shown, total)
  return "#{pluralize(number_with_delimiter(total), "document")}, the newest first" if shown >= total

  "The newest #{number_with_delimiter(shown)} of #{pluralize(number_with_delimiter(total), "document")}"
end

  # A document as a band, the way the Overview draws one
  #
  # @param state [String] one of STATES
  def band(document, state) = tag.i(class: "band #{state}", title: "#{document.title.truncate(120)} (#{STATES[state]})")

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
    shown_as ? "#{collection_path(collection)}#/graph?article=#{shown_as}" : document.web_address
  end

  # @return [String] such as "3 minutes ago" with the exact time as its title
  def ago(time, none: "never")
    return none unless time

    words = distance_of_time_in_words_to_now(time)
    tag.time(time.future? ? "in #{words}" : "#{words} ago", datetime: time.iso8601, title: l(time, format: :long))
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

  # What one reading of a source came to
  def reading_result(reading)
    state, error = reading.values.values_at(:state, :error)
    case state
    when "queued"  then "Waits to be read"
    when "running" then "Being read"
    when "failed"  then error
    else reading_counts(reading)
    end
  end

  # What a reading that is finished found
  def reading_counts(reading)
    found, added, present = %i[found added present].map { reading.public_send(it) }
    new = added.zero? ? "nothing new" : "#{added} new"
    [ "#{pluralize(found, "document")}: #{new}", "#{present} already here", *reading.leftovers.map { |what, count| format(LEFTOVERS[what], count:, error: reading.error) } ].join(", ")
      .then { reading.held? ? "#{it}. #{reading.verdict}" : it }
  end
end
