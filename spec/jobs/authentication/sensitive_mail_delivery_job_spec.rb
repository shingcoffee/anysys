# frozen_string_literal: true

require "rails_helper"

RSpec.describe Authentication::SensitiveMailDeliveryJob do
  include ActiveJob::TestHelper

  it "is a mail delivery job that never logs its arguments" do
    expect(described_class.superclass).to eq(ActionMailer::MailDeliveryJob)
    expect(described_class.log_arguments?).to be(false)
  end

  it "is the delivery job of every mailer whose arguments carry a raw token" do
    mailers = [
      Devise.mailer,
      Authentication::SignInLinkMailer,
      Authentication::CustomerSignupMailer,
      Member::MfaMailer
    ]

    expect(mailers.map(&:delivery_job)).to all(eq(described_class))
  end

  it "keeps the raw token out of the Active Job log on enqueue and perform" do
    token = "raw-bearer-#{SecureRandom.hex(8)}"
    output = StringIO.new
    logger = ActiveSupport::TaggedLogging.new(Logger.new(output))

    original = ActiveJob::Base.logger
    ActiveJob::Base.logger = logger
    begin
      perform_enqueued_jobs do
        Authentication::CustomerSignupMailer.instructions("log-probe@example.com", token).deliver_later
      end
    ensure
      ActiveJob::Base.logger = original
    end

    expect(output.string).to include("SensitiveMailDeliveryJob")
    expect(output.string).not_to include(token)
  end
end
