# Writes into a namespace as the htm command does: the library calls that htm-cli makes for remember, files load,
# forget and restore, with every step done before they return. The models are made up.
module HtmCommand
  ROLES = %i[embedding_generator tag_extractor proposition_extractor entity_extractor].freeze
  TABLES = %i[nodes file_sources tags entities].freeze # that have a namespace

  # @param namespace [String]
  # @yieldparam htm [HTM]
  def htm(namespace, config: HTM.config)
    before = [ config.entity.enabled, config.proposition.enabled ]
    config.entity.enabled = config.proposition.enabled = true
    made_up { yield HTM.new(robot_name: "HTM CLI", namespace:) }
  ensure
    config.entity.enabled, config.proposition.enabled = before
  end

  # The models answer while the block runs, and each call is written down
  def made_up(config: HTM.config)
    before = ROLES.index_with { config.public_send(it) }
    ROLES.each { |role| config.public_send(:"#{role}=", ->(text, *) { calls << role; said(role, text) }) }
    yield
  ensure
    before.each { |role, model| config.public_send(:"#{role}=", model) }
  end

  # @return [Array<Symbol>] of ROLES
  def calls = @calls ||= []

  # @param files [Hash{String => String}] name => text
  # @return [String] a folder with these
  def folder(files)
    (@folders ||= []) << Dir.mktmpdir
    files.each { |name, text| File.write(File.join(@folders.last, name), text) }
    @folders.last
  end

  # @return [Hash{Symbol => Array<Hash>}] every row that is the namespace's, and what hangs on its memories
  def rows(namespace)
    own  = TABLES.to_h { [ it, HTM.db[it].where(namespace:).order(:id).all ] }
    ids  = own[:nodes].pluck(:id)
    hang = { node_tags: :node_id, node_entities: :node_id, node_links: :from_node_id, node_relationships: :source_id, robot_nodes: :node_id, step_failures: :node_id }
    own.merge(hang.to_h { |table, column| [ table, HTM.db[table].where(column => ids).order(column).all.sort_by(&:inspect) ] })
  end

  private
    def said(role, text)
      case role
      when :embedding_generator   then Array.new(8) { |at| (text.sum * (at + 1) % 97) / 97.0 }
      when :tag_extractor         then [ "garden:#{text[/fern|pump|spade/i]&.downcase || "other"}" ]
      when :proposition_extractor then [ "It was written down that #{text.squish.delete("#")[0, 60].strip} is so" ]
      else text.include?("Ann Lee") ? [ { "name" => "Ann Lee", "type" => "person", "text" => "Ann Lee" } ] : []
      end
    end
end
