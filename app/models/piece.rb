# Which memory holds a part of a version. From a memory to its document one
# always goes through these: a memory may belong to several.
class Piece < HtmseekRecord
  many_to_one :version
end
