# frozen_string_literal: true

module Member
  # Left navigation for /:cid/member/*: brand, the menu in sections (the lead
  # links, then one labelled section per domain; Member::Navigation::Sections),
  # and the account switcher pinned to the footer. Member::ShellComponent
  # renders it as a sticky column on desktop and inside the mobile drawer
  # (drawer: true adds the close button and closes the drawer when a link is
  # followed).
  class SidebarComponent < ApplicationComponent
    include UsesSiteChrome

    # Also the icon catalog the member surface settings form offers.
    ICON_PATHS = {
      home:            "M3 10.5L12 3l9 7.5M5 9.5V21h5v-6h4v6h5V9.5",
      document_text:   "M9 12h6m-6 4h6M7 3h7l5 5v13a1 1 0 01-1 1H7a1 1 0 01-1-1V4a1 1 0 011-1z",
      credit_card:     "M2 8h20M2 12h20M5 6h14a3 3 0 013 3v6a3 3 0 01-3 3H5a3 3 0 01-3-3V9a3 3 0 013-3z",
      user:            "M16 14a4 4 0 10-8 0M12 11a3 3 0 100-6 3 3 0 000 6zM4 21a8 8 0 0116 0",
      shield_check:    "M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6l8-3zM9 12l2 2 4-4",
      rectangle_stack: "M6 6.878V6a2.25 2.25 0 012.25-2.25h7.5A2.25 2.25 0 0118 6v.878m-12 0c.235-.083.487-.128.75-.128h10.5c.263 0 .515.045.75.128m-12 0A2.25 2.25 0 004.5 9v.878m13.5-3A2.25 2.25 0 0119.5 9v.878m0 0a2.246 2.246 0 00-.75-.128H5.25c-.263 0-.515.045-.75.128m15 0A2.25 2.25 0 0121 12v6a2.25 2.25 0 01-2.25 2.25H5.25A2.25 2.25 0 013 18v-6c0-.98.626-1.813 1.5-2.122"
    }.freeze

    # Menus with at least this many entries get a search box.
    FILTER_THRESHOLD = 10

    def initialize(customer:, user:, sections:, account_items:, current_key:, drawer: false)
      @customer      = customer
      @user          = user
      @sections      = sections
      @account_items = account_items
      @current_key   = current_key
      @drawer        = drawer
    end

    attr_reader :customer, :user, :sections, :account_items, :current_key

    def drawer? = @drawer

    def filterable? = sections.sum { |section| section.items.size } >= FILTER_THRESHOLD

    def scroll_key = drawer? ? "member-drawer" : "member-desktop"

    # The desktop sidebar and the drawer render together, so ids carry the scroll key.
    def section_label_id(section) = "#{scroll_key}-#{section.key}"

    def list_aria(section)
      section.lead? ? { label: t("member.sidebar.menu_label") } : { labelledby: section_label_id(section) }
    end

    # A search for the section name finds every entry in it.
    def search_text(item, section) = [item.label, section.label].compact.join(" ")

    def link(item)
      Member::SidebarLinkComponent.new(item: item, customer: customer, current: item.key == current_key,
                                       data: link_data)
    end

    def user_menu
      Member::UserMenuComponent.new(customer: customer, user: user, items: account_items,
                                    current_key: current_key, link_data: link_data)
    end

    def home_path = "/#{customer.id}/member"

    def link_data
      drawer? ? { action: "click->website-nav#close" } : {}
    end
  end
end
