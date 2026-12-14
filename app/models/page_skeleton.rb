# frozen_string_literal: true

# Platform-wide visual style for public/member form pages. Archived rather
# than destroyed so a domain or page that still names a key can fall through.
class PageSkeleton < ApplicationRecord
  include AppCacheExpiry

  STYLES_CACHE_KEY = "page_skeleton_styles"
  KEY_FORMAT = /\A[a-z0-9]+(?:_[a-z0-9]+)*\z/
  CATEGORIES = %w[general landing mobile].freeze
  RESERVED_KEYS = %w[none domain auto].freeze

  validates :key, presence: true, uniqueness: true, format: { with: KEY_FORMAT }
  validates :key, exclusion: { in: RESERVED_KEYS }
  validates :name, presence: true, length: { maximum: 80 }
  validates :description, length: { maximum: 280 }, allow_blank: true
  validates :category, presence: true, inclusion: { in: CATEGORIES }
  validates :frame, presence: true, inclusion: { in: [PageSkeletons::AUTO, *PageSkeletons::KEYS] }
  validate :key_not_changed, on: :update

  scope :active, -> { where(archived: false).order(:position, :id) }
  scope :ordered, -> { order(:position, :id) }

  # Style of the active skeleton named +key+, read from one cached map of
  # every active skeleton so a missing or archived key costs no query.
  def self.active_style(key)
    styles = AppCache.platform.fetch(STYLES_CACHE_KEY) { active.to_h { |record| [record.key, record.style.to_h] } }
    PageSkeletons::Style.new(**styles[key.to_s]) if styles.key?(key.to_s)
  end

  def self.expire_styles
    AppCache.platform.expire(STYLES_CACHE_KEY)
  end

  def display_name
    translated_copy("name", name)
  end

  def display_description
    translated_copy("description", description.to_s)
  end

  def style
    PageSkeletons::Style.from(self)
  end

  def frame_key
    frame.presence || PageSkeletons::AUTO
  end

  def expire_app_cache
    self.class.expire_styles
  end

  private

  def translated_copy(field, stored)
    i18n_key = "page_skeletons.styles.#{key}.#{field}"
    return stored unless I18n.exists?(i18n_key)

    english = I18n.t(i18n_key, locale: :en)
    stored == english ? I18n.t(i18n_key) : stored
  end

  def key_not_changed
    errors.add(:key, I18n.t("page_skeletons.errors.key_immutable")) if key_changed?
  end
end
