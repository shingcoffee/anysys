# frozen_string_literal: true

module Captcha
  # Recurring cleanup (config/recurring.yml: captcha_prune_snapshots) for
  # snapshot uploads whose challenge was abandoned before replay.
  class PruneSnapshotsJob < ApplicationJob
    queue_as :default

    def perform = Captcha::RequestSnapshot.prune_orphans!
  end
end
