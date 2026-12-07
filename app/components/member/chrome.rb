# frozen_string_literal: true

module Member
  # Presentation for /:cid/member/* and the /auth/* pages. Both wear the
  # platform brand — the violet Sapphire mark — rather than the customer's
  # public website theme, so every tenant's portal looks like the product.
  class Chrome < Websites::PublicComponent
    BRAND_TOKENS = {
      "appearance" => "light",
      "accent" => "violet",
      "type" => "sans",
      "density" => "spacious",
      "corners" => "soft",
      "neutral" => "neutral"
    }.freeze

    def self.brand_theme
      Websites::Theme.new(BRAND_TOKENS)
    end

    def initialize(theme = self.class.brand_theme)
      @theme = theme
      @customer_id = nil
    end

    def card_class(density = :default)
      padding =
        case density.to_sym
        when :flush   then "p-0 overflow-hidden"
        when :compact then "p-5"
        else "p-5 sm:p-6"
        end
      "rounded-xl #{card_border_class} #{padding}"
    end

    # Portal-sized buttons; the site's h-12 marketing pills are too heavy
    # next to the sidebar, and rounded-lg matches the inputs beside them.
    def button_base_class
      "inline-flex h-10 w-full sm:w-auto items-center justify-center gap-2 rounded-lg px-4 text-site-sm font-medium transition-colors duration-200 " \
        "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-offset-2 #{focus_ring_class} #{ring_offset_class}"
    end

    def primary_button_class
      tone =
        if theme.dark?
          "bg-violet-500 text-white hover:bg-violet-400 active:bg-violet-600"
        else
          "bg-member-accent text-white shadow-sm shadow-member-accent-ink/25 hover:bg-member-accent-hover active:bg-member-accent-active"
        end
      "#{button_base_class} #{tone}"
    end

    # The /auth/* card: a touch more lift than portal cards.
    def auth_card_class
      if theme.dark?
        "rounded-2xl bg-white/[0.03] p-6 ring-1 ring-inset ring-white/[0.08] shadow-2xl shadow-black/40 sm:p-8"
      else
        "rounded-2xl bg-white p-6 ring-1 ring-neutral-900/[0.06] " \
          "shadow-[0_1px_2px_rgb(15_23_42/0.04),0_24px_48px_-20px_rgb(76_29_149/0.22)] sm:p-8"
      end
    end

    # The /auth/* canvas: the portal grey under a faint brand-violet wash at the top.
    def auth_canvas_class
      wash =
        if theme.dark?
          "bg-[radial-gradient(ellipse_70%_45%_at_50%_0%,rgb(167_139_250/0.12),transparent_70%)]"
        else
          "bg-[radial-gradient(ellipse_70%_45%_at_50%_0%,rgb(124_58_237/0.09),transparent_70%)]"
        end
      "#{canvas_class} #{wash}"
    end

    # Auth fields carry a leading icon; `peer` lets the icon follow focus.
    def auth_input_class
      "peer #{input_class.sub("px-3.5", "pl-10 pr-3.5")}"
    end

    def auth_input_icon_class
      tone = theme.dark? ? "text-neutral-500 peer-focus:text-violet-300" : "text-neutral-400 peer-focus:text-member-accent"
      "pointer-events-none absolute left-3.5 top-1/2 size-4 -translate-y-1/2 transition-colors #{tone}"
    end

    # Auth buttons match the height of the auth fields above them.
    def auth_button_class(kind = :primary)
      block_button_class(kind).sub("h-10", "h-11")
    end

    def accent_dot_class
      theme.dark? ? theme.accent_dot_class : "bg-member-accent"
    end

    # Text links and inline actions in the brand violet.
    def accent_text_class
      theme.dark? ? theme.kicker_class : "text-member-accent-text"
    end

    def accent_soft_class
      theme.dark? ? theme.accent_soft_class : "bg-member-accent-subtle text-member-accent-ink"
    end

    def checkbox_class
      "size-4 cursor-pointer rounded border-neutral-300 #{theme.dark? ? "accent-violet-400" : "accent-member-accent"}"
    end

    def ring_offset_class
      theme.dark? ? "focus-visible:ring-offset-neutral-950" : "focus-visible:ring-offset-white"
    end

    def canvas_class
      theme.dark? ? "bg-neutral-950" : "bg-neutral-50"
    end

    def bar_height_class
      "h-16"
    end

    def sidebar_class
      theme.dark? ? "bg-neutral-950 border-r border-white/[0.08]" : "bg-white border-r border-neutral-900/[0.06]"
    end

    def topbar_class
      if theme.dark?
        "bg-neutral-950/80 backdrop-blur-xl backdrop-saturate-150 border-b border-white/[0.08]"
      else
        "bg-neutral-50/80 backdrop-blur-xl backdrop-saturate-150 border-b border-neutral-900/[0.06]"
      end
    end

    def sidebar_group_label_class
      "px-2.5 text-[0.6875rem] font-semibold uppercase tracking-[0.08em] #{muted_class}"
    end

    def sidebar_link_class(current:)
      "group relative flex h-9 min-w-0 items-center gap-2.5 rounded-lg px-2.5 text-site-sm transition-colors duration-150 " \
        "focus-visible:outline-none focus-visible:ring-2 #{focus_ring_class} #{nav_tone(current)}"
    end

    # Accent rail on the sidebar's left edge beside the current item.
    def sidebar_indicator_class
      "absolute inset-y-2 -left-3 w-[3px] rounded-r-full #{accent_dot_class}"
    end

    def sidebar_icon_class(current:)
      tone =
        if current
          theme.dark? ? theme.kicker_class : "text-member-accent"
        else
          theme.dark? ? "text-neutral-500 group-hover:text-neutral-300" : "text-neutral-400 group-hover:text-neutral-600"
        end
      "size-[1.125rem] shrink-0 transition-colors duration-150 #{tone}"
    end

    # Nested entries under a collapsible parent, hung off a guide line.
    def sidebar_sub_link_class(current:)
      "relative flex h-8 min-w-0 items-center rounded-md px-2.5 text-site-sm transition-colors duration-150 " \
        "focus-visible:outline-none focus-visible:ring-2 #{focus_ring_class} #{nav_tone(current)}"
    end

    # Sits over the guide line beside the current nested entry.
    def sidebar_sub_indicator_class
      "absolute inset-y-1.5 -left-[9px] w-[2px] rounded-full #{accent_dot_class}"
    end

    def sidebar_guide_class
      "ml-[1.15rem] border-l pl-2 #{hairline_class}"
    end

    def nav_user_button_class(active: false)
      tone =
        if theme.dark?
          active ? "bg-white/[0.08]" : "hover:bg-white/[0.05] aria-expanded:bg-white/[0.05]"
        else
          active ? "bg-neutral-900/[0.05]" : "hover:bg-neutral-900/[0.035] aria-expanded:bg-neutral-900/[0.035]"
        end
      "flex w-full min-w-0 items-center gap-3 rounded-lg p-2 text-left transition-colors duration-150 " \
        "focus-visible:outline-none focus-visible:ring-2 #{focus_ring_class} #{tone}"
    end

    def menu_icon_item_class(current: false)
      tone =
        if theme.dark?
          current ? "bg-white/[0.06] text-white" : "text-white/80 hover:bg-white/[0.06] hover:text-white"
        else
          current ? "bg-neutral-900/[0.04] text-neutral-950" : "text-neutral-700 hover:bg-neutral-900/[0.04] hover:text-neutral-950"
        end
      "flex items-center gap-2.5 rounded-md px-2.5 py-2 text-site-sm font-medium transition-colors #{tone}"
    end

    def menu_icon_danger_class
      tone = theme.dark? ? "text-rose-300 hover:bg-rose-400/10" : "text-rose-700 hover:bg-rose-50"
      "flex items-center gap-2.5 rounded-md px-2.5 py-2 text-site-sm font-medium transition-colors #{tone}"
    end

    def sidebar_count_class
      tone = theme.dark? ? "bg-white/[0.06] text-neutral-400" : "bg-neutral-900/[0.05] text-neutral-500"
      "rounded-full px-1.5 py-px text-[0.6875rem] font-medium tabular-nums #{tone}"
    end

    def sidebar_filter_class
      tone =
        if theme.dark?
          "bg-white/[0.04] text-white ring-white/10 placeholder:text-neutral-500 focus:ring-white/30"
        else
          "bg-neutral-900/[0.03] text-neutral-950 ring-neutral-900/[0.06] placeholder:text-neutral-400 focus:bg-white focus:ring-neutral-900/20"
        end
      "h-8 w-full rounded-lg pl-8 pr-2.5 text-site-sm ring-1 ring-inset outline-none transition [&::-webkit-search-cancel-button]:hidden #{tone}"
    end

    def breadcrumb_current_class
      "min-w-0 truncate text-site-sm font-medium #{theme.dark? ? "text-white" : "text-neutral-950"}"
    end

    def breadcrumb_link_class
      "shrink-0 rounded-md text-site-sm transition-colors #{muted_class} #{link_hover_class} focus-visible:outline-none focus-visible:ring-2 #{focus_ring_class}"
    end

    # A whole card that is one link: lifts its border on hover.
    def link_card_class
      hover = theme.dark? ? "hover:ring-white/20 hover:bg-white/[0.05]" : "hover:ring-neutral-900/[0.14] hover:shadow-md hover:shadow-neutral-900/[0.04]"
      "group block #{card_class(:compact)} transition duration-200 #{hover} focus-visible:outline-none focus-visible:ring-2 #{focus_ring_class}"
    end

    def nav_row_class
      hover = theme.dark? ? "hover:bg-white/[0.04]" : "hover:bg-neutral-900/[0.03]"
      "group flex items-center justify-between gap-3 rounded-lg px-3 py-2.5 text-site-sm font-medium transition-colors #{hover} " \
        "focus-visible:outline-none focus-visible:ring-2 #{focus_ring_class}"
    end

    def card_footer_class
      surface = theme.dark? ? "bg-white/[0.02]" : "bg-neutral-50/80"
      "flex flex-col-reverse gap-2 border-t px-5 py-4 sm:flex-row sm:items-center sm:justify-end sm:px-6 #{hairline_class} #{surface}"
    end

    def setting_row_class
      "flex flex-col gap-4 px-5 py-5 sm:flex-row sm:items-center sm:gap-6 sm:px-6"
    end

    def neutral_well_class
      theme.dark? ? "bg-white/[0.06] text-neutral-300" : "bg-neutral-900/[0.04] text-neutral-600"
    end

    def callout_class(tone = :warning)
      surface =
        if tone == :warning
          theme.dark? ? "bg-amber-400/[0.06] ring-amber-400/20" : "bg-amber-50/70 ring-amber-900/10"
        else
          theme.dark? ? "bg-white/[0.03] ring-white/[0.08]" : "bg-white ring-neutral-900/[0.07]"
        end
      "flex flex-col gap-4 rounded-xl p-5 ring-1 ring-inset sm:flex-row sm:items-center sm:gap-5 sm:p-6 #{surface}"
    end

    def drawer_panel_class
      "#{theme.dark? ? "bg-neutral-950 text-white" : "bg-white text-neutral-950"} shadow-2xl shadow-neutral-950/20"
    end

    def nav_button_class
      tone = theme.dark? ? "hover:bg-white/10 text-white/80 hover:text-white focus-visible:ring-white/40" : "hover:bg-neutral-900/[0.04] text-neutral-600 hover:text-neutral-950 focus-visible:ring-neutral-900/20"
      "inline-flex size-10 shrink-0 items-center justify-center rounded-lg transition-colors focus-visible:outline-none focus-visible:ring-2 #{tone}"
    end

    def skip_link_class
      "sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:z-[60] focus:rounded-lg focus:px-4 focus:py-2 focus:text-site-sm focus:font-medium focus:ring-1 #{menu_panel_class}"
    end

    def focus_ring_class
      theme.dark? ? "focus-visible:ring-violet-300/60" : "focus-visible:ring-member-accent/50"
    end

    def kicker_pill_class
      ring = theme.dark? ? "ring-white/10 bg-white/[0.04] text-neutral-200" : "ring-neutral-900/10 bg-white text-neutral-700"
      "inline-flex items-center gap-2 rounded-full px-3 py-1 text-site-xs font-medium ring-1 ring-inset #{ring}"
    end

    def well_shape_class
      "inline-flex size-9 shrink-0 items-center justify-center rounded-lg"
    end

    def icon_well_class
      "#{well_shape_class} #{accent_soft_class}"
    end

    def avatar_class
      "inline-flex items-center justify-center rounded-full font-medium #{accent_soft_class}"
    end

    def form_label_class(required: false)
      base = "mb-1.5 block text-site-sm font-medium"
      required ? "#{base} form-label-required" : base
    end

    def input_class
      if theme.dark?
        "w-full rounded-lg bg-white/[0.04] px-3.5 py-2.5 text-site-base text-white ring-1 ring-inset ring-white/15 outline-none transition placeholder:text-neutral-500 focus:ring-2 focus:ring-violet-400 read-only:opacity-70"
      else
        "w-full rounded-lg bg-white px-3.5 py-2.5 text-site-base text-neutral-950 shadow-xs ring-1 ring-inset ring-neutral-900/10 outline-none transition placeholder:text-neutral-400 " \
          "hover:ring-neutral-900/20 focus:ring-2 focus:ring-member-accent focus:shadow-[0_0_0_4px_rgb(124_58_237/0.12)] read-only:bg-neutral-50 read-only:text-neutral-500"
      end
    end

    def code_class
      surface = theme.dark? ? "bg-white/[0.04] ring-white/15" : "bg-neutral-50 ring-neutral-900/10"
      "inline-block max-w-full break-all rounded-lg px-3 py-2 font-mono text-site-sm tracking-[0.08em] ring-1 ring-inset select-all #{surface}"
    end

    def menu_panel_class
      if theme.dark?
        "bg-neutral-950 text-white shadow-2xl shadow-black/30 ring-white/10"
      else
        "bg-white text-neutral-950 shadow-xl shadow-neutral-900/[0.08] ring-neutral-900/10"
      end
    end

    def menu_item_class
      if theme.dark?
        "block px-4 py-2.5 text-site-sm text-white/80 transition-colors hover:bg-white/[0.06] hover:text-white"
      else
        "block px-4 py-2.5 text-site-sm text-neutral-600 transition-colors hover:bg-neutral-50 hover:text-neutral-950"
      end
    end

    def menu_danger_class
      if theme.dark?
        "block px-4 py-2.5 text-site-sm text-rose-300 transition-colors hover:bg-rose-400/10"
      else
        "block px-4 py-2.5 text-site-sm text-rose-700 transition-colors hover:bg-rose-50"
      end
    end

    def block_button_class(kind = :primary)
      source = kind == :secondary ? secondary_button_class : primary_button_class
      source.sub("w-full sm:w-auto", "w-full")
    end

    def danger_link_class
      "inline-flex items-center text-site-sm font-medium #{theme.dark? ? "text-rose-300 hover:text-rose-200" : "text-rose-700 hover:text-rose-800"}"
    end

    def error_text_class
      "text-site-xs #{theme.dark? ? "text-rose-300" : "text-rose-700"}"
    end

    def danger_quiet_class
      if theme.dark?
        "inline-flex h-10 items-center justify-center rounded-lg px-4 text-site-sm font-medium text-rose-300 transition-colors hover:bg-rose-400/10"
      else
        "inline-flex h-10 items-center justify-center rounded-lg px-4 text-site-sm font-medium text-rose-700 transition-colors hover:bg-rose-50"
      end
    end

    def notice_class
      "rounded-xl px-4 py-3 text-site-sm ring-1 ring-inset #{accent_soft_class} #{theme.dark? ? "ring-white/10" : "ring-current/10"}"
    end

    def alert_class
      if theme.dark?
        "rounded-xl bg-rose-400/10 px-4 py-3 text-site-sm text-rose-200 ring-1 ring-inset ring-rose-400/20"
      else
        "rounded-xl bg-rose-50 px-4 py-3 text-site-sm text-rose-800 ring-1 ring-inset ring-rose-200"
      end
    end

    def pager_link_class
      hover = theme.dark? ? "hover:bg-white/10" : "hover:bg-neutral-900/[0.04]"
      "inline-flex h-9 items-center gap-1 rounded-lg px-3 text-site-sm font-medium transition-colors #{accent_text_class} #{hover}"
    end

    def table_header_class
      "px-5 py-3 text-site-xs font-medium uppercase tracking-[0.06em] #{muted_class}"
    end

    def table_head_class
      theme.dark? ? "bg-white/[0.02]" : "bg-neutral-50/70"
    end

    def table_divide_class
      theme.dark? ? "divide-y divide-white/[0.08]" : "divide-y divide-neutral-900/[0.08]"
    end

    def table_row_class
      hover = theme.dark? ? "hover:bg-white/[0.03]" : "hover:bg-neutral-50"
      "transition-colors #{hover}"
    end

    def list_row_class
      "flex items-center justify-between gap-4 py-3.5"
    end

    def label_class
      "text-site-xs font-medium uppercase tracking-[0.06em] #{muted_class}"
    end

    def title_class
      "text-balance text-site-2xl leading-tight sm:text-site-3xl #{headline_font_class}"
    end

    def section_title_class
      "text-site-lg leading-snug #{headline_font_class}"
    end

    def subhead_class
      "max-w-2xl text-site-base #{body_text_class}"
    end

    def body_copy_class
      "text-site-sm leading-relaxed #{body_text_class}"
    end

    def success_well_class
      theme.dark? ? "bg-emerald-400/10 text-emerald-200" : "bg-emerald-50 text-emerald-800"
    end

    def warning_well_class
      theme.dark? ? "bg-amber-400/10 text-amber-200" : "bg-amber-50 text-amber-800"
    end

    def value_tone_class(tone)
      case tone
      when :success then theme.dark? ? "text-emerald-300" : "text-emerald-700"
      when :warning then theme.dark? ? "text-amber-300" : "text-amber-700"
      else ""
      end
    end

    private

    def nav_tone(current)
      if current
        theme.dark? ? "bg-violet-400/10 font-semibold text-white" : "bg-member-accent-subtle font-semibold text-member-accent-ink"
      else
        theme.dark? ? "font-medium text-neutral-400 hover:bg-white/[0.04] hover:text-white" : "font-medium text-neutral-600 hover:bg-neutral-900/[0.035] hover:text-neutral-950"
      end
    end
  end
end
