# frozen_string_literal: true

# Contact-support dialog. Rendered once in the top-bar Help menu; any
# `help-compose-launcher` button on the page opens it.
class HelpComposeDialogComponent < ApplicationComponent
  I18N_PREFIX = "support.ui.compose"

  def initialize(action:)
    @action = action
  end

  attr_reader :action

  def accept = Help::AttachmentRules.image_accept

  def title = I18n.t("support.ui.menu.contact")
  def submit_label = I18n.t("#{I18N_PREFIX}.send")
  def cancel_label = I18n.t("#{I18N_PREFIX}.cancel")
  def subject_label = I18n.t("#{I18N_PREFIX}.subject")
  def message_label = I18n.t("#{I18N_PREFIX}.message")
  def files_label = I18n.t("#{I18N_PREFIX}.images")
  def files_hint = I18n.t("#{I18N_PREFIX}.images_hint")
  def helper_text = I18n.t("#{I18N_PREFIX}.helper")
  def subject_placeholder = I18n.t("#{I18N_PREFIX}.subject_placeholder")
  def message_placeholder = I18n.t("#{I18N_PREFIX}.message_placeholder")

  def title_id = "help-compose-title"
  def subject_id = "help-compose-subject"
  def body_id = "help-compose-body"
  def files_id = "help-compose-files"

  def field_name(key)
    "support_ticket[#{key}]"
  end

  def files_field_name
    "support_ticket[images][]"
  end

  def stimulus_data
    Help::AttachmentRules.stimulus_data(accept: accept)
  end
end
