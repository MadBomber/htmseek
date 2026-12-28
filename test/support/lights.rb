# Finds the scripts that light something up in the other views, as they did before
# the search was in the address
module Lights
  # The focus of bus.js in any form, and what draws by it. element.focus() and :focus are of the browser
  NAMED = /
    import\s*\{[^}]*\bfocus\b[^}]*\} | \bstate\.focus\b | \bon\('focus' | \bemit\('focus' | [?&]focus=1 | \bexport\ function\ focus\b |
    \blighten\b | \blighting\.js
  /x

  # @param files [String] a glob
  # @param owed [Hash{String => Array<String>}] step => the files that it will clean
  def assert_only_owed_lights(files, owed)
    named, owed = Dir.glob(files, base: Rails.root).select { NAMED.match?(Rails.root.join(it).read) }, owed.values.flatten

    assert_empty named - owed, "These light something up and are not listed"
    assert_empty owed - named, "These are clean: take them off the list"
  end
end
