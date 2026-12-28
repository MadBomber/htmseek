# How the pages of the sources say things
module SourcesHelper
  STATES = { "imported" => "in HTMseek", "importing" => "being read", "waiting" => "waiting", "failed" => "failed" }.freeze

  # @param document [Document]
  # @return [String] where it can be read; "#" for what is no web address: it is whatever the source said
  def address_of(document) = document.address.to_s.match?(%r{\Ahttps?://}) ? document.address : "#"

  # A document as a band, the way the Overview draws one
  def band(document)
    state = document.state
    tag.i(class: "band #{state}", title: "#{document.title.truncate(120)} (#{STATES[state]})")
  end

  # Where a document is shown: in the graph once it is in the memory
  def place_of(document)
    node_id = document.node_id if document.imported?
    node_id ? "#{collection_path(collection)}#/graph?article=#{node_id}" : address_of(document)
  end

  # @return [String] such as "3 minutes ago" with the exact time as its title
  def ago(time, none: "never")
    return none unless time

    words = distance_of_time_in_words_to_now(time)
    tag.time(time.future? ? "in #{words}" : "#{words} ago", datetime: time.iso8601, title: l(time, format: :long))
  end

  # What one reading of a source came to
  def reading_result(reading)
    case reading.state
    when "queued"  then "Waits to be read"
    when "running" then "Being read"
    when "failed"  then reading.error
    else reading_counts(reading)
    end
  end

  # What a reading that is finished found
  def reading_counts(reading)
    found, added, present, left_over = %i[found added present left_over].map { reading.public_send(it) }
    new   = added.zero? ? "nothing new" : "#{added} new"
    later = ", #{left_over} left for the next time" if left_over.positive?
    "#{pluralize(found, "document")}: #{new}, #{present} already here#{later}"
  end
end
