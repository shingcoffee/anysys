# frozen_string_literal: true

require "rails_helper"

RSpec.describe Admin::Modules::PageComponent, type: :component do
  it "renders the title with a tinted module icon" do
    render_inline(
      described_class.new(
        module_key: "authentication",
        breadcrumbs: [{ label: "Users" }],
        title: "Users",
        description: "Manage users"
      )
    ) { "body" }

    expect(page).to have_css("h1", text: "Users")
    expect(page).to have_text("Manage users")
    expect(page).to have_css("span.size-10.bg-danger-subtle")
    expect(page).to have_text("body")
  end

  it "uses the default cube well when no module key is given" do
    render_inline(
      described_class.new(
        breadcrumbs: [{ label: "Records" }],
        title: "Records"
      )
    )

    expect(page).to have_css("span.size-10.bg-surface-active")
  end

  it "lets a record page replace the module tile with its own icon" do
    render_inline(described_class.new(module_key: "authentication", breadcrumbs: [{ label: "Users" }], title: "Ada",
                                      icon_path: "M1 1h2", icon_class: "bg-indigo-500 text-white"))

    expect(page).to have_css("span.size-10.bg-indigo-500.text-white path[d='M1 1h2']")
    expect(page).not_to have_css("span.size-10.bg-danger-subtle")
  end

  it "keeps the module tint when only a custom icon is given" do
    render_inline(described_class.new(module_key: "authentication", breadcrumbs: [{ label: "Users" }], title: "Ada",
                                      icon_path: "M1 1h2"))

    expect(page).to have_css("span.size-10.bg-danger-subtle path[d='M1 1h2']")
  end

  it "leads with the module tab, linked to its landing page" do
    with_request_url("/81721200/admin/modules/authentication/events") do
      render_inline(described_class.new(module_key: "authentication", breadcrumbs: [{ label: "Security Log" }], title: "Security Log"))
    end
  
    crumbs = page.find("nav[aria-label=\"#{I18n.t("common.aria.breadcrumb")}\"]")
    expect(crumbs).to have_link(I18n.t("chrome.menu_bar.items.users"), href: "/81721200/admin/modules/authentication/users")
    expect(crumbs).to have_text("Security Log")
    expect(page).not_to have_link(I18n.t("admin_modules.nav.modules"))
  end
  
  it "links a first crumb that already names the tab instead of repeating it" do
    with_request_url("/81721200/admin/modules/authentication/users/1") do
      render_inline(described_class.new(module_key: "authentication",
                                        breadcrumbs: [{ label: I18n.t("chrome.menu_bar.items.users") }, { label: "Ada" }], title: "Ada"))
    end
  
    expect(page).to have_link(I18n.t("chrome.menu_bar.items.users"), href: "/81721200/admin/modules/authentication/users", count: 1)
  end
  
  it "leaves a tab landing page crumb unlinked" do
    with_request_url("/81721200/admin/modules/authentication/users") do
      render_inline(described_class.new(module_key: "authentication",
                                        breadcrumbs: [{ label: I18n.t("chrome.menu_bar.items.users") }], title: "Users"))
    end
  
    expect(page).not_to have_css("nav a")
  end
  
  it "names the Email or SMS destination for Communication modules" do
    with_request_url("/81721200/admin/modules/sms/messages") do
      render_inline(described_class.new(module_key: "sms", breadcrumbs: [{ label: "Messages" }], title: "Messages"))
    end
  
    expect(page).to have_link(I18n.t("chrome.menu_bar.items.sms"), href: "/81721200/admin/modules/sms/campaigns")
  end
  
  it "adds no tab crumb for a module without a record tab" do
    with_request_url("/81721200/admin/modules/captcha/entries/widgets") do
      render_inline(described_class.new(module_key: "captcha", breadcrumbs: [{ label: "Entries" }, { label: "Widgets" }], title: "Widgets"))
    end
  
    expect(page).not_to have_css("nav a")
    expect(page).to have_text("Entries")
  end
  
  it "keeps nested module headers focused on record actions" do
    with_request_url("/81721200/admin/modules/authentication/users") do
      render_inline(
        described_class.new(
          module_key: "authentication",
          breadcrumbs: [{ label: "Users" }],
          title: "Users",
          actions: [{ label: "New user", path: "/81721200/admin/modules/authentication/users/new" }]
        )
      )
    end

    expect(page).to have_link("New user", href: "/81721200/admin/modules/authentication/users/new")
    expect(page).not_to have_link(I18n.t("admin_modules.index.configure"))
    expect(page).not_to have_css('a[href*="/admin/settings/modules/"]')
  end

  it "passes wrapping title/actions and status badges through to the shared page shell" do
    render_inline(described_class.new(
      module_key: "authentication", breadcrumbs: [{ label: "Users" }], title: "A long account name",
      wrap_title: true, wrap_actions: true,
      badges: [{ label: I18n.t("common.status.active"), variant: :success }],
      actions: [{ label: I18n.t("common.actions.edit"), path: "/edit", class: "min-h-11 w-full sm:w-auto" }]
    ))

    expect(page.find("h1")[:class]).to include("whitespace-normal", "[overflow-wrap:anywhere]")
    expect(page.find("h1")[:class]).not_to include("truncate")
    expect(page).to have_css("h1 + .badge-success.text-xs", text: I18n.t("common.status.active"))
    expect(page.find("a[href='/edit']").find(:xpath, "..")[:class]).to include("flex-col", "sm:flex-wrap", "lg:w-auto")
  end

  it "retains the compact default title and actions for other module pages" do
    render_inline(described_class.new(breadcrumbs: [{ label: "Users" }], title: "Users",
      actions: [{ label: I18n.t("common.actions.edit"), path: "/edit" }]))

    expect(page.find("h1")[:class]).to include("truncate")
    expect(page.find("a[href='/edit']").find(:xpath, "..")[:class]).to include("sm:flex-nowrap")
  end
end
