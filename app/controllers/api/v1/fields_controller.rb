# frozen_string_literal: true

module Api
  module V1
    class FieldsController < BaseController
      def index
        table = accessible_tables.find_by(slug: params[:slug])
        render json: table ? table.fields : []
      end
    end
  end
end
