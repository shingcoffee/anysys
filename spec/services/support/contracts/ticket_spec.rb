# frozen_string_literal: true

require "rails_helper"

RSpec.describe Support::Contracts::Ticket do
  let(:form) { Support::Activities::CreateTicket::Form.new }

  it "requires subject and body" do
    contract = described_class.new(form)
    expect(contract.validate({})).to be false
    expect(contract.errors.messages).to include(:subject, :body)
  end

  it "rejects a disallowed image type using help.errors keys" do
    contract = described_class.new(form)
    expect(contract.validate(subject: "X", body: "Y", images: [ txt_upload ])).to be false
    expect(contract.errors[:images].join).to include(I18n.t("help.errors.invalid_file_type"))
  end
end
