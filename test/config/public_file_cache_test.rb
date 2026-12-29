require "test_helper"

# public/js and public/css have no digest in their names, so a browser must
# ask whether a file has changed instead of keeping the copy it has. That
# holds while developing too: an edited script has to be seen at the next
# load, without a reload by hand.
class PublicFileCacheTest < ActiveSupport::TestCase
  %w[development production].each do |environment|
    test "#{environment} sends no-cache for public files" do
      config = Rails.root.join("config/environments/#{environment}.rb").read

      assert_match(/config\.public_file_server\.headers = \{ "cache-control" => "public, no-cache" \}/, config)
    end
  end
end
