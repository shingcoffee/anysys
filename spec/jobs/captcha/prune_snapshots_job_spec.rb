# frozen_string_literal: true

require "rails_helper"

RSpec.describe Captcha::PruneSnapshotsJob do
  def snapshot_blob(key_prefix: Captcha::RequestSnapshot::BLOB_KEY_PREFIX, age:)
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("x"), filename: "x.txt",
                                                  key: "#{key_prefix}#{SecureRandom.uuid}")
    blob.update_columns(created_at: age.ago)
    blob
  end

  it "purges expired snapshot uploads and keeps live snapshots and other blobs" do
    expired = snapshot_blob(age: Captcha::ThrottlePresets::SNAPSHOT_TTL + 1.minute)
    live = snapshot_blob(age: 1.minute)
    other = snapshot_blob(key_prefix: "other/", age: 1.day)

    described_class.perform_now

    expect(ActiveStorage::Blob.where(id: [expired.id, live.id, other.id]).pluck(:id)).to contain_exactly(live.id, other.id)
  end

  it "is scheduled in production" do
    schedule = YAML.load_file(Rails.root.join("config/recurring.yml")).dig("production", "captcha_prune_snapshots")
    expect(schedule).to include("class" => described_class.name)
  end
end
