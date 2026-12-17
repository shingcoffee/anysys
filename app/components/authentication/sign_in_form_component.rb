# frozen_string_literal: true

module Authentication
  # Shared email+password sign-in form used by the public root and
  # GET /auth/sign_in. The surrounding auth shell supplies the heading, so the
  # form itself starts straight at the fields. Styled with the member chrome
  # so it matches /:cid/member forms.
  class SignInFormComponent < ApplicationComponent
    include Member::UsesSiteChrome

    ICON_PATHS = {
      envelope: "M21.75 6.75v10.5a2.25 2.25 0 01-2.25 2.25h-15a2.25 2.25 0 01-2.25-2.25V6.75m19.5 0A2.25 2.25 0 0019.5 4.5h-15a2.25 2.25 0 00-2.25 2.25m19.5 0v.243a2.25 2.25 0 01-1.07 1.916l-7.5 4.615a2.25 2.25 0 01-2.36 0L3.32 8.91a2.25 2.25 0 01-1.07-1.916V6.75",
      lock:     "M16.5 10.5V6.75a4.5 4.5 0 10-9 0v3.75m-.75 11.25h10.5a2.25 2.25 0 002.25-2.25v-6.75a2.25 2.25 0 00-2.25-2.25H6.75a2.25 2.25 0 00-2.25 2.25v6.75a2.25 2.25 0 002.25 2.25z",
      send:     "M6 12L3.269 3.126A59.768 59.768 0 0121.485 12 59.77 59.77 0 013.27 20.876L5.999 12zm0 0h7.5"
    }.freeze

    def initialize(resource:, show_forgot_password: true, show_customer_signup: true, member_signup_path: nil)
      @resource = resource
      @show_forgot_password = show_forgot_password
      @show_customer_signup = show_customer_signup
      @member_signup_path = member_signup_path
    end

    attr_reader :resource, :show_forgot_password, :show_customer_signup, :member_signup_path

    # A visitor returning to a workspace joins it; they never create a new workspace.
    def signup_href
      return @signup_href if defined?(@signup_href)

      @signup_href =
        if member_signup_path.present?
          member_signup_path
        elsif show_customer_signup && Authentication::PlatformSettings.customer_signup_enabled?
          new_customer_registration_path
        end
    end

    def secondary_link_class
      "rounded text-site-sm underline-offset-4 transition-colors hover:underline #{chrome.muted_class} #{chrome.link_hover_class} " \
        "focus-visible:outline-none focus-visible:ring-2 #{chrome.focus_ring_class}"
    end

    def icon(name, css)
      tag.svg(tag.path(d: ICON_PATHS.fetch(name)), class: css, viewBox: "0 0 24 24", fill: "none",
              stroke: "currentColor", "stroke-width": "1.6", "stroke-linecap": "round",
              "stroke-linejoin": "round", "aria-hidden": "true")
    end
  end
end
