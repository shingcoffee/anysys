# frozen_string_literal: true

module Authentication
  # Parks a durable journey return on the new member's pending claim so
  # confirming email on another device still resumes GET /:cid/journeys/:key.
  # Session stored_location_for is lost across that hop; this is not.
  class SignUpContinuation
    def self.call(...) = new(...).call

    def initialize(user:, return_to:)
      @user = user
      @return_to = return_to
    end

    def call
      journey = matching_journey
      return unless journey

      People::Claim.record!(
        user: @user,
        created_user: true,
        continuation: { "journey_key" => journey.key }
      )
    end

    private

    def matching_journey
      return unless @user.respond_to?(:customer_id) && @user.customer_id.present?
      return unless @return_to.is_a?(String)

      path = @return_to.partition("?").first
      prefix = "/#{@user.customer_id}/journeys/"
      return unless path.start_with?(prefix)

      key = path.delete_prefix(prefix)
      return unless key.match?(PageVisibility::ACTION_KEY)

      journey = Journey.launched.find_by(customer_id: @user.customer_id, key: key)
      journey if journey&.visible_to?(EntityAttributeAudience::MEMBER)
    end
  end
end
