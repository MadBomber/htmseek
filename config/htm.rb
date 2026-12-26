# frozen_string_literal: true

# Which database HTM uses. Loaded before the htm gem, which reads these as it loads.
#
# The memory is a PostgreSQL database of its own, pubmed_atlas_<environment>.
# ATLAS_DATABASE_URL names another server or user; HTM insists on that database
# name. HTM_DATABASE__URL is not looked at, because
# a shell that also works on HTM has it set for something else.
ENV["HTM_ENV"] = ENV["RAILS_ENV"] || "development"
ENV["HTM_SERVICE__NAME"] = "pubmed_atlas"
ENV["HTM_DATABASE__URL"] = ENV["ATLAS_DATABASE_URL"] ||
                           "postgresql://#{ENV.fetch("USER", "postgres")}@localhost:5432/pubmed_atlas_#{ENV["HTM_ENV"]}"
