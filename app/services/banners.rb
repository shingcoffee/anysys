# frozen_string_literal: true

# Unified admin-shell banners. Each source under app/services/banners/sources/
# turns its own domain state into Banners::Message values; Banners::Resolver
# merges, filters dismissals, orders and caps them; Banners::StackComponent
# renders every message the same way.
module Banners
  # Display order, most urgent first.
  SEVERITIES = %i[critical warning info promotion].freeze

  # Message keys name both a DOM node and a stored dismissal row.
  KEY_FORMAT = /\A[a-z0-9_]+(-[a-z0-9_]+)*\z/
  KEY_MAX_LENGTH = 100
end
