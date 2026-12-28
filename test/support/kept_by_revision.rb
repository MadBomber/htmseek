# Forgets all that is kept by the revision of a collection, whoever keeps it: the core or a
# plugin. The fixture gives out the same ids and revisions again, and so does a test that is
# taken back, so that a later test would get what an earlier one had read.
module KeptByRevision
  USED = Queue.new # tests have threads of their own

  def at(revision) = super.tap { USED << self }

  # @return [void]
  def self.forget!
    USED.pop.instance_variable_set(:@now, nil) until USED.empty?
  end
end

Htmseek::ResultSet::Asking::Kept.prepend(KeptByRevision)
