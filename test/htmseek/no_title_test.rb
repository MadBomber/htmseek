# frozen_string_literal: true

require_relative "test_helper"

# No element gets a title attribute. The browser shows a title a few pixels under the pointer's hot spot, where a
# large pointer covers it, and no page can move it. What says more when it is pointed at has a tooltip that stands
# clear of the pointer: tipped(...) in a view (TipsHelper) and in a script (public/js/tips.js).
#
# This reads the sources, so it finds what is written as it is usually written: an attribute in markup, an option of
# a helper that makes an element, a property of h(...) or s(...), and a title that a script sets. What a script puts
# together in another way it cannot see; the browser tests look at the pages themselves (BrowserTest#titled).
# The plugins are not read here: they are gems of their own.
class NoTitleTest < Minitest::Test
  MARKUP  = %w[app/views/**/*.erb lib/**/*.{erb,html} public/*.html].freeze
  RUBY    = %w[app/views/**/*.erb app/helpers/**/*.rb app/components/**/*.rb lib/**/*.rb].freeze
  SCRIPTS = %w[public/js/**/*.js app/javascript/**/*.js lib/**/*.html].freeze

  # Elements whose title is no tooltip but their name for assistive technology. (The element <title>, of a page or
  # inside an <svg>, is no attribute and is not found at all.)
  NAMED = %w[iframe].freeze

  ATTRIBUTE = /<([a-zA-Z][\w-]*)\b[^<>]*?\stitle\s*=/m
  # What makes an element in a view or a helper, with title: among its options, on one line
  OPTION    = /\b(?:tag\.\w+|content_tag|link_to|button_to|button_tag|submit_tag|image_tag|tipped)\b[^\n]*?[\s(,]title:/
  SET       = /(?<!document)\.title\s*=(?!=)|setAttribute\(\s*['"]title['"]/
  MAKER     = /\b[hs]\(\s*(['"`])[^'"`\n]*\1\s*,\s*\{/

  # @return [Array<String>] "file:line: what" of each title attribute written as markup
  def self.attributes(path, text)
    text.to_enum(:scan, ATTRIBUTE).filter_map do
      found = Regexp.last_match
      "#{path}:#{line_of(text, found.end(0))}: <#{found[1]} title=…>" unless NAMED.include?(found[1].downcase)
    end
  end

  # @return [Array<String>] of each element that a helper is told to give a title
  def self.options(path, text) = text.lines.each.with_index(1).filter_map { |line, number| "#{path}:#{number}: #{line.strip}" if line.match?(OPTION) }

  # @return [Array<String>] of each title that a script sets, and of each h(…, { title: … }) and s(…, { title: … })
  def self.scripted(path, text)
    set = text.lines.each.with_index(1).filter_map { |line, number| "#{path}:#{number}: #{line.strip}" if line.match?(SET) }
    made = text.to_enum(:scan, MAKER).filter_map do
      from = Regexp.last_match.end(0)
      "#{path}:#{line_of(text, from)}: #{text[Regexp.last_match.begin(0), 60].lines.first.strip}…" if own(text, from).match?(/(?:\A|[\s,{])['"]?title['"]?\s*:/)
    end
    set + made
  end

  # The properties of an object, without those of the objects in it
  #
  # @param from [Integer] where it begins, after its brace
  # @return [String]
  def self.own(text, from)
    depth = 1
    text[from..].each_char.with_object(+"") do |char, kept|
      depth += { "{" => 1, "(" => 1, "[" => 1, "}" => -1, ")" => -1, "]" => -1 }.fetch(char, 0)
      return kept if depth.zero?

      kept << char if depth == 1
    end
  end

  def self.line_of(text, offset) = text[0, offset].count("\n") + 1

  def self.found(root = Rails.root)
    read = ->(globs, &finder) { Dir.glob(globs, base: root).sort.flat_map { finder.call(it, root.join(it).read) } }
    read.call(MARKUP) { |path, text| attributes(path, text) } + read.call(RUBY) { |path, text| options(path, text) } + read.call(SCRIPTS) { |path, text| scripted(path, text) }
  end

  def test_no_element_is_given_a_title
    assert_operator Dir.glob(MARKUP + RUBY + SCRIPTS, base: Rails.root).uniq.size, :>, 150
    assert_empty self.class.found, "A title is shown under the pointer, where a large pointer covers it. Use tipped(…): TipsHelper in a view, public/js/tips.js in a script."
  end

  def test_a_title_in_markup_is_found_and_the_name_of_a_frame_is_not
    markup = %(<p>\n<span class="x"\n  title="<%= place %>">a</span><iframe title="The chart"></iframe><svg><title>A drawing</title></svg><span data-title="x">)

    assert_equal [ "a.erb:3: <span title=…>" ], self.class.attributes("a.erb", markup)
  end

  def test_a_title_among_the_options_of_a_helper_is_found
    ruby = %(tag.i(class: "band", title: "Knee")\ntag.time(words, datetime: at)\nregistry.register("core", title: "HTMseek")\n<%= link_to "x", y, title: z %>\n<% content_for :title, "Settings" %>)

    assert_equal [ %(a.rb:1: tag.i(class: "band", title: "Knee")), %(a.rb:4: <%= link_to "x", y, title: z %>) ], self.class.options("a.rb", ruby)
  end

  def test_a_title_that_a_script_gives_is_found_and_other_titles_are_not
    script = <<~JS
      document.title = 'Search';
      const chart = { name: 'years', title: 'Over time', x: { field: 'year', title: null } };
      h('button.sug', { type: 'button', style: { '--of': colour }, title: one.of, onclick: () => go({ title: 1 }) }, one.text);
      h('a', { href, onclick: () => forget({ id, title: name }) }, 'Forget');
      s('title', {}, 'A drawing');
      s('rect', { x: 1,
        'title': 'no' });
      button.title = `${name}: ${count}`;
      if (it.title === name) made.setAttribute('title', name);
    JS

    assert_equal [ "a.js:8: button.title = `${name}: ${count}`;", "a.js:9: if (it.title === name) made.setAttribute('title', name);",
                   "a.js:3: h('button.sug', { type: 'button', style: { '--of': colour },…", "a.js:6: s('rect', { x: 1,…" ], self.class.scripted("a.js", script)
  end
end
