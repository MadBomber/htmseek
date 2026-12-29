require "uri"

# The place of a source as people are told it who are no administrators: by what the plugin
# calls it and by the own name of the file or page. Never a path of the server's file
# system, and nothing of the query or the userinfo of an address.
class Source::Place
  # @param text [String] a place, or the key of a document
  # @return [String] an address as its host and path, a path as its last part, anything else as it is
  def self.name_of(text)
    text    = text.to_s
    address = address(text)
    return "#{address.host}#{address.path}" if address

    text.match?(%r{[/\\]}) ? text.split(%r{[/\\]}).reject(&:empty?).last.to_s : text
  end

  # @return [URI::HTTP, nil]
  def self.address(text)
    URI.parse(text).then { it if it.is_a?(URI::HTTP) && it.host }
  rescue URI::InvalidURIError
    nil
  end

  # @param where [String] of the source
  # @param label [String] what its plugin calls a place
  def initialize(where, label = "Place")
    @where = where.to_s
    @label = label
  end

  # @return [String] such as "Folder: notes"
  def short = "#{@label}: #{self.class.name_of(@where)}"

  # @param text [String, nil] such as what went wrong with a reading
  # @return [String] the same without the place
  def hide_in(text) = @where.empty? ? text.to_s : text.to_s.gsub(@where, self.class.name_of(@where))
end
