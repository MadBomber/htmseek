source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4", ">= 8.1.4.1"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use sqlite3 as the database for Active Record
# Built from source: the precompiled one does not load in a preview Ruby
gem "sqlite3", ">= 2.1", force_ruby_platform: true
gem "nokogiri", force_ruby_platform: true # for the same reason
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"

# Limits the size of all headers of an answer; lib/htmseek/http relies on it
gem "net-http", ">= 0.11.1"
# Use JavaScript with ESM import maps [https://github.com/rails/importmap-rails]
gem "importmap-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ windows jruby ]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# The memory. Gemfile.local takes it from the sibling checkout. HTMseek needs
# what is on develop, not yet in a release.
gem "htm", **(ENV["HTMSEEK_HTM_PATH"] ? { path: ENV["HTMSEEK_HTM_PATH"] } : { github: "MadBomber/htm", branch: "develop" })
gem "ruby_llm", "< 2.3" # its claude_code provider cannot log in on macOS

# The robots
gem "robot_lab"
gem "robot_lab-audit"   # a log of every robot run, in SQLite
gem "robot_lab-durable" # what the robots learn, kept in HTM
gem "robot_lab-web"     # robot events for the browser

gem "vega" # Vega, Vega-Lite and Vega-Embed, served from the gem: no CDN

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[ mri windows ], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # Omakase Ruby styling [https://github.com/rails/rubocop-rails-omakase/]
  gem "rubocop-rails-omakase", require: false
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"
end

group :test do
  gem "minitest", "~> 6.0" # its own `minitest` command is what the quality gate runs
  gem "minitest-mock" # stub, which left minitest in 6
  gem "webmock"
  # Runs the test files a change can affect; before 0.0.4 a changed constant could select too little
  gem "minitest-changed", ">= 0.0.4", require: false
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "selenium-webdriver"
end

# The plugins: each is a gem of its own, in a group that Rails does not require. Htmseek::Plugins loads
# them (config/application.rb), so that HTMSEEK_PLUGINS can leave any of them out.
group :plugins do
  gem "htmseek-web", github: "MadBomber/htmseek-web", branch: "main"
end

# An installation's own plugins that are gems: Gemfile.plugins, which is not tracked, with lines such as
#   gem "htmseek-shed", github: "somebody/htmseek-shed"
# What Bundler resolves is then written beside it, begun as a copy of the lock of this file, which stays as
# it came. See docs/managing/plugins.md
own = File.expand_path("Gemfile.plugins", __dir__)
if File.exist?(own)
  require "fileutils"
  came, kept = "#{Bundler.default_gemfile}.lock", "#{Bundler.default_gemfile}.plugins.lock"
  FileUtils.cp(came, kept) if File.exist?(came) && !File.exist?(kept)
  lockfile kept
  group(:plugins) { eval_gemfile own }
end
