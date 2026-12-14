# frozen_string_literal: true

module Api
  module V1
    class BaseController < ActionController::Base
      protect_from_forgery with: :null_session
      before_action :authenticate_user!

      private

      def accessible_tables
        return Table.none unless current_user&.organisation

        if current_user.admin?
          current_user.tables
        elsif current_user.team
          current_user.tables.where(id: current_user.team.filters.select(:table_id))
        else
          Table.none
        end
      end
    end
  end
end
