# frozen_string_literal: true

module PageSkeletons
  Presentation = Data.define(:skeleton, :eyebrow, :title, :subtitle, :highlights, :note, :page_skeleton) do
    def initialize(skeleton:, eyebrow:, title:, subtitle:, highlights:, note:, page_skeleton: nil)
      super
    end

    def self.from(page)
      config = page.respond_to?(:configuration_json) ? page.configuration_json : nil
      from_hash(config.is_a?(Hash) ? config["presentation"] : nil)
    end

    def self.from_hash(hash)
      raw = hash.is_a?(Hash) ? hash.stringify_keys : {}
      new(
        skeleton: KEYS.include?(raw["skeleton"].to_s) ? raw["skeleton"].to_s : AUTO,
        eyebrow: clip(raw["eyebrow"], LIMITS[:eyebrow]),
        title: clip(raw["title"], LIMITS[:title]),
        subtitle: clip(raw["subtitle"], LIMITS[:subtitle]),
        highlights: sanitize_highlights(raw["highlights"]),
        note: clip(raw["note"], LIMITS[:note]),
        page_skeleton: sanitize_page_skeleton(raw["page_skeleton"])
      )
    end

    def self.clip(value, limit)
      value.to_s.squish[0, limit]
    end
    private_class_method :clip

    def self.sanitize_highlights(list)
      Array(list).grep(Hash).filter_map do |row|
        row = row.stringify_keys
        title = clip(row["title"], LIMITS[:highlight_title])
        next if title.blank?

        Highlight.new(
          icon: ICONS.include?(row["icon"].to_s) ? row["icon"].to_s : "check",
          title: title,
          body: clip(row["body"], LIMITS[:highlight_body])
        )
      end.first(LIMITS[:highlights])
    end
    private_class_method :sanitize_highlights

    def self.sanitize_page_skeleton(value)
      token = value.to_s.strip
      return if token.blank? || token == "domain"
      return "none" if token == "none"
      return token if token.match?(PageSkeleton::KEY_FORMAT) && PageSkeleton::RESERVED_KEYS.exclude?(token)

      nil
    end
    private_class_method :sanitize_page_skeleton

    def to_h
      {
        "skeleton" => skeleton,
        "eyebrow" => eyebrow.presence,
        "title" => title.presence,
        "subtitle" => subtitle.presence,
        "highlights" => highlights.map { |item| { "icon" => item.icon, "title" => item.title, "body" => item.body.presence }.compact },
        "note" => note.presence,
        "page_skeleton" => page_skeleton.presence
      }.compact_blank
    end
  end
end
