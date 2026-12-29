require "json"

# A response as it was when it was recorded, in test/recordings. README.md there
# says what is recorded and how to do it again.
class Recording
  FOLDER = File.expand_path("../recordings", __dir__)
  # Floats are the same when they are this close: the last digit of a map's
  # places may depend on the machine's own logarithm
  CLOSE  = 0.0011
  SHORT  = 160 # characters of a value that is written as one line
  VARIES = "<varies>"
  # What is another number each time: how long something took, and what a table weighs
  VARYING = { "ms" => Numeric, "seconds" => Numeric, "bytes" => Integer, "indexes" => Integer, "revision" => Integer, "at" => Float }.freeze

  # @param name [String] of the file, without .json
  # @param names [Hash{String => String}] text that varies, such as a random id => what stands for it
  def initialize(name, names: {}, folder: FOLDER)
    @file  = File.join(folder, "#{name}.json")
    @names = names
  end

  def there?       = File.exist?(@file)
  def read         = JSON.parse(File.read(@file))
  def write(value) = FileUtils.mkdir_p(File.dirname(@file)) && File.write(@file, "#{layout(settled(value))}\n")

  # @return [Array<String>] where a value is not what was recorded, in words; none when all is the same
  def differences(value) = compare(read, settled(value), "").first(12)

  # The value without what changes from one run to the next
  def settled(value)
    case value
    when Hash   then value.to_h { |key, own| [ @names.fetch(key, key), VARYING[key] && own.is_a?(VARYING[key]) ? VARIES : settled(own) ] }
    when Array  then value.map { settled(it) }
    when String then @names.reduce(value) { |text, (from, to)| text.gsub(from, to) }
    else value
    end
  end

  private
    def compare(was, is, path)
      if was.is_a?(Hash) && is.is_a?(Hash)
        moved = was.keys == is.keys || was.keys.sort != is.keys.sort ? [] : [ "#{path}: the fields are in another order" ]
        (was.keys | is.keys).flat_map { |key| was.key?(key) && is.key?(key) ? compare(was[key], is[key], "#{path}/#{key}") : [ "#{path}/#{key} is #{is.key?(key) ? "new" : "gone"}" ] } + moved
      elsif was.is_a?(Array) && is.is_a?(Array)
        size = was.size == is.size ? [] : [ "#{path} has #{is.size} items, not #{was.size}" ]
        size + was.zip(is).first([ was.size, is.size ].min).each_with_index.flat_map { |(one, other), at| compare(one, other, "#{path}/#{at}") }
      else
        same?(was, is) ? [] : [ "#{path} was #{was.to_json[0, 200]} and is #{is.to_json[0, 200]}" ]
      end
    end

    def same?(was, is) = was == is || ([ was, is ].all?(Numeric) && [ was, is ].any?(Float) && (was - is).abs <= CLOSE)

    # As pretty_generate, but what is short, and a list of numbers or words, is one line
    def layout(value, indent = "")
      line = JSON.generate(value)
      return line if line.size <= SHORT

      deeper = "#{indent}  "
      case value
      when Hash
        "{\n#{value.map { |key, own| "#{deeper}#{key.to_json}: #{layout(own, deeper)}" }.join(",\n")}\n#{indent}}"
      when Array
        value.none? { it.is_a?(Hash) || it.is_a?(Array) } ? line : "[\n#{value.map { "#{deeper}#{layout(it, deeper)}" }.join(",\n")}\n#{indent}]"
      else line
      end
    end
end
