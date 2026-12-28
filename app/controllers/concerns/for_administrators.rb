# For what only an administrator may do: before_action :require_administrator
module ForAdministrators
  extend ActiveSupport::Concern

  private
    def require_administrator
      render "settings/forbidden", status: :forbidden unless Current.user.admin?
    end
end
