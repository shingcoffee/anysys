# frozen_string_literal: true

require "rails_helper"

RSpec.describe Payments::Activities::AttemptSafety do
  describe ".submitting" do
    let_it_be(:customer) { create(:customer) }
    let(:payment) { create(:payment, customer: customer, status: "created") }

    before { Current.customer = customer }

    it "returns the block's result" do
      expect(described_class.submitting(payment) { :remote_result }).to eq(:remote_result)
      expect(payment.reload.status).to eq("created")
    end

    it "retires the attempt and re-raises when the PSP definitively rejected the write" do
      error = Payments::Errors::ApiError.new("declined", code: "card_declined", definitive: true)

      expect { described_class.submitting(payment) { raise error } }.to raise_error(error)
      expect(payment.reload).to have_attributes(status: "failed", failure_reason: "Payments::Errors::ApiError: declined")
    end

    it "keeps the attempt for a safe retry when the rejection is not definitive" do
      error = Payments::Errors::ApiError.new("unavailable", code: "503", definitive: true)

      expect { described_class.submitting(payment) { raise error } }.to raise_error(error)
      expect(payment.reload.status).to eq("created")
    end

    it "leaves the attempt untouched on an ambiguous transport failure" do
      expect { described_class.submitting(payment) { raise Payments::Errors::TransportError, "timeout" } }
        .to raise_error(Payments::Errors::TransportError)
      expect(payment.reload.status).to eq("created")
    end
  end
end
