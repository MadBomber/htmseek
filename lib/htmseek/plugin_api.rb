# frozen_string_literal: true

# What a plugin is written against, and what the core asks about the plugins:
# pure Ruby, without Rails and without a database.
#
#   Htmseek.register "htmseek-pubmed", title: "PubMed", role: "Saved searches as a source" do |plugin|
#     plugin.source Htmseek::Pubmed::Source
#   end
#
# The values have short names: Htmseek::Document is what a source hands over.
# A model of the application with the same name is ::Document inside this module.
module Htmseek
  # The namespace of HTM that is used when nobody said which collection is meant.
  # Nothing is ever in it, so a forgotten Collection#within finds nothing.
  NOWHERE = "htmseek-none"

  # What is installed: the core, then every plugin that was loaded
  #
  # @return [Htmseek::Registry]
  def self.registry = @registry ||= Core.register(Registry.new)

  # Called by the entry file of a plugin
  #
  # @see Htmseek::Registry#register
  def self.register(gem, **, &) = registry.register(gem, **, &)
end

%w[errors value note values source enricher relations wording domain facet view setting section contrast theme registration].each { require_relative "plugin_api/#{it}" }
%w[tag_path settings plugins registry domain_folder stand_ins core reading/plan].each { require_relative it }
