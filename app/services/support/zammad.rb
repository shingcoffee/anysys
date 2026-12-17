# frozen_string_literal: true

module Support
  module Zammad
    class Error < StandardError; end
    class NotConfigured < Error; end
    class IdentityConflict < Error; end
  end
end
