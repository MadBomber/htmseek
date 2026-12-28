# The knowledge graph Htmseek::Knowledge builds once per dataset
class Api::KnowledgeController < Api::BaseController
  LARGEST_ID = 2_000_000_000

  allow_unauthenticated_access

  def meta = json(predicates: graph.predicates, precision: graph.precision, types: entity_type_counts)

  def graph_view
    json(graph.view(predicate:, min_evidence: integer_param(:min_evidence, 1, 1..50), untyped: params[:untyped] != "false",
                    limit: integer_param(:limit, 220, 20..600)))
  end

  def relations
    found = graph.relations
    found = found.select { it[:predicate] == predicate } if predicate
    json(relations: found.first(integer_param(:limit, 500, 1..4000)).map { with_names(it) }, total: found.size)
  end

  def leads = json(leads: graph.leads)

  def ego = json(graph.ego(id_param(:entity)) || refuse(404, "There is no such entity in the graph."))

  def edge
    subject, object = id_param(:subject), id_param(:object)
    json(predicate ? graph.evidence(subject, predicate, object) : graph.cooccurrence_evidence(subject, object))
  end

  def matrix = json(graph.matrix(*axes, n: integer_param(:n, 14, 4..30)))

  private
    # @return [Array(String, String)] the types of the rows and columns: what the domain has in its second and first place, unless the page asks for others
    def axes
      first, second = data.domain.placed.map(&:type)
      [ params[:rows] || second || first, params[:cols] || first ].map(&:to_s)
    end

    def graph          = Htmseek::Knowledge.for(data)
    def predicate      = params[:predicate].presence
    def id_param(name) = integer_param(name, 0, 0..LARGEST_ID)

    # @return [Array<Hash>] entity types with how many entities each has
    def entity_type_counts
      data.entities.group_by(&:type).map { |type, list| { type:, entities: list.size } }.sort_by { -it[:entities] }
    end

    # A relation with the names of its subject and object filled in
    def with_names(relation)
      { **relation, **names(relation, :subject), **names(relation, :object) }
    end

    # @param role [Symbol] :subject or :object
    def names(relation, role)
      name, type = data.entity(relation[role]).to_h.values_at(:name, :type)
      { "#{role}_name": name, "#{role}_type": type }
    end
end
