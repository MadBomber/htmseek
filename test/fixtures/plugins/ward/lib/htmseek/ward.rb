# frozen_string_literal: true

module Htmseek
  # A domain with the kinds and the few cues that the core's own tests read their
  # made-up sentences with, and that the fixture's memory has where the biomedical
  # plugin is not. What that makes of medical English: test/installed of htmseek-biomedical.
  module Ward
    def self.kind(type, place, **) = EntityKind.new(type:, label: type.capitalize, plural: "#{type.capitalize}s", place:, **)
    def self.cue(predicate, pattern, **) = Cue.new(predicate:, pattern:, **)

    RELATIONS = Relations.new(
      cues: [
        cue("causes", /\b(?:causes?|leads?\s+to)\b/), cue("causes", /\bcaused\s+by\b/, direction: :reverse),
        cue("gene_associated_with_condition", /\blinked\s+to\b/),
        cue("treats", /\b(?:treats?|improves?|prevents?|reduces?)\b/), cue("treats", /\b(?:treated\s+with|received)\b/, direction: :reverse)
      ],
      denial: /\b(?:no|not|without)\b/, skip_subject: /\Aplacebo\b/i,
      cohort: Cohort.new(kind: "disease", predicate: "has_phenotype", before: /\b(?:patients|adults|people|children)\s+with\s+\z/i, after: /\A\s*(?:patients|adults|people|children)\b/i,
                                  apart: /,|\bor\b|\b(?:than|without)\b/),
      labels: { "gene_associated_with_condition" => "associated with" }, tried: "Nobody has tried them."
    )

    DOMAIN = Domain.new(
      name: "ward", title: "Ward", profiles: %w[ward], profile_dir: Pathname(__dir__).join("../../config/domains").expand_path,
      kinds: [ kind("disease", 1), kind("chemical", 2, asked: "drugs and chemicals"), kind("gene", 3, asked: "genes and proteins") ], relations: RELATIONS,
      wording: Wording.new(reader: "nurse", documents: "case notes", mentions: "diseases and drugs", examples: [ "leukemia" ]),
      briefing: Briefing.new(topic: "disease", act: "treatment", subjects: %w[leukemia exercise], types: { "chemical" => "drugs" }, ignored: %w[patient patients],
                                      numbered: /\b(?:trisomy|type|phase)[- ]\d+\b/i, closing: /regist|copyright/i),
      questions: [ QuestionForm.new(pattern: /\Awhat treats (?<name>.+?)\??\z/i, asks: "disease", answers: "chemical", text: "What treats %s?") ],
      offers: [
        Offer.new(text: "Does %s help people with %s?", of: :term, beside: "disease", only: /(?:therapy|training|exercise|rehabilitation|vaccination)\z/i),
        Offer.new(text: "What do the trials report about %s in %s?", of: "chemical", beside: "disease", except: /\Aplacebo\z/i),
        Offer.new(text: "What do the articles say about %s and %s?", of: :topic, beside: "disease")
      ],
      vocabularies: [ Vocabulary.new(name: "mesh", title: "MeSH", item: "heading", address: "https://meshb.nlm.nih.gov/record/ui?ui=%s") ],
      authorities: { "hgnc" => "HGNC genes" }
    )
  end
end
