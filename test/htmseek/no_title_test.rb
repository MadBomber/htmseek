# frozen_string_literal: true

require_relative "test_helper"

# No element gets a title attribute. The browser shows a title a few pixels under the pointer's hot spot, where a
# large pointer covers it, and no page can move it. What says more when it is pointed at has a tooltip that stands
# clear of the pointer: tipped(...) in a view (TipsHelper) and in a script (public/js/tips.js).
#
# This reads the sources, so it finds what is written as it is usually written: an attribute in markup, also in the
# markup that a script holds; an option of a helper that makes an element, over as many lines as it takes; a property
# of h(...) or s(...), also as { title } and { ["title"]: … }; and a title that a script sets. What is put together in
# another way, such as options in a variable, it cannot see; the browser tests look at the pages themselves
# (BrowserTest#titled).
# The plugins are not read here: they are gems of their own.
class NoTitleTest < Minitest::Test
  MARKUP  = %w[app/views/**/*.erb lib/**/*.{erb,html} public/*.html].freeze
  RUBY    = %w[app/views/**/*.erb app/helpers/**/*.rb app/components/**/*.rb lib/**/*.rb].freeze
  SCRIPTS = %w[public/js/**/*.js app/javascript/**/*.js lib/**/*.html].freeze

  # Elements whose title is no tooltip but their name for assistive technology. (The element <title>, of a page or
  # inside an <svg>, is no attribute and is not found at all.)
  NAMED = %w[iframe].freeze

  ATTRIBUTE = /<([a-zA-Z][\w-]*)\b(?:<%.*?%>|[^<>])*?\stitle\s*=/m # an ERB tag may stand before it
  # What makes an element in a view or a helper. It goes on while a line ends with a comma or an open bracket
  HELPER    = /\b(?:tag\.\w+|\w+_tag|(?:link|button|mail)_to(?:_if|_unless)?|form\.\w+|tipped)\b(?:[^\n]*[,(\[{][ \t]*\n)*[^\n]*/
  OPTION    = /[\s(,{](?:title:(?!:)|["']title["']\s*(?::|=>)|:title\s*=>)/
  SET       = /(?<!document)\.title\s*=(?!=)|\[\s*['"`]title['"`]\s*\]\s*=(?!=)|setAttribute\(\s*['"`]title['"`]/
  COMPUTED  = /\[\s*['"`]title['"`]\s*\](?=\s*:)/
  PROPERTY  = /(?:\A|,)\s*['"]?title['"]?\s*(?::|,|\z)/ # title: 1, or title alone; not the value in { class: title }
  MAKER     = /\b[hs]\(\s*(['"`])[^'"`\n]*\1\s*,\s*\{/

  # @return [Array<String>] "file:line: what" of each title attribute written as markup
  def self.attributes(path, text)
    text.to_enum(:scan, ATTRIBUTE).filter_map do
      found = Regexp.last_match
      "#{path}:#{line_of(text, found.end(0))}: <#{found[1]} title=…>" unless NAMED.include?(found[1].downcase)
    end
  end

  # @return [Array<String>] of each element that a helper is told to give a title
  def self.options(path, text)
    text.to_enum(:scan, HELPER).filter_map do
      found = Regexp.last_match
      "#{path}:#{line_of(text, found.begin(0))}: #{text.lines[line_of(text, found.begin(0)) - 1].strip}" if found[0].match?(OPTION)
    end
  end

  # @return [Array<String>] of each title that a script sets, and of each h(…, { title: … }) and s(…, { title: … })
  def self.scripted(path, text)
    set = text.lines.each.with_index(1).filter_map { |line, number| "#{path}:#{number}: #{line.strip}" if line.match?(SET) }
    plain = text.gsub(COMPUTED) { "title".ljust(it.size) }
    made = plain.to_enum(:scan, MAKER).filter_map do
      from = Regexp.last_match.end(0)
      "#{path}:#{line_of(text, from)}: #{text[Regexp.last_match.begin(0), 60].lines.first.strip}…" if own(plain, from).match?(PROPERTY)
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
    read.call(MARKUP | SCRIPTS) { |path, text| attributes(path, text) } + read.call(RUBY) { |path, text| options(path, text) } + read.call(SCRIPTS) { |path, text| scripted(path, text) }
  end

  def test_no_element_is_given_a_title
    assert_operator Dir.glob(MARKUP + RUBY + SCRIPTS, base: Rails.root).uniq.size, :>, 150
    assert_empty self.class.found, "A title is shown under the pointer, where a large pointer covers it. Use tipped(…): TipsHelper in a view, public/js/tips.js in a script."
  end

  def test_a_title_in_markup_is_found_and_the_name_of_a_frame_is_not
    markup = %(<p>\n<span class="x"\n  title="<%= place %>">a</span><iframe title="The chart"></iframe><svg><title>A drawing</title></svg><span data-title="x">)

    assert_equal [ "a.erb:3: <span title=…>" ], self.class.attributes("a.erb", markup)
  end

  def test_a_title_in_markup_is_found_behind_an_erb_tag_and_in_the_markup_of_a_script
    assert_equal [ "a.erb:1: <p title=…>" ], self.class.attributes("a.erb", %(<p class="<%= state > 1 ? "a" : "b" %>" title="x">))
    assert_equal [ "a.js:2: <b title=…>" ], self.class.attributes("a.js", "const few = a < b;\nel.innerHTML = `<b title=\"${name}\">`;")
  end

  def test_a_title_of_a_helper_over_several_lines_is_found
    ruby = <<~ERB
      <%= link_to name, address,
            class: "btn",
            title: name %>
      <%= tag.span(
            name, "title" => name) %>
      <%= form.text_field :name, :title => "x" %>
      <%= link_to name,
            address %>
      <% registry.register "core", title: "HTMseek" %>
    ERB

    assert_equal [ 1, 4, 6 ], self.class.options("a.erb", ruby).map { it[/:(\d+):/, 1].to_i }
  end

  def test_the_short_and_the_computed_form_in_a_script_are_found
    script = <<~JS
      h('a', { href, title }, 'x');
      h('a', { title, href }, 'x');
      h('a', { ["title"]: name }, 'x');
      made['title'] = name;
      h('a', { class: title, href }, title);
      const chart = { title, rows };
    JS

    assert_equal [ 1, 2, 3, 4 ], self.class.scripted("a.js", script).map { it[/:(\d+):/, 1].to_i }.sort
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
