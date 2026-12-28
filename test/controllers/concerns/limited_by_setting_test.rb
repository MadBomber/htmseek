require "test_helper"

# Who counts together, and who alone
class LimitedBySettingTest < ActiveSupport::TestCase
  # Only what the concern asks of a controller
  class Asked
    include ActiveSupport::Callbacks
    define_callbacks :process

    def self.before_action(**, &block) = set_callback(:process, :before, &block)

    include LimitedBySetting

    attr_reader :stopped

    def self.cache_store = @@cache_store ||= ActiveSupport::Cache::MemoryStore.new
    def cache_store = self.class.cache_store
    def controller_path = self.class.name.demodulize.downcase
    def request = Struct.new(:remote_ip).new("10.0.0.1")
    def stop = @stopped = true
    def ask = run_callbacks(:process) { !stopped }
  end

  class First < Asked
    limit_by_setting "visitor_searches", within: 5.minutes, with: :stop, name: "together"
  end

  class Second < Asked
    limit_by_setting "visitor_searches", within: 5.minutes, with: :stop, name: "together"
  end

  class Alone < Asked
    limit_by_setting "visitor_searches", within: 5.minutes, with: :stop
  end

  setup do
    Asked.cache_store.clear
    Htmseek::Settings.set("core", "visitor_searches", 2, by: "me@example.org")
  end

  test "controllers with the same name share one count" do
    assert_equal [ true, true, false ], [ First, Second, First ].map { it.new.ask }
    assert_equal [ true, true, false ], [ Alone, Alone, Alone ].map { it.new.ask }
  end
end
