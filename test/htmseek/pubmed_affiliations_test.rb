# frozen_string_literal: true

require_relative "test_helper"

class PubmedAffiliationsTest < Minitest::Test
  include InTheCollection

  XML = <<~XML
    <PubmedArticleSet>
      <PubmedArticle><MedlineCitation><PMID>1</PMID><Article><AuthorList>
        <Author><LastName>Lee</LastName><ForeName>Ann</ForeName>
          <AffiliationInfo><Affiliation>Dept. of Tests, Boston, USA. Electronic address: ann@example.org.</Affiliation></AffiliationInfo>
          <AffiliationInfo><Affiliation>Test Institute, Aurora, CO, USA.</Affiliation></AffiliationInfo></Author>
        <Author><LastName>Chen</LastName><ForeName>Bo</ForeName></Author>
        <Author><CollectiveName>Study Group</CollectiveName><AffiliationInfo><Affiliation>Paris</Affiliation></AffiliationInfo></Author>
      </AuthorList></Article></MedlineCitation></PubmedArticle>
      <PubmedArticle><MedlineCitation><PMID>2</PMID><Article/></MedlineCitation></PubmedArticle>
    </PubmedArticleSet>
  XML
  MARK = { "source" => "pubmed_affiliations_test" }.freeze

  def test_parse_gives_where_each_author_works
    assert_equal({ "1" => { "Ann Lee" => [ "Dept. of Tests, Boston, USA", "Test Institute, Aurora, CO, USA" ], "Study Group" => [ "Paris" ] }, "2" => {} },
                 PubmedAffiliations.parse(XML))
  end

  def test_mail_addresses_are_left_out
    assert_equal "Duke, Durham, USA", PubmedAffiliations.clean("Duke, Durham,  USA a.b@c.edu d@e.org.")
    assert_nil PubmedAffiliations.clean("a@b.org")
    assert_nil PubmedAffiliations.clean(nil)
  end

  def test_an_article_is_asked_about_until_pubmed_has_its_record
    HTM::Jobs::Runner.connect!
    HTM.db.transaction(rollback: :always) do
      one, _two, three = %w[1 2 3].map { |pmid| HTM.db[:nodes].insert(namespace: HTM::Namespace.home, content: "invented article #{pmid}", metadata: Sequel.pg_jsonb({ **MARK, "pmid" => pmid }), occurred_at: Time.now) }

      assert_equal 2, PubmedAffiliations.add(PubmedAffiliations.missing(MARK), reader: ->(_) { XML })
      assert_equal [ three ], PubmedAffiliations.missing(MARK).map { it[:id] }
      kept = HTM.db[:nodes].where(id: one).get(:metadata).to_h
      assert_equal [ "1", [ "Paris" ] ], [ kept["pmid"], kept["affiliations"]["Study Group"] ]
    end
  rescue Sequel::DatabaseConnectionError
    skip "htmseek_test is not there"
  end
end
