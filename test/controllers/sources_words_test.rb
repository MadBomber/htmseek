require "test_helper"
require "support/shelves"

# H16: the words on the pages of the sources
class SourcesWordsTest < ActionDispatch::IntegrationTest
  include Shelves

  PATH = "/srv/private/notes".freeze

  setup do
    sign_in
    @collection = make_collection("Sleep")
    @source     = attach_shelf
  end

  def sign_in_as_somebody
    User.create!(email_address: "other@example.org", password: "long enough", admin: false)
    post session_path, params: { email_address: "other@example.org", password: "long enough" }
  end

  # A visitor's place is not a word: it is put past the check, as a folder would be
  def somewhere_private = Source.where(id: @source.id).update(where: PATH)

  test "what is wrong with a place begins with what the plugin calls it" do
    label = @source.plugin.about.where_label
    post collection_sources_path(@collection), params: { source: { kind: "shelf", name: "Odd", where: "two words", every_minutes: 1440 } }

    assert_response :unprocessable_content
    assert_select ".errors li", "#{label}: The name of a shelf is one word"
    assert_select ".errors li", text: /\AWhere/, count: 0
  end

  test "a setting is called by its title, else by its key" do
    section = Htmseek::Settings.find("shelf")
    titled  = section.with(keys: section.keys.map { it.key == "dusty" ? it.with(title: "Read dusty books too", per_source: true) : it })
    find    = Htmseek::Settings.method(:find)
    Htmseek::Settings.stub(:find, ->(name, *more) { name == "shelf" ? titled : find.call(name, *more) }) { get edit_collection_source_path(@collection, @source) }

    assert_select "label[for=source_own_settings_dusty]", "Read dusty books too"
    assert_select "label[for=source_own_settings_when_deleted]", "When deleted"
  end

  test "its page leads to its documents in the search" do
    put(ferns: "Ferns like shade.")
    read
    get collection_source_path(@collection, @source)
    assert_select "a[href=?]", "#{collection_path(@collection)}#/search/results?f=facet.source.#{@source.id}", "1"
  end

  # @return [void] 60 files without text, and behind them two folders that may not be read
  def refuse_many
    now     = Time.current
    skipped = (1..60).map { Htmseek::Reading::Refused.new(key: "#{PATH}/scan#{it}.pdf", what: "skip", reason: "no text in it", next_try_at: now + 1.day) }
    doubted = %w[old/ older/].map { Htmseek::Reading::Refused.new(key: it, what: "doubt", reason: "#{PATH}/#{it} may not be read") }
    Refusal.note(@source.id, doubted, now: now - 2.days)
    Refusal.note(@source.id, skipped, now:)
    somewhere_private
  end

  test "what is in doubt comes first among thousands, with how many there are of each kind and since when" do
    refuse_many
    in_doubt = %w[old/ older/].map { Htmseek::Entry.new(key: it, doubt: "#{PATH}/#{it} may not be read") }
    Source[@source.id].add_reading({}).take(Htmseek::Listing.new(entries: in_doubt, complete: false))
    get collection_source_path(@collection, @source)

    assert_select "#refused h2", "62 documents not taken"
    assert_select "#refused p", /60 nothing to keep and 2 in doubt/
    assert_select "#refused tbody tr", Htmseek::Settings.get("core", "failures_shown")
    assert_select "#refused tbody tr:nth-child(-n+2) td:last-child", /in doubt since 2 days ago/, 2
    assert_select ".doubt", /2 entries in doubt since 2 days ago \([^)]+\): old\/ and 1 other, .*may not be read\. What is in doubt is not taken for deleted/, 1
    # the exact time is the tooltip of "2 days ago", and stands in its text, unseen, for who has no mouse: no stop of the Tab key in every row
    assert_select "time[tabindex]", 0
    assert_select("time[data-tip]", minimum: 3) { |times| times.each { assert_equal " (#{it["data-tip"]})", it.at_css("span.sr")&.text } }
    get collection_sources_path(@collection)
    assert_select "#source_#{@source.id} .doubt", /2 entries in doubt/
  end

  test "who is no administrator sees the own name of what was not taken, and no path in the reason" do
    refuse_many
    sign_in_as_somebody
    get collection_source_path(@collection, @source)

    assert_not response.body.include?(PATH), "the path is on the page"
    assert_select "#refused td", "scan1.pdf"
    assert_select "#refused td", "In doubt: old may not be read"
    assert_select "header p", /Name of the shelf: notes/
  end

  test "a document that failed is named to others by its own name, in a reading that is old too, and on the Jobs page" do
    page = "https://me:secret@site.example/list?page=2&sid=abc"
    @source.add_reading({}).tap(&:start).send(:finish, found: 1, failed: 1, error: "#{page}: It answered 500")
    [ collection_sources_path(@collection), collection_source_path(@collection, @source) ].each { |path| get(path) and assert(response.body.include?("sid=abc"), path) }

    sign_in_as_somebody
    [ collection_sources_path(@collection), collection_source_path(@collection, @source) ].each do |path|
      get path
      assert_not response.body.match?(/sid=abc|secret/), path
      assert_select "td", /1 could not be read \(site\.example\/list: It answered 500\)/
    end
    assert_equal "Errno::EACCES: Permission denied @ rb_sysopen - a.md", JobsController.helpers.job_message("Errno::EACCES: Permission denied @ rb_sysopen - /srv/private/a.md")
  end

  test "only an administrator sees the full place, on every page and in what went wrong" do
    @source.add_reading({}).fail_with("There is no folder #{PATH}")
    somewhere_private
    pages = [ collection_sources_path(@collection), collection_source_path(@collection, @source) ]
    pages.each { |page| get(page) and assert(response.body.include?(PATH), page) }

    sign_in_as_somebody
    pages.each { |page| get(page) and assert_not(response.body.include?(PATH), page) }
    assert_response :success
  end
end
