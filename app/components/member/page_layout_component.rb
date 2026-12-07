# frozen_string_literal: true

module Member
  # The unified member page template. Every member-facing view renders
  # through this component. header (a PageHeaderComponent, which brings its
  # own bottom margin) and hero span the full width above the columns. With
  # an aside, primary and aside split 8/4 from xl up (the sidebar already
  # takes width at lg) and stack below; without one, primary spans the full
  # content column.
  class PageLayoutComponent < ApplicationComponent
    renders_one :header
    renders_one :hero
    renders_one :primary
    renders_one :aside
  end
end
