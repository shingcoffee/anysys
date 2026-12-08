# frozen_string_literal: true

require "rails_helper"

RSpec.describe PageSkeletons::Catalog do
  it "lists automatic first, then every skeleton key, translated at call time" do
    expect(described_class.keys).to eq(PageSkeletons::KEYS)
    expect(described_class.options).to eq([
      [I18n.t("page_skeletons.catalog.auto.name"), "auto"],
      *PageSkeletons::KEYS.map { |key| [I18n.t("page_skeletons.catalog.#{key}.name"), key] }
    ])
    expect(described_class.options.first).to eq(["Automatic", "auto"])
    expect(described_class.frame_options).to eq(described_class.options)
    expect(described_class.icon_options.map(&:last)).to eq(PageSkeletons::ICONS)
  end

  it "lists active catalog styles as skeleton_options" do
    live = create(:page_skeleton, key: "opt_live", name: "Live", position: 1)
    create(:page_skeleton, key: "opt_old", name: "Old", archived: true, position: 0)

    expect(described_class.skeleton_options).to eq([[live.display_name, live.key]])
  end

  it "keeps a stored archived key listed, marked archived, so saving a form does not clear it" do
    live = create(:page_skeleton, key: "keep_live", name: "Live")
    old = create(:page_skeleton, key: "keep_old", name: "Old", archived: true)

    expect(described_class.skeleton_options(keep: old.key)).to eq([
      [live.display_name, live.key],
      [I18n.t("platform_page_skeletons.options.archived", name: old.display_name), old.key]
    ])
    expect(described_class.skeleton_options(keep: live.key)).to eq([[live.display_name, live.key]])
    expect(described_class.skeleton_options(keep: "missing")).to eq([[live.display_name, live.key]])
  end

  it "returns active skeleton records as skeleton_choices, appending a stored archived key" do
    second = create(:page_skeleton, key: "choice_second", position: 2)
    first = create(:page_skeleton, key: "choice_first", position: 1)
    old = create(:page_skeleton, key: "choice_old", archived: true)

    expect(described_class.skeleton_choices).to eq([first, second])
    expect(described_class.skeleton_choices(keep: old.key)).to eq([first, second, old])
    expect(described_class.skeleton_choices(keep: first.key)).to eq([first, second])
    expect(described_class.skeleton_choices(keep: "missing")).to eq([first, second])
  end

  it "keeps page_skeletons locale keys and interpolations in parity" do
    english = YAML.safe_load_file(Rails.root.join("config/locales/page_skeletons.en.yml")).fetch("en").fetch("page_skeletons")
    chinese = YAML.safe_load_file(Rails.root.join("config/locales/page_skeletons.zh-CN.yml")).fetch("zh-CN").fetch("page_skeletons")

    flatten = lambda do |value, path = []|
      case value
      when Hash then value.flat_map { |key, item| flatten.call(item, path + [key.to_s]) }
      else [[path.join("."), value.to_s.scan(/%\{([^}]+)\}/).flatten.sort]]
      end
    end

    expect(flatten.call(english).to_h).to eq(flatten.call(chinese).to_h)
  end
end
