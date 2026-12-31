require "test_helper"

# Sequel's models in the forms and pages of Rails
class HtmseekRecordTest < ActionView::TestCase
  setup { @source = make_source("abc", name: "Sleep") }

  def form(source)
    render inline: <<~ERB, locals: { source: }
      <%= form_with model: source, url: "/x" do |form| %>
        <%= form.label :name %><%= form.text_field :name %><%= form.number_field :limit %>
        <%= form.select :every_minutes, source.interval_choices %><%= form.submit %>
      <% end %>
    ERB
    Nokogiri::HTML5.fragment(rendered)
  end

  test "a form for one that is stored has its values and changes it" do
    page = form(@source)

    assert_equal [ "patch", "Sleep", "50", "1440", "Update Source" ],
                 [ page.at("[name=_method]")["value"], page.at("[name='source[name]']")["value"], page.at("[name='source[limit]']")["value"],
                   page.at("[name='source[every_minutes]'] [selected]")["value"], page.at("[type=submit]")["value"] ]
    assert_equal "source_name", page.at("label")["for"]
  end

  test "a form for a new one makes it, and shows again what was typed" do
    page = form(Source.new(kind: "catalogue", name: "Typed", every_hours: "24"))

    assert_nil page.at("[name=_method]")
    assert_equal [ "Typed", "Create Source" ], [ page.at("[name='source[name]']")["value"], page.at("[type=submit]")["value"] ]
  end

  test "what a form sends is checked in words, not refused with an error" do
    @source.set(name: "", every_hours: "often", limit: "many")

    refute_predicate @source, :valid?
    assert_equal [ "Name is not present", "How often it is read is not one of the choices", "Limit must be a whole number" ], @source.errors.full_messages
    assert_equal "Sleep", @source.initial_value(:name)
  end

  test "a record is known to the pages as one of Active Record is" do
    assert_equal [ "source_#{@source.id}", @source.id.to_s, true, false ], [ dom_id(@source), @source.to_param, @source.persisted?, Source.new.persisted? ]
  end

  test "times are those of the clock that a test stops" do
    travel_to(Time.utc(2027, 1, 1)) { assert_equal [ Time.utc(2027, 1, 1) ] * 2, make_source("b").refresh.then { [ it.created_at, it.updated_at ] } }
  end

  test "a table that is not there yet does not keep the application from starting" do
    model = Class.new(HtmseekRecord) { set_dataset(:htmseek_nothing) }

    assert_equal :htmseek_nothing, model.table_name
  end
end
