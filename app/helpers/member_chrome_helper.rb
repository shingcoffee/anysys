# frozen_string_literal: true

# Theme and chrome for the member portal and /auth/* pages: the platform
# brand theme (see Member::Chrome::BRAND_TOKENS), the same for every tenant.
module MemberChromeHelper
  def member_theme
    @member_theme ||= Member::Chrome.brand_theme
  end

  def member_chrome
    @member_chrome ||= Member::Chrome.new(member_theme)
  end
end
