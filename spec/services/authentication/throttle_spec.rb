# frozen_string_literal: true

require "rails_helper"

RSpec.describe Authentication::Throttle do
  before { described_class.reset_store! }
  after  { described_class.reset_store! }

  let(:throttle) { described_class.new(key: "test:1", limit: 3, period: 15.minutes) }

  describe "#count" do
    it "is zero for a key with no recorded failures" do
      expect(throttle.count).to eq(0)
    end
  end

  # #admit! is for the failure-only MFA callers. Admission is the atomic
  # increment itself, so concurrent guesses cannot all pass an under-limit
  # read before any of them is recorded; a correct guess then #clear's.
  describe "#admit!" do
    it "reserves the slot it admits" do
      expect { throttle.admit! }.to change { throttle.count }.from(0).to(1)
    end

    it "admits exactly `limit` attempts per window" do
      expect(Array.new(3) { throttle.admit! }).to all(be true)
      expect(throttle.admit!).to be false
    end

    it "admits again once a correct guess clears the bucket" do
      2.times { throttle.admit! }
      throttle.clear
      expect(Array.new(3) { throttle.admit! }).to all(be true)
    end

    it "admits no more than `limit` concurrent callers" do
      described_class.store = ActiveSupport::Cache::MemoryStore.new
      gate = Queue.new
      threads = Array.new(12) do
        Thread.new do
          gate.pop
          described_class.new(key: "test:race", limit: 3, period: 15.minutes).admit!
        end
      end
      12.times { gate << true }

      expect(threads.map(&:value).count(true)).to eq(3)
    end
  end

  # #hit! is for the count-every-attempt callers (sign-in, password reset,
  # email flood). It increments and compares in one step, because the
  # check-then-record pair those callers used to run is not safe
  # under concurrency: N simultaneous requests all read the same under-limit
  # count and all pass, so the effective cap scaled with the attacker's
  # concurrency rather than holding at `limit`.
  describe "#hit!" do
    it "counts the attempt it is reporting on" do
      expect { throttle.hit! }.to change { throttle.count }.from(0).to(1)
    end

    it "allows exactly `limit` attempts through" do
      expect(Array.new(3) { throttle.hit! }).to all(be false)
    end

    it "reports a breach on the attempt after the limit" do
      3.times { throttle.hit! }
      expect(throttle.hit!).to be true
    end

    it "keeps reporting a breach for every subsequent attempt" do
      5.times { throttle.hit! }
      expect(throttle.hit!).to be true
    end

    it "does not share counts across keys" do
      other = described_class.new(key: "test:hit-other", limit: 3, period: 15.minutes)
      4.times { throttle.hit! }
      expect(other.hit!).to be false
    end

    it "lets attempts through again once the period elapses" do
      4.times { throttle.hit! }
      travel_to(20.minutes.from_now) do
        expect(throttle.hit!).to be false
      end
    end

    # The store's `increment` returns nil for a key that does not exist yet, so
    # the first attempt in a window has to seed the counter. Seeding must not
    # clobber a count another worker established in the same instant.
    it "does not lose a concurrent worker's count while seeding" do
      other = described_class.new(key: "test:1", limit: 3, period: 15.minutes)
      throttle.hit!
      other.hit!
      expect(throttle.count).to eq(2)
    end
  end

  describe ".mfa" do
    # Every second-factor surface — verify, enrol, disable, and the member
    # equivalents — shares one bucket per user, so attempts cannot be spread
    # across endpoints to multiply the brute-force budget.
    it "keys the bucket per user" do
      user  = create(:user)
      other = create(:user)

      described_class::MFA_LIMIT.times { described_class.mfa(user).admit! }

      expect(described_class.mfa(user).admit!).to be false
      expect(described_class.mfa(other).admit!).to be true
    end

    it "returns an equivalent bucket for repeated calls with the same user" do
      user = create(:user)
      described_class.mfa(user).admit!
      expect(described_class.mfa(user).count).to eq(1)
    end
  end

  describe "#clear" do
    it "resets the count back to zero" do
      3.times { throttle.admit! }
      throttle.clear
      expect(throttle.count).to eq(0)
      expect(throttle.admit!).to be true
    end
  end

  describe "key isolation" do
    it "does not share counts across different keys" do
      other = described_class.new(key: "test:2", limit: 3, period: 15.minutes)
      3.times { throttle.admit! }
      expect(other.count).to eq(0)
      expect(other.admit!).to be true
    end
  end

  describe "expiry" do
    it "resets the count after the period elapses" do
      throttle.admit!
      travel_to(20.minutes.from_now) do
        expect(throttle.count).to eq(0)
      end
    end
  end

  describe ".store" do
    it "falls back to a MemoryStore because Rails.cache is a NullStore in test" do
      expect(Rails.cache).to be_a(ActiveSupport::Cache::NullStore)
      expect(described_class.store).to be_a(ActiveSupport::Cache::MemoryStore)
    end

    it "memoizes the fallback store across instances until reset_store!" do
      store1 = described_class.store
      store2 = described_class.store
      expect(store1).to equal(store2)
    end

    it "is overridable for specs" do
      custom = ActiveSupport::Cache::MemoryStore.new
      described_class.store = custom
      expect(described_class.store).to equal(custom)
    end
  end
end
