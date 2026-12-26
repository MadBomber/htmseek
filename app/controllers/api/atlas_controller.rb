# What every view needs: names for the palette, and how much there is
class Api::AtlasController < Api::BaseController
  allow_unauthenticated_access except: :reload

  # Everything that has a name. weight: articles it is in.
  def names
    json(topics + articles + entities + tags)
  end

  def status
    json(database: HTM.config.actual_database_name, read_at: data.read_at.iso8601, articles: data.articles.size,
         propositions: data.propositions.size, entities: data.entities.size, tags: data.tags.size,
         mesh_tags: data.tags.count(&:mesh), topics: data.topics.map(&:to_h))
  end

  # Reads the database again, after something else changed it
  def reload = json(read_at: Atlas::Dataset.reload!.read_at.iso8601)

  def overview = json(Atlas::Overview.build(data))

  private
    def topics
      data.topics.map { { kind: "topic", id: it.id, name: it.name, weight: it.article_ids.size, articles: it.article_ids, note: "topic of #{it.article_ids.size}" } }
    end

    def articles
      data.articles.map { { kind: "article", id: it.id, name: it.title, weight: 1, note: [ it.year, it.journal ].compact.join(", "), also: [ it.pmid, *it.authors ].compact } }
    end

    def entities
      data.entities.map { { kind: "entity", id: it.id, name: it.name, weight: it.article_ids.size, note: it.type.tr("_", " "), also: it.aliases } }
    end

    def tags
      data.tags.map { { kind: "tag", id: it.id, name: it.label, weight: it.article_ids.size, note: it.mesh ? "MeSH" : "tag", also: [ it.name ] } }
    end
end
