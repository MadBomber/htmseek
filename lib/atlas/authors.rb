# frozen_string_literal: true

require "did_you_mean"
require_relative "observatory/people"

module Atlas
  # Finds articles by who wrote them or where the authors work, and says what
  # those articles are about. It works on names alone, without HTM or a model.
  #
  # PubMed has no list of institutions, only what each author wrote, in many
  # spellings. So a search takes every affiliation that has all of the words.
  class Authors
    # spellings: every form of the name. places: article id => affiliations given there
    Person = Data.define(:name, :spellings, :article_ids, :places)
    # What a search found. words: those looked for, corrected when nothing had the typed ones
    Found  = Data.define(:words, :corrected, :people, :places) do
      def none? = people.empty? && places.empty?
    end

    SMALL   = %w[a an and at for in of the].freeze
    LISTED  = 60 # authors at most in an answer
    GUESSES = 4  # corrections tried for one word

    # @param text [String]
    # @return [Array<String>] its words in small letters, without accents and marks
    def self.words(text) = text.unicode_normalize(:nfd).gsub(/\p{Mn}|(?<=\p{L})['’](?=\p{L})/, "").downcase.scan(/[[:alnum:]]+/)

    # @param data [Dataset]
    def initialize(data)
      @data   = data
      @people = people
      @names  = @people.to_h { [ it, it.spellings.map { |name| name_words(name) } ] }
      @texts  = @people.flat_map { it.places.values.flatten }.uniq.to_h { [ it, self.class.words(it) ] }
    end

    # @param query [String]
    # @return [Found] whole words first, then beginnings of words, then words spelled alike
    def find(query)
      words = self.class.words(query).then { |all| (all - SMALL).then { it.empty? ? all : it } }
      return Found.new(words:, corrected: false, people: [], places: []) if words.empty?

      exact = match(words)
      return exact unless exact.none?

      guesses(words).map { match(it, corrected: true) }.reject(&:none?).max_by { found_articles(it).size } || exact
    end

    # What the page shows for a search
    #
    # @param query [String]
    # @param name [String, nil] one of the authors found; without it the page opens on the
    #   institution if there is one, else on the author with the most articles
    # @return [Hash]
    def answer(query, name: nil)
      found  = find(query)
      listed = found.people.sort_by { [ -it.article_ids.size, it.name ] }
      chosen = name ? @people.find { it.spellings.include?(name) } : (listed.first if found.places.empty?)
      {
        query:, words: found.words.join(" "), corrected: found.corrected,
        institution: (institution_brief(found) if found.places.any?), authors: listed.first(LISTED).map { brief(it) }, authors_found: listed.size,
        shown: if chosen then person(chosen) elsif found.places.any? then institution(found) end
      }
    end

    # @return [Integer] articles by an author or from an institution of that name, spelled as typed
    def count(query)
      words = self.class.words(query) - SMALL
      words.empty? ? 0 : found_articles(matching(words, :==)).size
    end

    # What articles are about: what they name often and others seldom
    #
    # @param ids [Array<Integer>] articles
    # @return [Hash] topics:, entities:, tags: each with the number of these articles
    def interests(ids, limit: 12)
      articles = ids.map { @data.article(it) }
      mesh     = articles.flat_map(&:tag_ids).select { @data.tag(it).mesh }
      {
        topics: articles.map(&:topic).tally.filter_map { |id, count| @data.topic(id)&.then { { id:, name: it.name, articles: count } } }.sort_by { -it[:articles] },
        entities: telling(articles.flat_map(&:entity_ids), sentences(articles), limit) { @data.entity(it) }.map { |it, articles| { id: it.id, name: it.name, type: it.type, articles: } },
        tags: telling(mesh, {}, limit) { @data.tag(it) }.map { |it, articles| { id: it.id, name: it.label, articles: } }
      }
    end

    private

    def people
      person = Observatory::People.persons(@data.articles.map(&:authors))
      found  = Hash.new { |hash, name| hash[name] = { spellings: [], article_ids: [], places: {} } }
      @data.articles.each do |article|
        article.authors.uniq.each do |name|
          one = found[person[name]]
          one[:spellings] |= [ name ]
          one[:article_ids] |= [ article.id ]
          places = Array(article.affiliations[name])
          one[:places][article.id] = one[:places].fetch(article.id, []) | places if places.any?
        end
      end
      found.map { |name, facts| Person.new(name:, **facts) }
    end

    # "Joaquin M Espinosa" is also found by "Espinosa JM"
    def name_words(name)
      words = self.class.words(name)
      words + [ words[0...-1].map { it[0] }.join ]
    end

    def match(words, corrected: false)
      whole = matching(words, :==, corrected:)
      whole.none? ? matching(words, :start_with?, corrected:) : whole
    end

    def matching(words, how, corrected: false)
      fits  = ->(text) { words.all? { |word| text.any? { it.public_send(how, word) } } }
      texts = @texts.select { |_, text| fits.call(text) }.keys.to_set
      Found.new(words:, corrected:, people: @people.select { @names[it].any?(&fits) },
                places: texts.empty? ? [] : @people.flat_map { |one| one.places.flat_map { |id, places| places.select { texts.include?(it) }.map { [ one, id, it ] } } })
    end

    def found_articles(found) = found.people.flat_map(&:article_ids) | found.places.map { it[1] }

    # @return [Array<Array<String>>] the words with unknown ones replaced by known ones
    def guesses(words)
      known   = (@names.values.flatten + @texts.values.flatten).uniq
      checker = DidYouMean::SpellChecker.new(dictionary: known)
      choices = words.first(8).map { |word| known.include?(word) ? [ word ] : checker.correct(word).first(GUESSES).then { it.empty? ? [ word ] : it } }
      first, *rest = choices
      first.product(*rest).first(200) - [ words ]
    end

    def brief(person) = { name: person.name, articles: person.article_ids.size, place: latest(person) }

    # @return [String, nil] where the author worked at the time of the newest article that says so
    def latest(person) = places_of(person).first

    def places_of(person) = person.places.sort_by { |id, _| dated(id) }.reverse.flat_map(&:last).uniq

    def person(one)
      { kind: "author", name: one.name, spellings: one.spellings - [ one.name ], places: places_of(one), **about(one.article_ids) }
    end

    def institution_brief(found) = { articles: found.places.map { it[1] }.uniq.size, authors: found.places.map(&:first).uniq.size }

    def institution(found)
      staff = found.places.group_by(&:first).map { |one, rows| { name: one.name, articles: rows.map { it[1] }.uniq.size } }
      {
        kind: "institution", name: found.words.join(" "), places: found.places.map(&:last).tally.sort_by { |text, count| [ -count, text ] }.map(&:first),
        authors: staff.sort_by { [ -it[:articles], it[:name] ] }, **about(found.places.map { it[1] }.uniq)
      }
    end

    def about(ids)
      articles = ids.sort_by { dated(it) }.reverse.map { @data.article(it) }
      { articles: articles.map { { id: it.id, name: it.title, year: it.year, journal: it.journal } }, interests: interests(ids) }
    end

    def dated(id) = [ @data.article(id).date.to_s, id ]

    # @return [Hash{Integer => Integer}] entity => sentences of the articles that name it
    def sentences(articles) = articles.flat_map(&:proposition_ids).flat_map { @data.proposition(it).entity_ids }.tally

    # @param ids [Array<Integer>] things, once for each article
    # @param extra [Hash{Integer => Integer}] what else speaks for a thing
    # @yieldreturn [#article_ids] the thing
    # @return [Array<Array>] thing and articles, the most telling first. What every article has tells nothing.
    def telling(ids, extra, limit)
      weighed = ids.tally.map do |id, count|
        thing = yield(id)
        [ thing, count, (count + (0.2 * Math.log(1 + extra.fetch(id, 0)))) * Math.log(@data.articles.size.fdiv(thing.article_ids.size)) ]
      end
      weighed.select { |_, _, weight| weight.positive? }.sort_by { |thing, _, weight| [ -weight, thing.id ] }.first(limit).map { it.first(2) }
    end
  end
end
