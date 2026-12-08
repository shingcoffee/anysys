# frozen_string_literal: true

module PageSkeletons
  module Activities
    class Save
      Result = Struct.new(:success?, :model, :errors, keyword_init: true)

      def self.call(skeleton:, params:) = new(skeleton: skeleton, params: params).call

      def initialize(skeleton:, params:)
        @skeleton = skeleton
        @params = params.to_h.stringify_keys
      end

      def call
        attrs = attributes
        contract = Contracts::Skeleton.new(@skeleton)
        unless contract.validate(attrs)
          @skeleton.assign_attributes(attrs.except("key"))
          contract.errors.each { |error| @skeleton.errors.add(error.attribute, error.message) }
          return Result.new(success?: false, model: @skeleton, errors: @skeleton.errors.messages.to_h)
        end

        contract.sync
        @skeleton.save!
        Result.new(success?: true, model: @skeleton, errors: {})
      rescue ActiveRecord::RecordNotUnique
        @skeleton.errors.add(:key, I18n.t("page_skeletons.errors.key_taken"))
        Result.new(success?: false, model: @skeleton, errors: @skeleton.errors.messages.to_h)
      end

      private

      def attributes
        input = @params
        {
          "key" => @skeleton.new_record? ? input.fetch("key", @skeleton.key).to_s.strip : @skeleton.key,
          "name" => input.fetch("name", @skeleton.name).to_s.strip,
          "description" => input.fetch("description", @skeleton.description).to_s.strip.presence,
          "category" => input.fetch("category", @skeleton.category).to_s.presence || PageSkeleton::CATEGORIES.first,
          "frame" => input.fetch("frame", @skeleton.frame).to_s.presence || PageSkeletons::AUTO,
          "position" => integer_value(input, "position", @skeleton.position),
          "archived" => boolean_value(input, "archived", @skeleton.archived),
          "tokens" => tokens_value(input.key?("tokens") ? input["tokens"] : @skeleton.tokens)
        }
      end

      # A non-Hash reaches the contract unchanged so it fails as invalid tokens.
      def tokens_value(raw)
        raw.is_a?(Hash) ? Tokens.normalize(raw) : raw
      end

      def integer_value(input, key, fallback)
        return fallback unless input.key?(key)

        input[key].to_i
      end

      def boolean_value(input, key, fallback)
        return fallback unless input.key?(key)

        ActiveModel::Type::Boolean.new.cast(input[key])
      end
    end
  end
end
