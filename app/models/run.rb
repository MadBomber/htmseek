# One run of a job in the background, written down when it was over (Run::Recorder). A job that is tried
# again later has a run for each time.
#
# job     - its class, for a step of HTM that of HTM's job
# step    - "store", one of Htmseek::Memory::Steps::ALL or "enricher:<name>"; nil: it is no step of a document
# about   - what it worked on: "nodes", "documents" or "readings" => numbers, of which some may be gone since
# outcome - done, again: it did not work and is tried again later, or failed
# seconds - how long it took, without the time it waited
class Run < HtmseekRecord
  SLICE = 5_000 # rows cleared at once

  OUTCOMES = %w[done again failed].freeze

  dataset_module do
    # @param times [Range<Time>]
    def between(times) = where(finished_at: times)
  end

  class << self
    # @param span [Run::Span]
    # @return [Hash{Time => Hash{String => Integer}}] each time of the span => one of OUTCOMES => how many
    def by_time(span)
      starts = span.starts
      place  = Sequel.function(:width_bucket, :finished_at, Sequel.cast(Sequel.pg_array(starts, :timestamptz), "timestamptz[]"))
      found  = between(span.first..).group_and_count(place.as(:place), :outcome).naked.all.group_by { it[:place] }
      starts.each.with_index(1).to_h { |start, at| [ start, found.fetch(at, []).to_h { it.values_at(:outcome, :count) } ] }
    end

    # Of what was done. The time of a job that had several things to do is shared among them.
    #
    # @param span [Run::Span]
    # @return [Hash{String => Float}] step => seconds that half of them stayed below
    def median_by_step(span)
      each   = Sequel.function(:greatest, 1, Sequel.function(:jsonb_array_length, Sequel.lit("coalesce(about->'nodes', about->'documents', '[]')")))
      median = Sequel.function(:percentile_cont, 0.5).within_group(Sequel[:seconds] / each)
      between(span.first..).where(outcome: "done").exclude(step: nil).group(:step).select_hash(:step, median.as(:median))
    end

    # @return [Time, nil] when the first was written down
    def since = min(:finished_at)

    # @param before [Time]
    # @return [Integer] how many were cleared
    def clear_old(before = Htmseek::Settings.get("core", "runs_kept_days").days.ago)
      old = where { finished_at < before }.select(:id).limit(SLICE)
      cleared = 0
      while (count = where(id: old).delete).positive?
        cleared += count
      end
      cleared
    end
  end

  # @param kind [String] "nodes", "documents" or "readings"
  # @return [Array<Integer>]
  def numbers(kind) = about.to_h.fetch(kind, []).to_a
end
