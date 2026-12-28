# A setting that somebody changed. What is not here has its default: see
# Htmseek::Settings, which alone reads and writes these (Settings::Store::Table).
# updated_by is an email, as the accounts are in another database.
class Setting < HtmseekRecord
  def validate
    super
    validates_presence %i[section key updated_by]
    validates_unique %i[section key]
  end
end
