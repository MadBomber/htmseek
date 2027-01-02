require "test_helper"
require "action_controller/test_case"
require_relative "../support/browser_test"

# Who types a name that stands in no text finds the documents all the same
class ByNameBrowserTest < BrowserTest
  FINGER = 44 # pixels

  in_each_theme "a name that no text has is offered above the empty results, and leads to its documents" do
    title = name_one("Zebulon Quist")
    search "zebulon"

    assert_selector ".empty h2", text: "No text has “zebulon” in it"
    button = find(".by-name button", text: "Zebulon Quist")
    assert_operator button.native.rect.height, :>=, FINGER
    assert_step(to: 1) { button.click }
    assert_text title
    assert_equal "", find("form.words input[type=search]").value
    assert_no_selector ".by-name"
  end

  test "it is offered also when texts have the words, in every tab, and on a phone nothing is wider than the page" do
    name_one("Randomized Quist")
    resize NARROW
    # A word that no other test looks for: the browser keeps an answer until the collection changes, and here only a name is added
    %w[results charts graph].each do |tab|
      open "/search/#{tab}?q=randomized"
      assert_operator total, :>, 0
      assert_selector ".by-name button", text: "Randomized Quist", visible: :all
      assert_equal 0, overhang, tab
    end
  end

  private
    # Writes that one document names something which is in none of the texts
    #
    # @return [String] its title
    def name_one(name)
      document = Document.where(collection_id: place.id).order(:id).first
      node_id  = HTM.db[:nodes].where(namespace: place.namespace).where(Sequel.lit("metadata ->> 'document_id' = ?", document.id.to_s)).get(:id)
      place.within do
        entity = HTM::Models::Entity.create(name:, entity_type: "person")
        HTM.db[:node_entities].insert(node_id:, entity_id: entity.id, surface_text: name)
      end
      forget_answers
      document.title
    end

    def search(words)
      open "/search/results?q=#{words}"
    end
end
