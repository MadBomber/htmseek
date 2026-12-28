# frozen_string_literal: true

module Htmseek
  module Crew
    # Questions to start from: the forms of the domain (Htmseek::QuestionForm), filled
    # with what the documents name. One is offered only when the documents that name what
    # it asks about also name something that could be the answer.
    class Starters
      EACH    = 3 # questions of one form
      TOLD_OF = 2 # documents that must have both, unless there is only one

      # @param data [Dataset]
      def initialize(data) = @data = data

      # @return [Array<Hash>] text:, articles: how many have something about it; the first of each form come first
      def to_a
        first, *others = @data.domain.questions.map { filled(it) }
        first.to_a.zip(*others).then { |rows| rows.flatten + others.flat_map { it.drop(rows.size) } }.compact.uniq { it[:text] }
      end

      # @param form [QuestionForm]
      # @return [Array<Hash>] the names in the most documents first
      def filled(form)
        answered = of_type(form.answers).flat_map(&:article_ids).to_set
        found    = of_type(form.asks).map { [ it.name, it.article_ids.count { |id| answered.include?(id) } ] }
        found.select { |_name, count| count >= enough }.min_by(EACH) { |name, count| [ -count, name ] }.map { |name, articles| { text: form.text.sub("%s") { name }, articles: } }
      end

      private

      def enough = @data.articles.size.clamp(1, TOLD_OF)
      def of_type(type) = @data.entities.select { it.type == type }
    end
  end
end
