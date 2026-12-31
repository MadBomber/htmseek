# A rate limit whose number is a setting of the core. Rails' rate_limit takes its
# number when the class is loaded; this one reads it at each request.
module LimitedBySetting
  extend ActiveSupport::Concern

  class_methods do
    # @param key [String] of the section "core": how many requests of one address
    # @param within [ActiveSupport::Duration]
    # @param with [Proc, Symbol] what happens to one too many
    # @param name [String, nil] of the count: controllers that give the same one share it; nil: the controller has its own
    # @param options of before_action, such as only: and unless:
    def limit_by_setting(key, within:, with:, name: nil, **options)
      before_action(**options) { limit_requests(key, within:, with:, **{ name: }.compact) }
    end
  end

  private
    def limit_requests(key, within:, with:, name: controller_path)
      count = cache_store.increment([ "rate-limit", name, key, request.remote_ip ].join(":"), 1, expires_in: within)
      return unless count && count > Htmseek::Settings.get("core", key)

      with.is_a?(Symbol) ? send(with) : instance_exec(&with)
    end
end
