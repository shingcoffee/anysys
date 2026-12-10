# frozen_string_literal: true

module Customers
  # Deletes the stored bytes of blobs whose rows Customers::Purge removed. The
  # rows are gone by the time this runs, so it carries service names and keys
  # instead of GlobalIDs. Deletes are idempotent, so a retry repeats safely.
  class PurgeFilesJob < ApplicationJob
    queue_as :default

    retry_on StandardError, wait: :polynomially_longer, attempts: 10

    def perform(files)
      files.each do |file|
        service = ActiveStorage::Blob.services.fetch(file.fetch("service_name"))
        key = file.fetch("key")
        service.delete(key)
        service.delete_prefixed("variants/#{key}/")
      end
    end
  end
end
