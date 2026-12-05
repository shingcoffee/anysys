# frozen_string_literal: true

require "rails_helper"

RSpec.describe AiAssistant::Subsystems::Fanout do
  def drained(queue) = Array.new(queue.size) { queue.pop }

  it "runs every item, several at once, on no more threads than allowed" do
    together = Concurrent::CyclicBarrier.new(2)
    met = Queue.new
    ran = Queue.new

    finished = described_class.call([1, 2, 3, 4], threads: 2) do |item|
      met << together.wait(5) if item <= 2
      ran << [item, Thread.current]
      true
    end

    expect(finished).to be(true)
    expect(drained(met)).to eq([true, true])
    items, threads = drained(ran).transpose
    expect(items).to contain_exactly(1, 2, 3, 4)
    expect(threads.uniq.size).to eq(2)
    expect(threads).not_to include(Thread.current)
  end

  it "gives each thread the caller's customer, locale and database" do
    customer = create(:customer)
    seen = Queue.new

    Current.set(customer: customer) do
      I18n.with_locale(:"zh-CN") do
        described_class.call([1, 2], threads: 2) { seen << [Current.customer, I18n.locale, Customer.exists?(customer.id)] }
      end
    end

    expect(drained(seen)).to eq([[customer, :"zh-CN", true]] * 2)
  end

  it "starts no item once one returns false" do
    ran = Queue.new

    finished = described_class.call([1, 2, 3], threads: 1) do |item|
      ran << item
      item != 1
    end

    expect(finished).to be(false)
    expect(drained(ran)).to eq([1])
  end

  it "lets the running items finish, starts no other, then raises the first error" do
    together = Concurrent::CyclicBarrier.new(2)
    ran = Queue.new

    expect do
      described_class.call([1, 2, 3], threads: 2) do |item|
        together.wait(5)
        raise ArgumentError, "boom" if item == 1

        sleep 0.1
        ran << item
      end
    end.to raise_error(ArgumentError, "boom")
    expect(drained(ran)).to eq([2])
  end

  it "does nothing for no items" do
    expect(described_class.call([], threads: 3) { raise "never" }).to be(true)
  end
end
