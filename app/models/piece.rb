# Which memory holds a part of a version. From a memory to its document one
# always goes through these: a memory may belong to several.
class Piece < HtmseekRecord
  many_to_one :version

  # Writes down which memory holds a part of a version; another may have held it before
  def self.note(version_id:, position:, node_id:)
    dataset.insert_conflict(target: %i[version_id position], update: { node_id: }).insert(version_id:, position:, node_id:)
  end
end
