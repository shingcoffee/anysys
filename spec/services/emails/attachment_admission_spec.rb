# frozen_string_literal: true

require "rails_helper"

RSpec.describe Emails::AttachmentAdmission do
  let(:customer) { create(:customer) }
  let(:other_customer) { create(:customer) }

  def admit(byte_size: 1024, content_type: "image/png", target: customer)
    described_class.call(customer: target, byte_size: byte_size, content_type: content_type)
  end

  def pending_blob(byte_size:, owner: customer, created_at: Time.current)
    blob = ActiveStorage::Blob.create!(
      key: ActiveStorage::Blob.generate_unique_secure_token, filename: "p.png", content_type: "image/png",
      byte_size: byte_size, checksum: Digest::MD5.base64digest("x"), service_name: ActiveStorage::Blob.service.name.to_s
    )
    blob.update_columns(customer_id: owner.id, created_at: created_at)
    blob
  end

  it "admits a small image" do
    expect(admit.error).to be_nil
  end

  it "refuses a missing, zero or oversized byte size" do
    [nil, 0, -1, described_class::MAX_BYTES + 1].each do |size|
      expect(admit(byte_size: size).error).to eq(I18n.t("admin_modules.emails.attachments.errors.too_large",
                                                        size: ActiveSupport::NumberHelper.number_to_human_size(described_class::MAX_BYTES)))
    end
  end

  it "refuses a content type outside the email image allowlist" do
    %w[image/svg+xml text/html application/octet-stream].each do |type|
      expect(admit(content_type: type).error).to eq(I18n.t("admin_modules.emails.attachments.errors.invalid_type"))
    end
  end

  it "refuses once the customer's recent unattached uploads exhaust the budget" do
    stub_const("#{described_class}::PENDING_BYTES", 2048)
    pending_blob(byte_size: 1500)
    pending_blob(byte_size: 5000, owner: other_customer)
    pending_blob(byte_size: 5000, created_at: 2.days.ago)

    expect(admit(byte_size: 548).error).to be_nil
    expect(admit(byte_size: 549).error).to eq(I18n.t("admin_modules.emails.attachments.errors.budget_exhausted"))
  end

  it "refuses once the customer's recent unattached upload count reaches the cap" do
    stub_const("#{described_class}::PENDING_COUNT", 2)
    2.times { pending_blob(byte_size: 1) }
    expect(admit.error).to eq(I18n.t("admin_modules.emails.attachments.errors.budget_exhausted"))
  end
end
