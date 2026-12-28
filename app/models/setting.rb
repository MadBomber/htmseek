# A setting that somebody changed. What is not here has its default: see Htmseek::Settings.
class Setting < HtmseekRecord
  def validate
    super
    validates_presence %i[section key updated_by]
    validates_unique %i[section key]
  end
end
