require "test_helper"

class ImportCollectionTest < ActiveSupport::TestCase
  setup do
    @user = users(:paul_hudson)
    @table = tables(:produits)
  end

  test "detects data types correctly" do
    service = ImportCollection.new(nil, @user, ";", nil, false)
    assert_equal "Texte", service.detect_string_type("Hello World")
    assert_equal "Nombre", service.detect_string_type("123")
    assert_equal "Oui_non?", service.detect_string_type("true")
    assert_equal "Oui_non?", service.detect_string_type("oui")
    assert_equal "Date", service.detect_string_type("2026-08-25")
  end

  test "imports new table from CSV" do
    csv_content = "Nom;Prix\nDoliprane;5"
    temp_file = Tempfile.new(["import_test", ".csv"])
    temp_file.write(csv_content)
    temp_file.rewind

    upload = ActionDispatch::Http::UploadedFile.new(
      tempfile: temp_file,
      filename: "import_test.csv",
      type: "text/csv"
    )

    service = ImportCollection.new(upload, @user, ";", nil, false)
    executed, exception = service.call

    assert executed, "Import should be executed successfully, error: #{exception&.message}"
    imported_table = Table.find_by(name: "import_test")
    assert_not_nil imported_table
    assert_equal 2, imported_table.fields.count
    ensure
      temp_file&.close
      temp_file&.unlink
  end

  test "safely handles apostrophes and path traversal filenames without writing to public" do
    csv_content = "Nom;Description\nDoliprane;L'anti-douleur d'usage courant"
    temp_file = Tempfile.new(["traversal_test", ".csv"])
    temp_file.write(csv_content)
    temp_file.rewind

    upload = ActionDispatch::Http::UploadedFile.new(
      tempfile: temp_file,
      filename: "../../traversal_test.csv",
      type: "text/csv"
    )

    service = ImportCollection.new(upload, @user, ";", nil, false)
    executed, exception = service.call

    assert executed, "Import should succeed, error: #{exception&.message}"
    imported_table = Table.find_by(name: "traversal_test")
    assert_not_nil imported_table
    assert_includes imported_table.values.pluck(:data), "L'anti-douleur d'usage courant"
    assert_not File.exist?(Rails.root.join("public", "traversal_test.csv"))
    ensure
      temp_file&.close
      temp_file&.unlink
  end

  test "rejects importing into table belonging to another organisation" do
    other_org_table = tables(:interventions)
    initial_count = other_org_table.values.count
    csv_content = "Nom\nInjected"
    temp_file = Tempfile.new(["cross_tenant", ".csv"])
    temp_file.write(csv_content)
    temp_file.rewind

    upload = ActionDispatch::Http::UploadedFile.new(
      tempfile: temp_file,
      filename: "cross_tenant.csv",
      type: "text/csv"
    )

    service = ImportCollection.new(upload, @user, ";", other_org_table.id, false)
    executed, exception = service.call

    assert_not executed
    assert_not_nil exception
    assert_equal initial_count, other_org_table.values.reload.count
    ensure
      temp_file&.close
      temp_file&.unlink
  end
end
