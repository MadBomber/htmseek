# What the jobs are called on the page. One that is not here has the name of its class.
module JobBoard::Names
  JOBS = {
    "TickJob"               => "Read the sources that are due",
    "FindEnrichingJob"      => "Look for documents to ask the enrichers about",
    "SweepJob"              => "Look for steps that got lost",
    "ReadSourceJob"         => "Read a source",
    "ForgetLossesJob"       => "Take for gone what a source has lost",
    "ImportNextDocumentJob" => "Store documents",
    "EnrichJob"             => "Ask an enricher"
  }.freeze

  module_function

  # @param job [String] a class
  # @param step [String, nil] name of the step it is
  # @param titles [Pipeline::Titles]
  # @return [String]
  def of(job, step, titles) = step ? titles[step] : JOBS.fetch(job, job.demodulize)
end
