# Scripts come from here only, and none is made from text. Vega would do that;
# public/js/charts.js gives it an interpreter instead (vega-interpreter, config/importmap.rb). The nonce is for the import map.
Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src     :self
    policy.script_src      :self
    policy.style_src       :self, :unsafe_inline
    policy.img_src         :self, :data, :blob
    policy.font_src        :self
    policy.connect_src     :self
    policy.object_src      :none
    policy.base_uri        :none
    policy.form_action     :self
    policy.frame_ancestors :none
  end

  config.content_security_policy_nonce_generator  = ->(_request) { SecureRandom.base64(16) }
  config.content_security_policy_nonce_directives = %w[script-src]
  config.action_dispatch.default_headers["Referrer-Policy"] = "same-origin"
end
