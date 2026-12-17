# frozen_string_literal: true

class MenuBarComponent < ApplicationComponent
  UTILITY_KEYS = %i[settings maintenance].freeze

  TAB_BASE = "group/tab relative flex h-12 shrink-0 cursor-pointer list-none items-center px-0.5 no-underline " \
             "focus-visible:outline-none [&::-webkit-details-marker]:hidden"
  TAB_INDICATOR = "after:absolute after:inset-x-2 after:bottom-0 after:h-0.5 after:rounded-full after:bg-accent"
  # The More tab carries the indicator when the current destination has moved
  # into it; menu_overflow_controller.js sets its aria-current.
  MORE_TAB = "#{TAB_BASE} aria-[current=page]:after:absolute aria-[current=page]:after:inset-x-2 " \
             "aria-[current=page]:after:bottom-0 aria-[current=page]:after:h-0.5 aria-[current=page]:after:rounded-full " \
             "aria-[current=page]:after:bg-accent"
  LABEL_BASE = "flex items-center gap-2 whitespace-nowrap rounded-md px-2 py-1.5 text-sm xl:px-2.5 font-medium transition-colors " \
               "group-hover/tab:bg-surface-hover group-focus-visible/tab:ring-2 group-focus-visible/tab:ring-accent"
  LABEL_ACTIVE = "text-text-primary [&>svg:first-child]:text-accent"
  LABEL_IDLE = "text-text-secondary group-hover/tab:text-text-primary group-open:bg-surface-hover group-open:text-text-primary"
  MORE_LABEL = "#{LABEL_BASE} #{LABEL_IDLE} group-aria-[current=page]/tab:text-text-primary " \
               "group-aria-[current=page]/tab:[&>svg:first-child]:text-accent"

  PANEL = "absolute left-0 z-20 mt-1 w-72 rounded-xl border border-border-subtle bg-surface p-1.5 shadow-float"
  TOOLTIP = "pointer-events-none absolute right-0 top-full z-40 mt-1 whitespace-nowrap rounded-md bg-text-primary px-2 py-1 " \
            "text-xs font-medium text-surface opacity-0 shadow-float transition-opacity group-hover/tab:opacity-100 " \
            "group-hover/tab:delay-300 group-focus-visible/tab:opacity-100 xl:hidden"

  def initialize(customer:, items:, current_menu_item:, current_path: nil)
    @customer = customer
    @items = items || []
    @current_menu_item = current_menu_item
    @current_path = current_path.to_s
  end

  attr_reader :customer, :items, :current_menu_item, :current_path

  def render?
    items.any?
  end

  def path_for(item) = item.path_for(customer)

  def primary_items
    items.reject { |item| UTILITY_KEYS.include?(item.key) }
  end

  def utility_items
    items.select { |item| UTILITY_KEYS.include?(item.key) }
  end

  def active_item?(item)
    item.key == active_key
  end

  def tab_classes(item)
    active_item?(item) ? "#{TAB_BASE} #{TAB_INDICATOR}" : TAB_BASE
  end

  def label_classes(item)
    "#{LABEL_BASE} #{active_item?(item) ? LABEL_ACTIVE : LABEL_IDLE}"
  end

  def chevron
    tag.svg(tag.path("stroke-linecap": "round", "stroke-linejoin": "round", d: "m6 9 6 6 6-6"),
            class: "size-3.5 text-text-muted transition-transform duration-200 group-open:rotate-180",
            viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", "stroke-width": "2", "aria-hidden": "true")
  end

  private

  def active_key
    @active_key ||= items.find { |item| item.active_for?(customer, current_path) }&.key || current_menu_item
  end
end
