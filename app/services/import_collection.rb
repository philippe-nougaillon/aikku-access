class ImportCollection < ApplicationService
  require "csv"

  attr_reader :upload, :current_user, :col_sep

  def initialize(upload, current_user, col_sep, table_id, description)
    @upload = upload
    @current_user = current_user
    @col_sep = col_sep
    @table_id = table_id
    @description = description
  end

  def call
    import_executed = false
    exception = nil
    table = nil
    is_new_table = false

    if @table_id.present?
      table = current_user.tables.find_by(id: @table_id)
      return [false, StandardError.new("Table non autorisée")] unless table

      record_index = table.record_index
      fields = table.fields.ordered.to_a
    else
      record_index = 0
      table = Table.new
      is_new_table = true
      fields = []
    end

    begin
      raise StandardError, "Aucun fichier fourni" if @upload.blank?

      safe_basename = File.basename(@upload.original_filename.to_s)
      csv_content = @upload.read.to_s.force_encoding("UTF-8")
      csv = CSV.parse(csv_content, headers: true, col_sep: @col_sep)

      ActiveRecord::Base.transaction do
        data_rows = csv.each.to_a
        descriptions = []

        if is_new_table
          table.organisation_id = current_user.organisation_id
          table.name = safe_basename.sub(/\.csv\z/i, "")
          table.save!

          if @description.present?
            description_csv_row = data_rows.shift
            descriptions = description_csv_row ? description_csv_row.fields : []
          end

          first_data_row = data_rows.first
          csv.headers.each_with_index do |header_name, index|
            sample_data = first_data_row ? first_data_row.fields[index] : ""
            table.fields.create!(
              name: header_name,
              row_order: index,
              datatype: detect_string_type(sample_data),
              description: @description.present? ? descriptions[index] : nil
            )
          end
          fields = table.fields.ordered.to_a
        elsif @description.present?
          data_rows.shift
        end

        now = Time.current
        inserts_value = []

        data_rows.each do |row|
          record_index += 1
          row.fields.each_with_index do |value, index|
            field = fields[index]
            next unless field

            inserts_value << {
              user_id: @current_user.id,
              field_id: field.id,
              data: value.nil? ? "" : value.to_s,
              record_index: record_index,
              created_at: now,
              updated_at: now
            }
          end
        end

        Value.insert_all!(inserts_value) if inserts_value.any?
        table.update!(record_index: record_index)
        import_executed = true
      end
    rescue StandardError => e
      import_executed = false
      exception = e
    end

    [import_executed, exception]
  end

  def detect_string_type(str)
    detected_type = "Texte"

    unless str.nil?
      if %w[true false oui non].include?(str.downcase)
        detected_type = "Oui_non?"
      elsif str.to_i.to_s == str
        detected_type = "Nombre"
      else
        begin
          Date.parse(str)
          detected_type = "Date"
        rescue ArgumentError
          # Pas une date
        end
      end
    end
    detected_type
  end
end
