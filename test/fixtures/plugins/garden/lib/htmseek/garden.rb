# frozen_string_literal: true

module Htmseek
  # A domain that has nothing to do with medicine, and a theme
  module Garden
    DOMAIN = Domain.new(
      name: "garden", title: "Garden",
      profiles: %w[garden], profile_dir: Pathname(__dir__).join("../../config/domains").expand_path,
      kinds: [
        EntityKind.new(type: "plant", label: "Plant", plural: "Plants", place: 1),
        EntityKind.new(type: "pest",  label: "Pest",  plural: "Pests",  place: 2),
        EntityKind.new(type: "soil",  label: "Soil",  plural: "Soils",  place: 3)
      ],
      relations: Relations.new(cues: [ Cue.new(predicate: "eats", pattern: /\beats?\b/), Cue.new(predicate: "eats", pattern: /\beaten\s+by\b/, direction: :reverse) ], labels: { "eats" => "feeds on" }),
      wording: Wording.new(reader: "gardener", documents: "garden notes", mentions: "plants, pests and soils",
                           examples: [ "slugs", "What eats hostas?" ]),
      briefing: Briefing.new(topic: "plant", act: "treatment", subjects: %w[hosta slugs], types: { "pest" => "animals and diseases" }),
      offers: [ Offer.new(text: "What do %s do to %s?", of: "pest", beside: "plant") ],
      questions: [ QuestionForm.new(pattern: /\Awhat eats (?<name>.+?)\??\z/i, asks: "plant", answers: "pest", text: "What eats %s?") ],
      vocabularies: [ Vocabulary.new(name: "beds", title: "Beds", item: "bed", address: "https://garden.example/beds/%s", prefix: "beds") ]
    )

    MOSS = Theme.new(
      name: "moss", title: "Moss", scheme: :dark,
      tokens: {
        "field" => "#0b120c", "panel" => "#121c14", "raised" => "#1a281d", "hover" => "#223426",
        "line" => "#2c4231", "line-strong" => "#456550",
        "ink" => "#ecf3ec", "ink-2" => "#afc2b2", "ink-3" => "#879d8b",
        "document" => "#7cc36a", "entity" => "#e2924a", "tag" => "#4fb8a6", "proposition" => "#94a897", "robot" => "#ecf3ec",
        "good" => "#7cc36a", "warn" => "#d8b13c", "bad" => "#e57b72", "link" => "#a8dc9a",
        "ramp-1" => "#17301b", "ramp-2" => "#23502a", "ramp-3" => "#33723b", "ramp-4" => "#4a9650",
        "ramp-5" => "#7cc36a", "ramp-6" => "#a8dc9a", "ramp-7" => "#dcf3d5"
      }.freeze,
      palette: %w[#7cc36a #e2924a #4fb8a6 #d8b13c #dd7fb0 #6fa8e0 #b09ae8 #e57b72].freeze
    )
  end
end
