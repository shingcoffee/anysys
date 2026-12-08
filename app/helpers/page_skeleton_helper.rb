# frozen_string_literal: true

# Submit label for generated page ERB (`page_submit_label(...)` from
# PageContentGenerator). Available on every `render inline:` path because
# controllers include all helpers by default.
module PageSkeletonHelper
  include ThemeResolver

  def page_submit_label(custom = nil)
    custom.presence || (@page_skeleton ? t(@page_skeleton.submit_label_key) : t("public_views.forms.submit"))
  end

  def page_skeleton_font_class(page)
    resolve_font_class(page&.configuration_json&.dig("theme") || {})
  end
end
