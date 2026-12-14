class TablePolicy < ApplicationPolicy
  class Scope < Scope
    def resolve
      scope
    end
  end

  def index?
    user
  end

  def show?
    same_organisation? && (user.admin? || user.team&.filters&.exists?(table_id: record.id))
  end

  def new?
    index? && user.admin? && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def create?
    new?
  end

  def edit?
    record.instance_of?(Table) && record.propriétaire?(user) && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def update?
    edit?
  end

  def destroy?
    record.instance_of?(Table) && record.propriétaire?(user) && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def show_attrs?
    record.instance_of?(Table) && record.propriétaire?(user)
  end

  def fill?
    return false unless record.instance_of?(Table)
    return true if record.public?

    same_organisation? && (user.admin? || user.team&.filters&.exists?(table_id: record.id))
  end

  def fill_do?
    fill? && (!(user && user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def delete_record?
    record.instance_of?(Table) && record.propriétaire?(user) && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def import?
    user && user.admin? && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def import_do?
    import?
  end

  def add_user?
    record.instance_of?(Table) && record.propriétaire?(user)
  end

  def add_user_do?
    add_user? && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def partages?
    record.instance_of?(Table) && record.propriétaire?(user)
  end

  def partages_delete?
    partages? && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def logs?
    record.instance_of?(Table) && record.propriétaire?(user)
  end

  def details?
    same_organisation? && (user.admin? || user.team&.filters&.exists?(table_id: record.id))
  end

  def related_tables?
    details?
  end
  alias_method :related_table?, :related_tables?
  alias_method :related?, :related_tables?

  def securite?
    user && user.admin?
  end

  private

  def same_organisation?
    user.present? && user.organisation_id.present? && record.instance_of?(Table) && record.organisation_id == user.organisation_id
  end
end
