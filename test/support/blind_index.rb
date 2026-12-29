# An index of the vectors that finds next to nothing, and a planner that asks it. The
# graph of the real one is torn by chance, about once in ten times that hundreds of
# memories with one vector were taken back; this one gives up after the first.
module BlindIndex
  SETTINGS = { "enable_indexscan" => "on", "enable_seqscan" => "off", "enable_sort" => "off",
               "hnsw.ef_search" => 1, "hnsw.max_scan_tuples" => 1, "hnsw.iterative_scan" => "off" }.freeze

  # Within a transaction that is taken back
  #
  # @param finds [Integer] about so many memories, the nearest
  def with_blind_index(finds: 1)
    before = SETTINGS.to_h { |name, _| [ name, HTM.db.fetch("SHOW #{name}").single_value ] }
    set    = ->(values) { values.each { |name, value| HTM.db.run("SET LOCAL #{name} = #{value}") } }
    set.({ **SETTINGS, "hnsw.ef_search" => finds })
    yield.tap { set.(before) }
  end
end
