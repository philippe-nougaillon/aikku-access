class FieldPolicy < ApplicationPolicy
  class Scope < Scope
    def resolve
      scope
    end
  end

  def create?
    record.table&.propriétaire?(user) && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end
  
  def edit?
    record.table&.propriétaire?(user) && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def update?
    edit?
  end

  def destroy?
    record.table&.propriétaire?(user) && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end

  def update_row_order?
    record.table&.propriétaire?(user) && (!(user.compte_démo?) || Rails.env.development? || Rails.env.test?)
  end
end