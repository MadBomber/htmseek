module FeedsHelper
  # The article on PubMed. Its number is made a number, whatever the feed said.
  def pubmed_link(article) = "https://pubmed.ncbi.nlm.nih.gov/#{article.pmid.to_i}/"

  STATES = { "imported" => "in the atlas", "importing" => "being read", "waiting" => "waiting", "failed" => "failed" }.freeze

  # An article as a band, the way the Overview draws one
  def band(article)
    tag.i(class: "band #{article.state}", title: "#{article.title.truncate(120)} (#{STATES[article.state]})")
  end

  # @return [String] such as "3 minutes ago" with the exact time as its title
  def ago(time, none: "never")
    return none unless time

    words = distance_of_time_in_words_to_now(time)
    tag.time(time.future? ? "in #{words}" : "#{words} ago", datetime: time.iso8601, title: l(time, format: :long))
  end

  # What one reading of a feed came to
  def run_result(run)
    case run.state
    when "queued"  then "Waits to be read"
    when "running" then "Being read"
    when "failed"  then run.error
    else
      new = run.added.zero? ? "nothing new" : "#{run.added} new"
      later = ", #{run.left_over} left for the next time" if run.left_over.positive?
      "#{pluralize(run.found, "article")}: #{new}, #{run.present} already here#{later}"
    end
  end
end
