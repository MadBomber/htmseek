# What the pages say about the work that waits in a collection
module PipelineHelper
  # @param report [Pipeline::Report]
  # @return [String] how long the models will be at it, as far as anybody knows
  def time_left(report)
    left = report.left
    left ? "All of it will take about #{distance_of_time_in_words(left).delete_prefix("about ")}." : "How long all of it will take is not known yet."
  end
end
