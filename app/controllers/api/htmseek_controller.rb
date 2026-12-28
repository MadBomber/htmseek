# What every view needs: names for the palette, and how much there is
class Api::HtmseekController < Api::BaseController
  allow_unauthenticated_access except: :reload

  # Everything that has a name. weight: articles it is in.
  def names
    json(topics + articles + entities + tags)
  end

  def status
    tags = data.tags
    json(database: HTM.config.actual_database_name, read_at: data.read_at.iso8601, articles: data.articles.size,
         propositions: data.propositions.size, entities: data.entities.size, tags: tags.size,
         vocabulary_tags: tags.count(&:vocabulary), topics: data.topics.map(&:to_h))
  end

  # Reads the database again, after something else changed it
  def reload
    collection.changed!
    json(read_at: Htmseek::Dataset.reload!(collection).read_at.iso8601)
  end

  def overview = json(Htmseek::Overview.build(data))

  private
    def topics
      data.topics.map do
        ids   = it.article_ids
        count = ids.size
        { kind: "topic", id: it.id, name: it.name, weight: count, articles: ids, note: "topic of #{count}" }
      end
    end

    def articles
      data.articles.map { { kind: "article", id: it.id, name: it.title, weight: 1, note: [ it.year, it.venue ].compact.join(", "), also: [ it.key, *it.authors ] } }
    end

    def entities
      data.entities.map { { kind: "entity", id: it.id, name: it.name, weight: it.article_ids.size, note: it.type.tr("_", " "), also: it.aliases } }
    end

    def tags
      titles = data.vocabularies.to_h { it.to_h.values_at(:name, :title) }
      data.tags.map { { kind: "tag", id: it.id, name: it.label, weight: it.article_ids.size, note: titles.fetch(it.vocabulary) { |name| name || "tag" }, also: [ it.name ] } }
    end
end
