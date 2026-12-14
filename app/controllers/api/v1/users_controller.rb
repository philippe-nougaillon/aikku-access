# frozen_string_literal: true

module Api
  module V1
    class UsersController < BaseController
      SAFE_USER_ATTRIBUTES = %i[id name email slug role team_id organisation_id created_at updated_at].freeze

      def index
        @users = if current_user.admin? && current_user.organisation
                   current_user.organisation.users
                 else
                   User.where(id: current_user.id)
                 end
        render json: @users.as_json(only: SAFE_USER_ATTRIBUTES)
      end

      def timestamps
        if params[:user_id].blank?
          users_scope = current_user.organisation ? current_user.organisation.users : User.where(id: current_user.id)
          render json: {
            "Name" => "users",
            "TimeStampValue" => users_scope.maximum(:updated_at).to_i
          }
        else
          tables_scope = accessible_tables
          fields_scope = Field.where(table_id: tables_scope.select(:id))
          render json: [
            { Name: "tables", TimeStampValue: tables_scope.maximum(:updated_at).to_i },
            { Name: "fields", TimeStampValue: fields_scope.maximum(:updated_at).to_i }
          ]
        end
      end
    end
  end
end
