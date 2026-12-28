# How the pages of the feeds say things
module FeedsHelper
  # The article on PubMed. Its number is made a number, whatever the feed said.
  def pubmed_link(article) = "https://pubmed.ncbi.nlm.nih.gov/#{article.pmid.to_i}/"

  STATES = { "imported" => "in the atlas", "importing" => "being read", "waiting" => "waiting", "failed" => "failed" }.freeze

  # An article as a band, the way the Overview draws one
  def band(article)
    state, title = article.values_at(:state, :title)
    tag.i(class: "band #{state}", title: "#{title.truncate(120)} (#{STATES[state]})")
  end

  # @return [String] such as "3 minutes ago" with the exact time as its title
  def ago(time, none: "never")
    return none unless time

    words = distance_of_time_in_words_to_now(time)
    tag.time(time.future? ? "in #{words}" : "#{words} ago", datetime: time.iso8601, title: l(time, format: :long))
  end

  # What one reading of a feed came to
  def run_result(run)
    state, error = run.values_at(:state, :error)
    case state
    when "queued"  then "Waits to be read"
    when "running" then "Being read"
    when "failed"  then error
    else run_counts(run)
    end
  end

  # What a reading that is finished found
  def run_counts(run)
    found, added, present, left_over = run.values_at(:found, :added, :present, :left_over)
    new   = added.zero? ? "nothing new" : "#{added} new"
    later = ", #{left_over} left for the next time" if left_over.positive?
    "#{pluralize(found, "article")}: #{new}, #{present} already here#{later}"
  end
end
