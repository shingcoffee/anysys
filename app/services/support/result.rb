# frozen_string_literal: true

module Support
  Result = Data.define(:success, :model, :errors, :messages) do
    def success? = success

    def self.ok(model = nil)
      new(success: true, model: model, errors: {}, messages: [])
    end

    def self.failure(messages, errors: {}, model: nil)
      new(success: false, model: model, errors: errors, messages: Array(messages))
    end
  end
end
