# frozen_string_literal: true

module Api
  module V1
    class TablesController < BaseController
      def index
        render json: accessible_tables
      end
    end
  end
end
