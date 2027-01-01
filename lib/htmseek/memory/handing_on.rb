# frozen_string_literal: true

require_relative "originals"

module Htmseek
  module Memory
    # Gives the copies of memories what HTM has worked out of the originals, so that no model is asked for it
    # again: vectors, tags, names and propositions. What HTM had not done, or did with another model or for
    # another domain, is not stamped as done, and is asked for like a step of any document.
    #
    # It only reads the originals. It comes after a document was stored and before its steps are asked for,
    # and can be done again.
    class HandingOn
      STEPS = %i[tags propositions entities].freeze

      # What HTM has of the originals
      #
      # nodes - Array of Hash, their rows
      # tags  - Array of [id, name]
      # names - Array of Hash: node_id:, name:, entity_type:, surface_text:, role: and confidence:
      # said  - Array of Hash: the rows of their propositions, with from: the original
      Known = Data.define(:nodes, :tags, :names, :said) do
        # @param step [Symbol]
        # @return [Array] what each original says of a step that was done; nil in it: not done
        def stamps(step) = nodes.map { it[:metadata].to_h.dig(HTM::EnrichmentStamp::KEY, step.to_s) }

        # @param step [Symbol]
        # @param domain [Array<String>, nil] names of profiles; nil: any will do
        # @return [Boolean] whether it was done with all of them
        def done?(step, domain = nil) = stamps(step).all? { |stamp| stamp && (domain.nil? || (stamp.is_a?(Hash) && stamp["domain"] == domain)) }
      end

      # @param document [::Document]
      # @return [HandingOn, nil] nil when it is no copy
      def self.for(document) = (new(document) if document.kind == Core::Memories::KIND)

      # @param document [::Document] that is stored
      def initialize(document)
        @document = document
        @place    = ::Source[document.scope_source_id].where
      end

      # Not when the original is another by now: then the next reading brings its text
      #
      # @return [void]
      def call
        found = Originals.new(@place).of(@document.key)
        return unless found && ::Version.digest(found.text) == @document.current_version&.digest

        known = known_of(found.ids)
        Store.new(@document.collection).alone { give(known) }
      end

      private

      def known_of(ids)
        HTM.with_namespace(@place) do
          Known.new(nodes: HTM::Models::Node.where(id: ids).order(:chunk_position, :id).naked.all, tags: tags_of(ids), names: names_of(ids), said: said_by(ids))
        end
      end

      def tags_of(ids)
        HTM::Models::NodeTag.where(node_id: ids).join(:tags, id: :tag_id).order(:node_id, :name).select_map([ :node_id, Sequel[:tags][:name] ])
      end

      # Each by the name that stands for it now
      def names_of(ids)
        HTM::Models::NodeEntity.where(node_id: ids).order(:id).all.map do |mention|
          entity = HTM::Models::Entity.with_deleted.first(id: mention.entity_id).canonical
          { **mention.values.slice(:node_id, :surface_text, :role, :confidence), **entity.values.slice(:name, :entity_type) }
        end
      end

      def said_by(ids)
        links = HTM::Models::NodeLink.proposition_ids.where(to_node_id: ids).order(:from_node_id).select_map(%i[from_node_id to_node_id])
        rows  = HTM::Models::Node.where(id: links.map(&:first)).naked.as_hash(:id)
        links.filter_map { |id, from| { **rows[id], from: } if rows.key?(id) }
      end

      # @param known [Known]
      def give(known)
        pieces = HTM::Models::Node.where(id: @document.node_ids).order(:id).all
        return if pieces.empty? # it was forgotten meanwhile

        homes = homes_of(known.nodes, pieces)
        pieces.each { |piece| known.nodes.find { it[:content].strip == piece.content.strip }&.then { give_vector(piece.id, it) } }
        give_tags(known.tags, homes)
        give_names(known.names, homes)
        give_propositions(known, homes)
        stamp(known, pieces)
      end

      # A document may be cut in other places than the original was
      #
      # @return [Hash{Integer => HTM::Models::Node}] original => the piece that it is in, or that it begins in
      def homes_of(nodes, pieces)
        nodes.to_h do |node|
          text = node[:content].strip
          [ node[:id], pieces.find { it.content.include?(text) } || pieces.find { it.content.include?(text[0, 100]) } || pieces.first ]
        end
      end

      # @param node_id [Integer] that gets it
      # @param row [Hash] of a memory with the same text
      def give_vector(node_id, row)
        profile = HTM::EmbeddingProfile.current
        made    = row[:metadata].to_h.dig(HTM::EnrichmentStamp::KEY, HTM::EmbeddingProfile::STAMP.to_s)
        return unless row[:embedding] && made.is_a?(Hash) && made.slice(*profile.keys) == profile

        HTM::Models::Node.where(id: node_id, embedding: nil).update(row.slice(:embedding, :embedding_dimension)).positive? && HTM::EmbeddingProfile.record(node_id)
      end

      # Also those that somebody gave by hand, whatever the domain
      def give_tags(tags, homes)
        tags.group_by { |id, _| homes.fetch(id).id }.each do |node_id, rows|
          names = FreeTags.without(rows.map(&:last).uniq)
          HTM::Models::NodeTag.link_names(node_id:, names:)
          HTM::TagVocabulary.link(names)
        end
      end

      def give_names(names, homes)
        names.select { HTM::EntityService.known_type?(it[:entity_type]) }.each do |row|
          piece   = homes.fetch(row[:node_id])
          surface = row[:surface_text]
          offsets = HTM::EntityText.locate(piece.content, surface)
          HTM::Models::NodeEntity.link(node_id: piece.id, entity_id: entity(row).id, surface_text: surface, **offsets, **row.slice(:role, :confidence).compact)
        end
      end

      # By the same name only. HTM's own search also takes names that are alike, and asks a model when there are several
      def entity(row)
        name, type = row.values_at(:name, :entity_type)
        model = HTM::Models::Entity
        model.matched(name, type:) || HTM.db.transaction(savepoint: true) { model.create(name:, entity_type: type) }
      rescue Sequel::UniqueConstraintViolation
        model.matched(name, type:) or raise
      end

      def give_propositions(known, homes)
        known.said.each do |row|
          source   = homes.fetch(row[:from])
          robot_id = HTM::Models::RobotNode.where(node_id: source.id).get(:robot_id) or next
          speaker  = row[:metadata].to_h["speaker"]
          HTM::Jobs::GeneratePropositionsJob.store_proposition(row[:content], source:, robot_id:, speaker:) { give_vector(it.id, row) }
        end
      end

      def stamp(known, pieces)
        ids    = pieces.map(&:id)
        domain = HTM::Domain.active.names
        done   = { tags: known.done?(:tags, domain), propositions: known.done?(:propositions), entities: known.done?(:entities, domain) }
        STEPS.select { done.fetch(it) }.each { HTM::EnrichmentStamp.mark(ids, it) }
        pieces.each do |piece|
          HTM::TagPropagation.to_propositions(piece.id)
          HTM::EntityPropagation.to_propositions(piece)
        end
      end
    end
  end
end
