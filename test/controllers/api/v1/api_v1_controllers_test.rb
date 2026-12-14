require "test_helper"

class ApiV1ControllersTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:paul_hudson)
    @table = tables(:produits)
    @field = fields(:produit_nom)
    @other_org_table = tables(:interventions)
  end

  test "unauthenticated requests are rejected" do
    get api_v1_users_url
    assert_response :unauthorized

    get api_v1_timestamps_url
    assert_response :unauthorized

    get api_v1_tables_url(user_id: @user.id)
    assert_response :unauthorized

    get api_v1_fields_url(slug: @table.slug)
    assert_response :unauthorized

    get api_v1_values_url(slug: @table.slug)
    assert_response :unauthorized

    post api_v1_values_post_value_url, params: {
      value: { field_id: @field.id, data: "Unauthorized" }
    }
    assert_response :unauthorized
  end

  test "should get api v1 users index scoped to own organisation" do
    sign_in @user
    get api_v1_users_url
    assert_response :success
    json = JSON.parse(response.body)
    assert_kind_of Array, json
    assert json.all? { |u| u["organisation_id"] == @user.organisation_id }
    assert json.none? { |u| u.key?("encrypted_password") || u.key?("current_sign_in_ip") }
  end

  test "should get api v1 timestamps when authenticated" do
    sign_in @user
    get api_v1_timestamps_url
    assert_response :success

    get api_v1_timestamps_url(user_id: @user.id)
    assert_response :success
  end

  test "should get api v1 tables index scoped to current user" do
    sign_in @user
    get api_v1_tables_url(user_id: users(:user_proriétaire).id)
    assert_response :success
    json = JSON.parse(response.body)
    assert json.all? { |t| t["organisation_id"] == @user.organisation_id }
  end

  test "should get api v1 fields index only for accessible tables" do
    sign_in @user
    get api_v1_fields_url(slug: @table.slug)
    assert_response :success
    assert_not_empty JSON.parse(response.body)

    get api_v1_fields_url(slug: @other_org_table.slug)
    assert_response :success
    assert_empty JSON.parse(response.body)
  end

  test "should get api v1 values index only for accessible tables" do
    sign_in @user
    get api_v1_values_url(slug: @table.slug)
    assert_response :success

    get api_v1_values_url(slug: @other_org_table.slug)
    assert_response :success
    assert_empty JSON.parse(response.body)
  end

  test "should post api v1 value as current_user and reject cross-tenant field" do
    sign_in @user
    post api_v1_values_post_value_url, params: {
      value: {
        user_id: users(:user_proriétaire).id,
        field_id: @field.id,
        data: "Doliprane 500"
      }
    }
    assert_response :created
    json = JSON.parse(response.body)
    assert_equal @user.id, json["user_id"]

    other_field = @other_org_table.fields.create!(name: "Secret", datatype: "Texte")
    post api_v1_values_post_value_url, params: {
      value: {
        field_id: other_field.id,
        data: "Tampered"
      }
    }
    assert_response :forbidden
  end
end
