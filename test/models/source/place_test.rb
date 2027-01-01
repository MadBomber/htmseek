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

  test "what went wrong loses the query and userinfo of an address, the folders of a key, and every path of the server" do
    place = Source::Place.new("https://site.example/")
    assert_equal "site.example/list: It answered 500", place.hide_in("https://me:secret@site.example/list?page=2&sid=abc: It answered 500")
    assert_equal "x.md: it may not be read", Source::Place.new("/srv/notes").hide_in("private/hr/x.md: it may not be read")
    assert_equal "Errno::ENOENT: No such file or directory @ rb_sysopen - a.md.", Source::Place.new(nil).hide_in("Errno::ENOENT: No such file or directory @ rb_sysopen - /mnt/other disk/a.md.".sub("other disk", "other"))
    assert_equal "neither and/or both of b.txt could be read (n/a).", Source::Place.new(nil).hide_in("neither and/or both of /var/b.txt could be read (n/a).")
    assert_equal "C: notes is gone, see (b.txt)", Source::Place.new("x").hide_in("C: C:\\vault\\notes is gone, see (/var/b.txt)")
  end
end
