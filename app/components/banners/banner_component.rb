# frozen_string_literal: true

module Banners
  # One source-agnostic admin-shell strip. Chrome comes from severity; every
  # string (title, body, action labels, dismiss name) is already on the message.
  class BannerComponent < ApplicationComponent
    TITLE_LIMIT = 72
    BODY_LIMIT = 140

    SPARKLES_ICON_PATH = "M9.813 15.904 9 18.75l-.813-2.846a4.5 4.5 0 0 0-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 0 0 3.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 0 0 3.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 0 0-3.09 3.09ZM18.259 8.715 18 9.75l-.259-1.035a3.375 3.375 0 0 0-2.455-2.456L14.25 6l1.036-.259a3.375 3.375 0 0 0 2.455-2.456L18 2.25l.259 1.035a3.375 3.375 0 0 0 2.456 2.456L21.75 6l-1.035.259a3.375 3.375 0 0 0-2.456 2.456ZM16.894 20.567 16.5 21.75l-.394-1.183a2.25 2.25 0 0 0-1.423-1.423L13.5 18.75l1.183-.394a2.25 2.25 0 0 0 1.423-1.423l.394-1.183.394 1.183a2.25 2.25 0 0 0 1.423 1.423l1.183.394-1.183.394a2.25 2.25 0 0 0-1.423 1.423Z"

    SEVERITY_CHROME = {
      critical: {
        strip_class: "border-danger/25 bg-danger-subtle",
        icon_class: "text-danger",
        role: "alert",
        icon_path: AlertComponent::TYPES[:error][:icon_path],
        icon_variant: :solid
      },
      warning: {
        strip_class: "border-warning/25 bg-warning-subtle",
        icon_class: "text-warning",
        role: "status",
        icon_path: AlertComponent::TYPES[:warning][:icon_path],
        icon_variant: :solid
      },
      info: {
        strip_class: "border-info/25 bg-info-subtle",
        icon_class: "text-info",
        role: "status",
        icon_path: AlertComponent::TYPES[:info][:icon_path],
        icon_variant: :solid
      },
      promotion: {
        strip_class: "border-accent/25 bg-accent-subtle",
        icon_class: "text-accent",
        role: "status",
        icon_path: SPARKLES_ICON_PATH,
        icon_variant: :outline
      }
    }.freeze

    PRIMARY_ACTION_CLASS = "btn btn-primary px-3 py-1.5 whitespace-nowrap"
    QUIET_ACTION_CLASS = "whitespace-nowrap rounded-md px-2 py-1.5 text-sm font-medium text-accent-text hover:bg-surface/70 hover:underline underline-offset-2"
    DISMISS_CLASS = "icon-button size-8 hover:bg-surface/70"

    def initialize(message:, dismiss_url:, current_path: nil)
      @message = message
      @dismiss_url = dismiss_url
      @current_path = current_path
    end

    attr_reader :message, :dismiss_url, :current_path

    def chrome = SEVERITY_CHROME.fetch(message.severity)

    def banner_dom_id = "app-banner-#{message.key}"

    def outline_icon? = chrome.fetch(:icon_variant) == :outline

    def show_actions?
      message.actions.any? || message.dismissible?
    end

    def action_html_options(action)
      options = { class: action.primary ? PRIMARY_ACTION_CLASS : QUIET_ACTION_CLASS }
      if action.external
        options[:target] = "_blank"
        options[:rel] = "noopener noreferrer"
      end
      options[:data] = { turbo_method: action.turbo_method } if action.turbo_method.present?
      options
    end
  end
end
