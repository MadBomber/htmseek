# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   views       - Array of View
    #   assets      - Pathname of the folder that is served from the root of the site
    #   plugin_name - "pubmed"
    module Views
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

      def test_assets_are_all_below_the_plugin_s_own_name
        assert_empty Registry::Plugin.astray([ Pathname(assets) ], plugin_name), "these must be in plugins/#{plugin_name}/"
      end

      def test_views_have_a_script_that_exports_mount
        views.map(&:script).each do |address|
          script = assets.join(address.delete_prefix("/"))

          assert_path_exists script
          assert_includes Exports.of(script.read), "mount", "#{address} does not export mount"
        end
      end
    end
  end
end
