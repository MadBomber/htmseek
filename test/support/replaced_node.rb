# frozen_string_literal: true

require "selenium-webdriver"

# A part of the page that was replaced while a test looked at it. Chrome mostly says so ("stale element reference"),
# and Capybara looks again. Now and then it only says "unknown error: ... Node with given id does not belong to the
# document", for the same thing, and Capybara gives up at once. So that one is given the name that it should have.
module ReplacedNode
  SAYS = "does not belong to the document"

  # @return [Selenium::WebDriver::Error::WebDriverError, nil]
  def error = ReplacedNode.named(super)

  # @param error [Exception, nil]
  # @return [Exception, nil] the same, or for a replaced part of the page the error that Capybara knows
  def self.named(error)
    return error unless error.instance_of?(Selenium::WebDriver::Error::UnknownError) && error.message.include?(SAYS)

    Selenium::WebDriver::Error::StaleElementReferenceError.new(error.message).tap { it.set_backtrace(error.backtrace) }
  end

  Selenium::WebDriver::Remote::Response.prepend(self)
end
