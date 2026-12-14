# frozen_string_literal: true

module Api
  module V1
    class ValuesController < BaseController
      def index
        table = accessible_tables.find_by(slug: params[:slug])
        render json: table ? table.values.reorder(:record_index) : []
      end

      def post_value
        field = Field.where(table_id: accessible_tables.select(:id)).find_by(id: value_params[:field_id])
        if field.nil? || (current_user.compte_démo? && !Rails.env.development? && !Rails.env.test?)
          return render json: { error: "Forbidden" }, status: :forbidden
        end

        @table = field.table
        record_index = @table.size + 1

        @value = Value.new(
          field: field,
          data: value_params[:data],
          user: current_user,
          record_index: record_index
        )

        if @value.field_id == @table.fields.last&.id
          @table.update(record_index: record_index)
        end

        respond_to do |format|
          if @value.save
            format.json { render json: @value, status: :created }
          else
            format.json { render json: @value.errors, status: :unprocessable_entity }
          end
        end
      end

      private

      def value_params
        params.require(:value).permit(:field_id, :data)
      end
    end
  end
end
