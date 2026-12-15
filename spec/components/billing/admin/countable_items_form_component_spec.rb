# frozen_string_literal: true

require "rails_helper"

RSpec.describe Billing::Admin::CountableItemsFormComponent, type: :component do
  # Sample items with explicit positions to verify sort order.
  # item_page has position 1 (lower) so it should appear first in the list.
  let(:item_page) do
    double(
      "CountableItem",
      id:          2,
      key:         "page",
      label:       "Pages",
      description: "Published pages",
      unit:        "pages",
      category:    "Content",
      period:      "total",
      enabled?:    false,
      position:    1
    )
  end

  let(:item_email) do
    double(
      "CountableItem",
      id:          1,
      key:         "entity",
      label:       "Emails",
      description: "Total emails sent",
      unit:        "emails",
      category:    "Communications",
      period:      "monthly",
      enabled?:    true,
      position:    2
    )
  end

  # Deliberately pass items in reverse position order to verify the component sorts them.
  let(:items) { [item_email, item_page] }

  before do
    stub_helpers = double(
      "helpers",
      admin_maintenance_platform_billing_countable_items_path: "/81721200/admin/maintenance/platform/billing/countable_items",
      protect_against_forgery?: false
    )
    allow_any_instance_of(described_class).to receive(:helpers).and_return(stub_helpers)

    render_inline(described_class.new(items: items, customer_id: "81721200"))
  end

  # ─── Form action & method ─────────────────────────────────────────────────

  describe "form action and method" do
    it "renders a form targeting the countable_items path" do
      expect(page).to have_css(
        "form[action='/81721200/admin/maintenance/platform/billing/countable_items']"
      )
    end

    it "uses the PATCH method override" do
      expect(page).to have_css("input[name='_method'][value='patch']", visible: :hidden)
    end
  end

  # ─── Sort order ───────────────────────────────────────────────────────────

  describe "sort order" do
    it "renders items sorted by position ascending (item_page position=1 before item_email position=2)" do
      rendered_html = page.native.to_s
      page_idx  = rendered_html.index("item-label-page")
      email_idx = rendered_html.index("item-label-entity")
      expect(page_idx).to be < email_idx
    end
  end

  # ─── Stimulus controller wiring ───────────────────────────────────────────

  describe "Stimulus reorder controller" do
    it "wires the countable-items-reorder controller on the list element" do
      expect(page).to have_css("ol[data-controller='countable-items-reorder']")
    end

    it "marks each row with the Stimulus row target" do
      expect(page).to have_css(
        "li[data-countable-items-reorder-target='row']", count: 2
      )
    end

    it "renders a drag handle with the Stimulus handle target on each row" do
      expect(page).to have_css(
        "button[data-countable-items-reorder-target='handle']", count: 2
      )
    end

    it "renders an Up button with the correct action on each row" do
      expect(page).to have_css(
        "button[data-countable-items-reorder-target='upButton'][data-action='click->countable-items-reorder#moveUp']",
        count: 2
      )
    end

    it "renders a Down button with the correct action on each row" do
      expect(page).to have_css(
        "button[data-countable-items-reorder-target='downButton'][data-action='click->countable-items-reorder#moveDown']",
        count: 2
      )
    end

    it "renders the position label target on each row" do
      expect(page).to have_css(
        "[data-countable-items-reorder-target='positionLabel']", count: 2
      )
    end
  end

  # ─── Row title (label only, key is not displayed) ─────────────────────────

  describe "item row title" do
    it "uses the item label as the row title" do
      expect(page).to have_css("[data-testid='item-label-page']", exact_text: "Pages")
      expect(page).to have_css("[data-testid='item-label-entity']", exact_text: "Emails")
    end

    it "does NOT display the item key under the label" do
      expect(page).not_to have_css("p.font-mono")
      expect(page).not_to have_css("[data-testid^='key-badge-']")
    end

    it "does NOT render an editable input field named for key" do
      expect(page).not_to have_css("input[name='items[0][key]']")
      expect(page).not_to have_css("input[name='items[1][key]']")
    end

    it "does NOT render a textarea named for key" do
      expect(page).not_to have_css("textarea[name*='[key]']")
    end
  end

  # ─── Hidden id fields ─────────────────────────────────────────────────────

  describe "hidden id fields" do
    # item_page (position=1) sorts first → index 0; item_email (position=2) → index 1
    it "includes a hidden id field for the first sorted item (item_page)" do
      expect(page).to have_css("input[type='hidden'][name='items[0][id]'][value='2']", visible: :hidden)
    end

    it "includes a hidden id field for the second sorted item (item_email)" do
      expect(page).to have_css("input[type='hidden'][name='items[1][id]'][value='1']", visible: :hidden)
    end
  end

  # ─── Hidden position inputs ───────────────────────────────────────────────

  describe "hidden position inputs" do
    it "renders a hidden position input for each row with the Stimulus positionInput target" do
      expect(page).to have_css(
        "input[data-countable-items-reorder-target='positionInput']",
        count: 2, visible: :hidden
      )
    end

    it "renders a position input with name items[0][position] for the first sorted row" do
      expect(page).to have_css(
        "input[name='items[0][position]']", visible: :hidden
      )
    end

    it "renders a position input with name items[1][position] for the second sorted row" do
      expect(page).to have_css(
        "input[name='items[1][position]']", visible: :hidden
      )
    end
  end

  # ─── Label inputs ─────────────────────────────────────────────────────────

  describe "label text inputs" do
    # item_page sorts first (position=1 → idx 0), item_email is idx 1
    # Fields live inside a closed <details>, so Capybara must look at hidden nodes.
    it "renders a label input for item_page (idx 0) with correct name and value" do
      expect(page).to have_field("items[0][label]", with: "Pages", visible: :all)
    end

    it "renders a label input for item_email (idx 1) with correct name and value" do
      expect(page).to have_field("items[1][label]", with: "Emails", visible: :all)
    end

    it "includes aria-label on the label input for item_page" do
      expect(page).to have_css("input[name='items[0][label]'][aria-label='Label for page']", visible: :all)
    end

    it "includes aria-label on the label input for item_email" do
      expect(page).to have_css("input[name='items[1][label]'][aria-label='Label for entity']", visible: :all)
    end
  end

  # ─── Description textareas ────────────────────────────────────────────────

  describe "description textarea inputs" do
    it "renders a description textarea for item_page with correct name" do
      expect(page).to have_css("textarea[name='items[0][description]']", visible: :all)
    end

    it "renders the description value for item_page" do
      expect(page).to have_css("textarea[name='items[0][description]']", text: "Published pages", visible: :all)
    end

    it "renders a description textarea for item_email with correct name" do
      expect(page).to have_css("textarea[name='items[1][description]']", visible: :all)
    end

    it "includes aria-label on description textarea for item_page" do
      expect(page).to have_css("textarea[name='items[0][description]'][aria-label='Description for page']", visible: :all)
    end
  end

  # ─── Unit inputs ──────────────────────────────────────────────────────────

  describe "unit text inputs" do
    it "renders a unit input for item_page with correct name and value" do
      expect(page).to have_field("items[0][unit]", with: "pages", visible: :all)
    end

    it "renders a unit input for item_email with correct name and value" do
      expect(page).to have_field("items[1][unit]", with: "emails", visible: :all)
    end

    it "includes aria-label on unit input" do
      expect(page).to have_css("input[name='items[0][unit]'][aria-label='Unit for page']", visible: :all)
    end
  end

  # ─── Category selects ─────────────────────────────────────────────────────

  describe "category select inputs" do
    it "renders a category select for item_page" do
      expect(page).to have_css("select[name='items[0][category]']", visible: :all)
    end

    it "has exactly 6 category options for item_page" do
      expect(page).to have_css("select[name='items[0][category]'] option", count: 6, visible: :all)
    end

    it "includes all six expected category options" do
      %w[Content Communications Commerce Platform Storage Support].each do |cat|
        expect(page).to have_css("select[name='items[0][category]'] option[value='#{cat}']", visible: :all)
      end
    end

    it "preselects the item's current category (Content for item_page)" do
      expect(page).to have_css(
        "select[name='items[0][category]'] option[value='Content'][selected]",
        visible: :all
      )
    end

    it "preselects the item's current category (Communications for item_email)" do
      expect(page).to have_css(
        "select[name='items[1][category]'] option[value='Communications'][selected]",
        visible: :all
      )
    end

    it "includes aria-label on category select" do
      expect(page).to have_css("select[name='items[0][category]'][aria-label='Category for page']", visible: :all)
    end
  end

  # ─── Period selects ───────────────────────────────────────────────────────

  describe "period select inputs" do
    it "renders a period select for item_page" do
      expect(page).to have_css("select[name='items[0][period]']", visible: :all)
    end

    it "has exactly 2 period options" do
      expect(page).to have_css("select[name='items[0][period]'] option", count: 2, visible: :all)
    end

    it "includes both period options (total and monthly)" do
      expect(page).to have_css("select[name='items[0][period]'] option[value='total']", visible: :all)
      expect(page).to have_css("select[name='items[0][period]'] option[value='monthly']", visible: :all)
    end

    it "preselects 'total' for item_page" do
      expect(page).to have_css(
        "select[name='items[0][period]'] option[value='total'][selected]",
        visible: :all
      )
    end

    it "preselects 'monthly' for item_email" do
      expect(page).to have_css(
        "select[name='items[1][period]'] option[value='monthly'][selected]",
        visible: :all
      )
    end

    it "includes aria-label on period select" do
      expect(page).to have_css("select[name='items[0][period]'][aria-label='Period for page']", visible: :all)
    end

    it "keeps the period select enabled so it still submits" do
      expect(page).to have_css("select[name='items[0][period]']:not([disabled])", visible: :all)
    end
  end

  # ─── Enabled checkboxes ───────────────────────────────────────────────────

  describe "enabled checkboxes" do
    # item_page (idx 0) is disabled; item_email (idx 1) is enabled
    it "renders the hidden false companion before the checkbox for item_page" do
      expect(page).to have_css("input[type='hidden'][name='items[0][enabled]'][value='false']", visible: :hidden)
    end

    it "renders an unchecked enabled checkbox for item_page (enabled? false)" do
      expect(page).to have_css("input[type='checkbox'][name='items[0][enabled]'][value='true']")
      expect(page).not_to have_css("input[type='checkbox'][name='items[0][enabled]'][checked]")
    end

    it "renders a checked enabled checkbox for item_email (enabled? true)" do
      expect(page).to have_css("input[type='checkbox'][name='items[1][enabled]'][checked]")
    end

    it "includes aria-label on enabled checkboxes" do
      expect(page).to have_css("input[type='checkbox'][name='items[0][enabled]'][aria-label='Enabled for page']")
    end
  end

  # ─── Submit button ────────────────────────────────────────────────────────

  describe "submit button" do
    it "renders a single Save Changes button" do
      expect(page).to have_button("Save Changes")
    end
  end

  describe "row chrome" do
    it "does not tint enabled rows with an accent background" do
      expect(page.native.to_s).not_to include("has-[:checked]:bg-accent-subtle")
    end

    it "dims disabled row fields" do
      expect(page).to have_css(
        "li[data-countable-items-reorder-target='row'] .item-fields.opacity-60",
        count: 2,
        visible: :all
      )
    end
  end

  describe "catalog badges" do
    it "renders display-only category and period badges for each item" do
      expect(page).to have_css("span.badge", text: "Content")
      expect(page).to have_css("span.badge", text: "Total")
      expect(page).to have_css("span.badge", text: "Communications")
      expect(page).to have_css("span.badge", text: "Monthly")
    end
  end

  describe "edit disclosure" do
    it "wraps each item's editable fields in a closed details element" do
      expect(page).to have_css("details", count: 2)
      expect(page).to have_css("details:not([open])", count: 2)
      expect(page).to have_css("details .item-fields", count: 2, visible: :all)
    end

    it "uses a summary Edit toggle with a chevron" do
      expect(page).to have_css("summary", text: I18n.t("common.actions.edit"), count: 2)
      expect(page).to have_css("summary svg", count: 2)
    end

    it "does not put the enabled switch inside the summary" do
      expect(page).not_to have_css("summary input[type='checkbox']")
      expect(page).to have_css("input[type='checkbox'][name='items[0][enabled]']")
    end
  end

  describe "empty catalog" do
    it "renders the form chrome with a zero count and no rows" do
      render_inline(described_class.new(items: [], customer_id: "81721200"))

      expect(page).to have_css("form#countable-items-form")
      expect(page).to have_text("0 items")
      expect(page).not_to have_css("li[data-countable-items-reorder-target='row']")
      expect(page).to have_button("Save Changes")
    end
  end

  it "lists every countable item so each one can be toggled" do
    storage = double(key: "storage", position: 3)
    component = described_class.new(items: items + [storage], customer_id: 81721200)
    expect(component.sorted_items.map(&:key)).to eq(%w[page entity storage])
  end
end
