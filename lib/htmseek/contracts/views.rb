# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   views       - Array of View
    #   assets      - Pathname of the folder that is served from the root of the site
    #   plugin_name - "pubmed"
    module Views
      MOUNT = /export\s+(?:async\s+)?(?:function\s+|(?:const|let|var)\s+)mount\b|export\s*\{[^}]*\bmount\b/

      def test_views_go_where_there_is_a_place
        views.each do |view|
          assert_includes View::SLOTS, view.slot
          refute_empty view.title
        end
      end

      def test_views_are_named_after_the_plugin
        ids = views.map(&:id)

        assert_empty ids.reject { it.start_with?("#{plugin_name}.") }, "these must begin with #{plugin_name}."
        assert_equal ids.uniq, ids
      end

      def test_views_have_a_script_that_exports_mount
        views.map(&:script).each do |address|
          script = assets.join(address.delete_prefix("/"))

          assert_path_exists script
          assert_match MOUNT, script.read, "#{address} does not export mount"
        end
      end
    end
  end
end
