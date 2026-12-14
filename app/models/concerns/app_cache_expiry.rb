# frozen_string_literal: true

# Expires a model's AppCache entries whenever one of its rows changes.
# Expiring on save keeps later reads in the same transaction fresh; expiring
# again on commit and rollback drops anything cached from uncommitted or
# pre-commit data in the meantime.
#
#   class PageSkeleton < ApplicationRecord
#     include AppCacheExpiry
#
#     def expire_app_cache = AppCache.platform.expire("page_skeleton_styles")
#   end
#
# Bulk writes (update_all, delete_all, insert_all) skip these callbacks and
# must expire the keys themselves.
module AppCacheExpiry
  extend ActiveSupport::Concern

  included do
    after_save :expire_app_cache
    after_destroy :expire_app_cache
    after_commit :expire_app_cache
    after_rollback :expire_app_cache
  end

  def expire_app_cache
    raise NotImplementedError, "#{self.class.name} must define #expire_app_cache"
  end
end
