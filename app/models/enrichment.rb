# What an enricher has done for a document, or has still to do
class Enrichment < HtmseekRecord
  many_to_one :document

  states :waiting, :done, :failed
end
