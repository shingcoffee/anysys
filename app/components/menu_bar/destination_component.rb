# frozen_string_literal: true

module MenuBar
  # One destination row inside a menu bar popup: icon tile, label and optional
  # one-line summary. Shared by dropdown groups and the overflow "More" menu.
  class DestinationComponent < ApplicationComponent
    LINK_BASE = "group/child flex items-center gap-3 rounded-lg p-2.5 no-underline transition-colors " \
                "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-accent"
    ICON_BASE = "flex size-9 shrink-0 items-center justify-center rounded-lg border transition-colors"
    ICON_ACTIVE = "border-accent-muted bg-surface text-accent"
    ICON_IDLE = "border-border-subtle bg-canvas-elevated text-text-secondary group-hover/child:text-text-primary"

    def initialize(item:, path:, active:)
      @item = item
      @path = path
      @active = active
    end

    attr_reader :item, :path

    def active? = @active

    def link_classes
      "#{LINK_BASE} #{active? ? 'bg-accent-subtle' : 'hover:bg-surface-hover'}"
    end

    def icon_classes
      "#{ICON_BASE} #{active? ? ICON_ACTIVE : ICON_IDLE}"
    end

    def label_classes
      "block text-sm font-medium #{active? ? 'text-accent-text' : 'text-text-primary'}"
    end
  end
end
