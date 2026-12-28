# What all mails have in common
class ApplicationMailer < ActionMailer::Base
  default from: "from@example.com"
  layout "mailer"
end
