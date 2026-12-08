# frozen_string_literal: true

module PageSkeletons
  # Shown inside a skeleton when the page has no fields or content yet.
  class EmptyStateComponent < ApplicationComponent
    def call
      tag.div(class: "flex flex-col items-center gap-3 py-12 text-center") do
        safe_join([
          tag.span(render(IconComponent.new(name: "document", css: "size-5")),
                   class: "inline-flex size-10 items-center justify-center rounded-full bg-slate-100 text-slate-400"),
          tag.p(t("public_views.public_pages.empty"), class: "text-sm text-slate-500")
        ])
      end
    end
  end
end
