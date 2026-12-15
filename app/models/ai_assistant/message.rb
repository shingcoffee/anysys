# frozen_string_literal: true

module AiAssistant
  class Message < ApplicationRecord
    self.table_name = "ai_assistant_messages"

    include TenantScoped

    ROLES = %w[user assistant].freeze
    STATUSES = %w[complete failed cancelled].freeze
    # Where a proposal's plan is kept in each state, in precedence order: a
    # message should carry only one, but metadata is written by several paths.
    PROPOSAL_KEYS = {
      applied: "applied_proposal",
      pending: "pending_confirmation",
      declined: "declined_proposal",
      superseded: "superseded_proposal"
    }.freeze

    belongs_to :conversation, class_name: "AiAssistant::Conversation", inverse_of: :messages
    has_many_attached :images

    # Messages carrying a proposal the admin has neither applied nor had
    # superseded. At most one per conversation: ReplyWriter retires the older
    # ones when it parks a new proposal, which is what lets PendingConfirmation
    # treat "the live proposal" as a single row.
    #
    # A JSON key test, not a LIKE on the serialized column: a proposal's own
    # document can contain the words of the key (an entity described as
    # "pending_confirmation" does it), and a substring scan would match the
    # consumed message it is stored on.
    scope :with_pending_proposal, -> { where("json_extract(metadata, '$.pending_confirmation') IS NOT NULL") }
    # +path+ is a dotted metadata key, e.g. "subsystem_build.id".
    scope :with_metadata, ->(path, value) { where("json_extract(metadata, ?) = ?", "$.#{path}", value) }

    validates :customer_id, presence: true
    validates :role, inclusion: { in: ROLES }
    validates :body, presence: true
    validates :status, inclusion: { in: STATUSES }

    def metadata_json
      value = metadata
      value.is_a?(Hash) ? value : {}
    end

    def user?      = role == "user"
    def assistant? = role == "assistant"

    # The proposal this message keeps under +state+ (a PROPOSAL_KEYS key), or nil.
    def proposal(state)
      value = metadata_json[PROPOSAL_KEYS.fetch(state)]
      value if value.is_a?(Hash) && value.present?
    end

    # The highest-precedence state this message carries a proposal in, or nil.
    def proposal_state = PROPOSAL_KEYS.each_key.find { |state| proposal(state) }
  end
end
