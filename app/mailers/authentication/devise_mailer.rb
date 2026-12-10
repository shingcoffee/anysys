# frozen_string_literal: true

module Authentication
  class DeviseMailer < Devise::Mailer
    self.delivery_job = Authentication::SensitiveMailDeliveryJob
  end
end
