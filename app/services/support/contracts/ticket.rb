# frozen_string_literal: true

module Support
  module Contracts
    # A new ticket is its opening reply plus a subject.
    class Ticket < Reply
      property :subject, virtual: true

      validates :subject, presence: true, length: { maximum: 120 }
    end
  end
end
