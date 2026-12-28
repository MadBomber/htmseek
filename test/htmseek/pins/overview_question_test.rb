# frozen_string_literal: true

require_relative "../../support/offered_questions"

class OverviewQuestionPinTest < Minitest::Test
  include OfferedQuestions

  def domain = Htmseek::Ward::DOMAIN
end
