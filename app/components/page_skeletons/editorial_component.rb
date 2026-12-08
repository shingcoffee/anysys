# frozen_string_literal: true

module PageSkeletons
  class EditorialComponent < BaseComponent
    def article_classes
      "relative mx-auto w-full min-w-0 max-w-3xl px-5 pb-20 pt-10 sm:px-8 sm:pt-14"
    end

    # Editorial forms sit on the page; a dark backdrop gets a light card so
    # the fields stay legible.
    def form_surface_classes
      dark_chrome? && !success? ? form_card_classes : ""
    end

    # Long-form styling for rich content inside the form body only, so it
    # never overrides the header, intro, or highlight list markup.
    def prose_classes
      "[&_h2]:mt-12 [&_h2]:font-serif [&_h2]:text-2xl [&_h2]:font-semibold [&_h2]:tracking-tight [&_h2]:text-stone-900 sm:[&_h2]:text-3xl " \
        "[&_h3]:mt-8 [&_h3]:font-serif [&_h3]:text-xl [&_h3]:font-semibold [&_h3]:text-stone-900 " \
        "[&_p]:mt-4 [&_p]:text-[17px] [&_p]:leading-[1.75] [&_p]:text-stone-700 " \
        "[&_blockquote]:relative [&_blockquote]:my-10 [&_blockquote]:overflow-hidden [&_blockquote]:rounded-2xl [&_blockquote]:px-6 [&_blockquote]:py-7 [&_blockquote]:text-white sm:[&_blockquote]:px-10 sm:[&_blockquote]:py-9 " \
        "[&_ul]:mt-6 [&_ol]:mt-6 [&_li]:mt-2 [&_li]:text-[17px] [&_li]:leading-relaxed [&_li]:text-stone-700"
    end
  end
end
