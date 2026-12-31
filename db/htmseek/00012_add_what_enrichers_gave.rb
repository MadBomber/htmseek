# frozen_string_literal: true

# What an enricher gave a document is kept apart from what its source brought, so
# that either can be another without the loss of the other. brought is nil until
# an enricher adds something: the document's own columns are all its source's then.
# What the enrichers have to say is with them now, not in the notes of the collection.
class AddWhatEnrichersGave < HTM::Migration
  def up
    alter_table(:htmseek_documents)   { add_column :brought, :jsonb }
    alter_table(:htmseek_enrichments) { add_column :gave, :jsonb, null: false, default: Sequel.lit("'{}'::jsonb") }
    alter_table(:htmseek_collections) { drop_column :notes }
  end
end
