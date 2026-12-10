# frozen_string_literal: true

module Emails
  # Admission for a template-editor direct upload, checked before Active
  # Storage signs a write URL for the declared size. Only images are compiled
  # into outgoing mail (CompileTemplate), so nothing else is admitted.
  class AttachmentAdmission
    IMAGE_TYPES = %w[image/jpeg image/png image/gif image/webp].freeze
    MAX_BYTES = 5.megabytes
    PENDING_WINDOW = 24.hours
    PENDING_BYTES = 200.megabytes
    PENDING_COUNT = 200

    Result = Data.define(:error)

    def self.call(...) = new(...).call

    def initialize(customer:, byte_size:, content_type:)
      @customer = customer
      @byte_size = Integer(byte_size, exception: false) || 0
      @content_type = content_type.to_s
    end

    def call
      Result.new(error: error)
    end

    private

    def error
      if !@byte_size.positive? || @byte_size > MAX_BYTES
        I18n.t("admin_modules.emails.attachments.errors.too_large",
               size: ActiveSupport::NumberHelper.number_to_human_size(MAX_BYTES))
      elsif IMAGE_TYPES.exclude?(@content_type)
        I18n.t("admin_modules.emails.attachments.errors.invalid_type")
      elsif budget_exhausted?
        I18n.t("admin_modules.emails.attachments.errors.budget_exhausted")
      end
    end

    def budget_exhausted?
      pending = ActiveStorage::Blob.unattached.where(customer_id: @customer.id, created_at: PENDING_WINDOW.ago..)
      count, bytes = pending.pick(Arel.sql("COUNT(*)"), Arel.sql("COALESCE(SUM(active_storage_blobs.byte_size), 0)"))
      count >= PENDING_COUNT || bytes + @byte_size > PENDING_BYTES
    end
  end
end
