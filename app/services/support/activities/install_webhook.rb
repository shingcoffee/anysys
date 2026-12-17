# frozen_string_literal: true

module Support
  module Activities
    class InstallWebhook < Base
      WEBHOOK_NAME = "Anysys support"
      TRIGGER_NAME = "Anysys support index"

      def call
        return failure(:not_configured) unless settings.configured?
        return failure(:callback_url_missing) if settings.webhook_url.blank?

        with_zammad(detailed: true) do
          Support::Zammad::Connection.open { |client| install!(client) }
          Result.ok(settings)
        end
      end

      private

      def install!(client)
        secret = settings.webhook_secret.presence || SecureRandom.hex(32)
        webhook = upsert(client.webhook, settings.zammad_webhook_id, webhook_attributes(secret))
        trigger = upsert(client.trigger, settings.zammad_trigger_id, trigger_attributes(webhook.id))
        settings.update!(webhook_secret: secret, zammad_webhook_id: webhook.id, zammad_trigger_id: trigger.id)
      end

      def upsert(resource, id, attrs)
        update(resource, id, attrs) || resource.create(attrs)
      end

      # nil when the record we installed before is gone or rejects the update.
      def update(resource, id, attrs)
        return if id.blank?

        record = resource.find(id)
        attrs.each { |key, value| record.public_send("#{key}=", value) }
        record.save
        record
      rescue ZammadAPI::Error
        nil
      end

      def webhook_attributes(secret)
        {
          name: WEBHOOK_NAME,
          endpoint: settings.webhook_url,
          signature_token: secret,
          ssl_verify: settings.webhook_url.start_with?("https://"),
          active: true
        }
      end

      def trigger_attributes(webhook_id)
        {
          name: TRIGGER_NAME,
          active: true,
          # Zammad's selector matches `ticket.action` only against a single string; an
          # array never matches. Creates are indexed from the API response instead.
          condition: {
            "ticket.action" => { "operator" => "is", "value" => "update" }
          },
          execution_condition_mode: "selective",
          perform: {
            "notification.webhook" => { "webhook_id" => webhook_id }
          }
        }
      end
    end
  end
end
