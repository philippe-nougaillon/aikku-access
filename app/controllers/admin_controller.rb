class AdminController < ApplicationController
  before_action :user_authorized?

  def stats
    @organisations = Organisation.all
  end

  def assistant_logs
    if params[:id].present?
      @prompts = Prompt.where(id: params[:id])
    else
      @prompts = Prompt.ordered
    end
  end

  def create_new_user
    @user = User.new
  end

  def create_new_user_do
    permitted = params.require(:user).permit(:name, :email, :password, :role, :team_id)
    if permitted[:team_id].present? && !current_user.organisation.teams.exists?(id: permitted[:team_id])
      raise Pundit::NotAuthorizedError
    end

    @user = User.new(permitted)
    @user.organisation = current_user.organisation

    respond_to do |format|
      if @user.save
        format.html { redirect_to users_url, notice: t('users.created') }
        format.json { render :show, status: :created, location: @user }
      else
        format.html { render :create_new_user, status: :unprocessable_entity }
        format.json { render json: @user.errors, status: :unprocessable_entity }
      end
    end
  end

  private

  def user_authorized?
    authorize :admin
  end
end
