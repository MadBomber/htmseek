# How the pages of the sources say things
module SourcesHelper
  STATES = { "imported" => "in HTMseek", "importing" => "being read", "waiting" => "waiting", "failed" => "failed" }.freeze
  LEFTOVERS = { changed: "%<count>d of them changed", gone: "%<count>d gone", left_over: "%<count>d left for the next time", failed: "%<count>d could not be read (%<error>s)" }.freeze

  # A document as a band, the way the Overview draws one
  def band(document)
    state, title = document.values.values_at(:state, :title)
    tag.i(class: "band #{state}", title: "#{title.truncate(120)} (#{STATES[state]})")
  end

  # Where a document is shown: in the graph once it is in the memory
  def place_of(document)
    node_id = document.shown_as
    node_id ? "#{collection_path(collection)}#/graph?article=#{node_id}" : document.web_address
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

  # @return [Array<Array(String, String)>] for a select
  def policy_choices(source, key)
    kind = source.kind
    [ [ "As the settings say: #{Htmseek::Settings.get(kind, key)}", "" ], *Htmseek::Settings.setting(kind, key).choices.map { [ it, it ] } ]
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
