require "test_helper"

# H16: what people who are no administrators are told of a place
class SourcePlaceTest < ActiveSupport::TestCase
  test "a path is told by its last part, an address without query and userinfo, a word as it is" do
    names = [ "/srv/private/notes/", "C:\\vault\\notes", "https://me:secret@example.org/a/page.html?token=1#top", "sub/file.md", "main" ].map { Source::Place.name_of(it) }
    assert_equal [ "notes", "notes", "example.org/a/page.html", "file.md", "main" ], names
  end

  test "it is called what the plugin calls it, and taken out of what went wrong" do
    place = Source::Place.new("/srv/private/notes", "Folder")
    assert_equal "Folder: notes", place.short
    assert_equal "There is no folder notes", place.hide_in("There is no folder /srv/private/notes")
    assert_equal "", Source::Place.new("").hide_in(nil)
  end
end
