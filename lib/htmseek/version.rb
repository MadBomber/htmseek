# frozen_string_literal: true

module Htmseek
  # HTMseek's 0.x is that of the htm gem it runs on, and a plugin gem's 0.x is
  # HTMseek's. The third number is each one's own.
  VERSION = "0.4.0"

  # The line of versions that belong together, "0.4" of "0.4.2"
  def self.line(version) = version.to_s.split(".").first(2).join(".")
end
