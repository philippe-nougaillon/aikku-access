require "test_helper"

class TablesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @table_produit = tables(:produits)
    @table_étude = tables(:études)
    sign_in @admin # Assure-toi d'avoir Devise ou une méthode pour simuler la connexion
  end

  test "should get index" do
    get tables_url
    assert_response :success
  end

  test "should create table" do
    assert_difference("Table.count") do
      post tables_url, params: { table: { name: "Interventions" } }
    end

    assert_redirected_to show_attrs_table_path(Table.last)
    follow_redirect!
    assert_match "Objet créé", response.body
  end

  test "should update table" do
    patch table_url(id: @table_produit.slug), params: { table: { name: "Nouveau nom" } }
    assert_redirected_to table_path(id: @table_produit.slug)
    follow_redirect!
    assert_match "Objet modifié.", response.body
    assert_equal "Nouveau nom", @table_produit.reload.name
  end

  test "should destroy table" do
    table = @table_produit
    assert_difference("Table.count", -1) do
      delete table_url(id: table.slug)
    end

    assert_redirected_to tables_url
    follow_redirect!
    assert_match "Objet supprimé", response.body
  end

  test "should search for a value in a table" do
    get table_url(id: @table_étude.slug), params: { search: @table_étude.values.first.data }
    assert_response :success
    assert_match /Affichage de 1/, response.body
  end

  test "should show table" do
    get table_url(id: @table_étude.slug)
    assert_response :success
    assert_select "a", @table_étude.name_pluralized
  end

  test "should get details" do
    get details_table_url(id: @table_étude.slug, record_index: 1)
    assert_response :success
    assert_select "div#details"
    assert_select "div.form-control"
  end

  test "should get related tables" do
    relation = relations(:relation_étude_produit)
    get related_table_url(id: @table_produit.slug, relation: relation.id, record_index: 1)
    assert_response :success
    assert_select "turbo-frame#related_tables_frame"
  end

  test "should get fill" do
    get fill_table_url(id: @table_étude.slug)
    assert_response :success
    assert_select "input#submit"
  end

  test "should get fill with record_index" do
    get fill_table_url(id: @table_étude.slug, record_index: 1)
    assert_response :success
    assert_select "input#submit"
  end

  test "should deny viewing table from another organisation" do
    other_table = tables(:interventions)
    get table_url(id: other_table.slug)
    assert_response :redirect
    assert_equal I18n.t("notice.user.not_authorized"), flash[:alert]
  end

  test "should ignore spoofed table_id in fill_do" do
    other_table = tables(:interventions)
    initial_other_count = other_table.values.count
    field = @table_produit.fields.first

    post fill_do_table_url(id: @table_produit.slug), params: {
      table_id: other_table.id,
      "[data]" => { "-1" => { field.id.to_s => "Produit sûr" } }
    }

    assert_equal initial_other_count, other_table.values.reload.count
    assert @table_produit.values.where(data: "Produit sûr").exists?
  end

  test "should safely escape regex characters in search" do
    get table_url(id: @table_étude.slug), params: { search: "[test(1)+" }
    assert_response :success
  end

  test "should render calendar and map views without SQL alias errors" do
    date_field = @table_étude.fields.create!(name: "Date visite", datatype: "Date")
    date_field.values.create!(record_index: 1, data: "2026-12-14", user: @admin)
    gps_field = @table_étude.fields.create!(name: "Position", datatype: "GPS")
    gps_field.values.create!(record_index: 1, data: "48.8566,2.3522", user: @admin)

    get table_url(id: @table_étude.slug), params: { view: "calendar" }
    assert_response :success

    get table_url(id: @table_étude.slug), params: { view: "map" }
    assert_response :success
  end

  test "should export icalendar and return 404 for unknown slug" do
    date_field = @table_étude.fields.create!(name: "Date visite", datatype: "Date")
    date_field.values.create!(record_index: 1, data: "2026-12-14", user: @admin)

    get icalendar_table_url(id: @table_étude.slug, user: users(:paul_hudson).slug)
    assert_response :success
    assert_includes response.body, "BEGIN:VCALENDAR"

    get icalendar_table_url(id: "non-existent-slug", user: users(:paul_hudson).slug)
    assert_response :not_found
  end

  test "should handle unknown table slug and user without team gracefully" do
    get table_url(id: "non-existent-slug")
    assert_response :redirect
    assert_equal I18n.t("notice.user.not_authorized"), flash[:alert]

    sign_out @admin
    sign_in users(:sébastien) # role: user, team_id: nil
    get table_url(id: @table_étude.slug)
    assert_response :redirect
    assert_equal I18n.t("notice.user.not_authorized"), flash[:alert]
  end

  test "record_can_be_destroy? accurately checks Collection references by data" do
    # relation_étude_produit links études.étude_produit -> produits
    # Check when record_index 1 is referenced in étude_produit's data
    ref_field = fields(:étude_produit)
    ref_field.values.delete_all
    assert @table_produit.record_can_be_destroy?(1)

    ref_field.values.create!(record_index: 99, data: "1", user: @admin)
    assert_not @table_produit.record_can_be_destroy?(1)
    assert @table_produit.record_can_be_destroy?(99)
  end

  test "Field.sommes scope queries operation enum without error" do
    field = @table_produit.fields.create!(name: "Total", datatype: "Nombre", operation: "Somme")
    assert_includes Field.sommes, field
  end

  test "should get logs paginated with pagy" do
    get logs_table_url(id: @table_étude.slug)
    assert_response :success
    assert_select "turbo-frame#audit_frame"
  end

  # test "should add field to table" do
  #   assert_difference("Field.count") do
  #     post table_fields_url(@table_étude), params: { field: { name: "Désignation", datatype: "string" } }
  #   end

  #   assert_redirected_to table_path(@table_étude)
  #   follow_redirect!
  #   assert_match "Nouvel attribut ajouté", response.body
  # end

  # test "should update field" do
  #   field = @table_étude.fields.first
  #   patch table_field_url(@table_étude, field), params: { field: { name: "Description" } }
  #   assert_redirected_to table_path(@table_étude)
  #   follow_redirect!
  #   assert_match "Attribut modifié avec succès", response.body
  #   assert_equal "Description", field.reload.name
  # end

  # test "should destroy field" do
  #   field = @table_étude.fields.first
  #   assert_difference("Field.count", -1) do
  #     delete table_field_url(@table_étude, field)
  #   end

  #   assert_redirected_to table_path(@table_étude)
  #   follow_redirect!
  #   assert_match "Attribut supprimé", response.body
  # end

  # test "should create a value in table" do
  #   field = @table_étude.fields.where(datatype: "Texte").first
  #   assert_difference("Value.count") do
  #     post table_values_url(@table_étude), params: { value: { data: "Nouvelle valeur", field_id: field.id, record_index: 1 } }
  #   end

  #   assert_redirected_to table_path(@table_étude)
  #   follow_redirect!
  #   assert_match "Données ajoutées avec succès", response.body
  # end

  # test "should update value in table" do
  #   value = @table_étude.values.first
  #   patch table_value_url(@table_étude, value), params: { value: { data: "Valeur mise à jour" } }
  #   assert_redirected_to table_path(@table_étude)
  #   follow_redirect!
  #   assert_match "Données modifiées avec succès", response.body
  #   assert_equal "Valeur mise à jour", value.reload.data
  # end

  # test "should destroy value in table" do
  #   value = @table_étude.values.first
  #   assert_difference("Value.count", -1) do
  #     delete table_value_url(@table_étude, value)
  #   end

  #   assert_redirected_to table_path(@table_étude)
  #   follow_redirect!
  #   assert_match "Données supprimées avec succès", response.body
  # end
end