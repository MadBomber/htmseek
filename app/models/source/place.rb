require "uri"

# The place of a source as people are told it who are no administrators: by what the plugin
# calls it and by the own name of the file or page. Never a path of the server's file
# system, and nothing of the query or the userinfo of an address.
class Source::Place
  PATHS  = %r{[^\s"'<>()]*[/\\][^\s"'<>()]*} # a word with a folder in it: an address, a path, a key below a folder
  CHOICE = %r{\A(?:and/or|either/or|his/her|he/she|s/he|n/a)\z}i # words that are no path
  ENDING = /[.,;:!?]+\z/                       # of the sentence, not of the path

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

  # What went wrong may name the place, the key of a document with its folders or its query, or any path
  # of the server, as an error of the system does. So beside the place itself, every address and every
  # word with a folder in it is told by its own name, but for a few that are words of a sentence, see CHOICE.
  #
  # @param text [String, nil] such as what went wrong with a reading
  # @return [String] the same without the place, and without any path or query
  def hide_in(text)
    text = text.to_s
    text = text.gsub(@where, self.class.name_of(@where)) unless @where.empty?
    text.gsub(PATHS) do |word|
      bare = word.sub(ENDING, "")
      bare.match?(CHOICE) ? word : self.class.name_of(bare) + word[ENDING].to_s
    end
  end
end
