# frozen_string_literal: true

module Authentication
  # Delivers mail whose arguments carry a raw bearer token (confirmation,
  # password reset, unlock, sign-in link, customer sign-up, MFA recovery).
  # Active Job logs job arguments at INFO by default, and request
  # filter_parameters do not apply to that channel.
  class SensitiveMailDeliveryJob < ActionMailer::MailDeliveryJob
    self.log_arguments = false
  end
end
