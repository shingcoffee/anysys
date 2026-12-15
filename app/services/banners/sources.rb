# frozen_string_literal: true

module Banners
  # Registry of banner sources. Adding a source is one file under
  # app/services/banners/sources/ that extends Base and calls `register!`.
  module Sources
    extend PluginRegistry.build(label: "banner source", dir: "app/services/banners/sources", defaults: false)
  end
end
