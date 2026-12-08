# frozen_string_literal: true

module FormFields
  class BaseFieldComponent < ApplicationComponent
    include ThemeResolver

    # Heroicons outline paths for leading icons inside text-like inputs.
    LEADING_ICON_PATHS = {
      "email" => "M21.75 6.75v10.5a2.25 2.25 0 0 1-2.25 2.25h-15a2.25 2.25 0 0 1-2.25-2.25V6.75m19.5 0A2.25 2.25 0 0 0 19.5 4.5h-15a2.25 2.25 0 0 0-2.25 2.25m19.5 0v.243a2.25 2.25 0 0 1-1.07 1.916l-7.5 4.615a2.25 2.25 0 0 1-2.36 0L3.32 8.91a2.25 2.25 0 0 1-1.07-1.916V6.75",
      "tel" => "M2.25 6.75c0 8.284 6.716 15 15 15h2.25a2.25 2.25 0 0 0 2.25-2.25v-1.372c0-.516-.351-.966-.852-1.091l-4.423-1.106c-.44-.11-.902.055-1.173.417l-.97 1.293c-.282.376-.769.542-1.21.38a12.035 12.035 0 0 1-7.143-7.143c-.162-.441.004-.928.38-1.21l1.293-.97c.363-.271.527-.734.417-1.173L6.963 3.102a1.125 1.125 0 0 0-1.091-.852H4.5A2.25 2.25 0 0 0 2.25 4.5v2.25Z",
      "url" => "M13.19 8.688a4.5 4.5 0 0 1 1.242 7.244l-4.5 4.5a4.5 4.5 0 0 1-6.364-6.364l1.757-1.757m13.35-.622 1.757-1.757a4.5 4.5 0 0 0-6.364-6.364l-4.5 4.5a4.5 4.5 0 0 0 1.242 7.244",
      "search" => "m21 21-5.197-5.197m0 0A7.5 7.5 0 1 0 5.196 5.196a7.5 7.5 0 0 0 10.607 10.607Z",
      "password" => "M16.5 10.5V6.75a4.5 4.5 0 1 0-9 0v3.75m-.75 11.25h10.5a2.25 2.25 0 0 0 2.25-2.25v-6.75a2.25 2.25 0 0 0-2.25-2.25H6.75a2.25 2.25 0 0 0-2.25 2.25v6.75a2.25 2.25 0 0 0 2.25 2.25Z",
      "date" => "M6.75 3v2.25M17.25 3v2.25M3 18.75V7.5a2.25 2.25 0 0 1 2.25-2.25h13.5A2.25 2.25 0 0 1 21 7.5v11.25m-18 0A2.25 2.25 0 0 0 5.25 21h13.5A2.25 2.25 0 0 0 21 18.75m-18 0v-7.5A2.25 2.25 0 0 1 5.25 9h13.5A2.25 2.25 0 0 1 21 11.25v7.5",
      "datetime-local" => "M6.75 3v2.25M17.25 3v2.25M3 18.75V7.5a2.25 2.25 0 0 1 2.25-2.25h13.5A2.25 2.25 0 0 1 21 7.5v11.25m-18 0A2.25 2.25 0 0 0 5.25 21h13.5A2.25 2.25 0 0 0 21 18.75m-18 0v-7.5A2.25 2.25 0 0 1 5.25 9h13.5A2.25 2.25 0 0 1 21 11.25v7.5",
      "month" => "M6.75 3v2.25M17.25 3v2.25M3 18.75V7.5a2.25 2.25 0 0 1 2.25-2.25h13.5A2.25 2.25 0 0 1 21 7.5v11.25m-18 0A2.25 2.25 0 0 0 5.25 21h13.5A2.25 2.25 0 0 0 21 18.75m-18 0v-7.5A2.25 2.25 0 0 1 5.25 9h13.5A2.25 2.25 0 0 1 21 11.25v7.5",
      "week" => "M6.75 3v2.25M17.25 3v2.25M3 18.75V7.5a2.25 2.25 0 0 1 2.25-2.25h13.5A2.25 2.25 0 0 1 21 7.5v11.25m-18 0A2.25 2.25 0 0 0 5.25 21h13.5A2.25 2.25 0 0 0 21 18.75m-18 0v-7.5A2.25 2.25 0 0 1 5.25 9h13.5A2.25 2.25 0 0 1 21 11.25v7.5",
      "time" => "M12 6v6h4.5m4.5 0a9 9 0 1 1-18 0 9 9 0 0 1 18 0Z",
      "currency" => "M2.25 18.75a60.07 60.07 0 0 1 15.797 2.101c.727.198 1.453-.342 1.453-1.096V18.75M3.75 4.5v.75A.75.75 0 0 1 3 6h-.75m0 0v-.375c0-.621.504-1.125 1.125-1.125H20.25M2.25 6v9m18-10.5v.75c0 .414.336.75.75.75h.75m-1.5-1.5h.375c.621 0 1.125.504 1.125 1.125v9.75c0 .621-.504 1.125-1.125 1.125h-.375m1.5-1.5H21a.75.75 0 0 0-.75.75v.75m0 0H3.75m0 0h-.375a1.125 1.125 0 0 1-1.125-1.125V15m1.5 1.5v-.75A.75.75 0 0 0 3 15h-.75M15 10.5a3 3 0 1 1-6 0 3 3 0 0 1 6 0Zm3 0h.008v.008H18V10.5Zm-12 0h.008v.008H6V10.5Z"
    }.freeze

    attr_reader :field_name, :label, :placeholder, :required, :width, :value, :html_attributes, :theme, :input_only,
                :help_text, :html_type, :currency_symbol

    def initialize(
      field_name:,
      label: nil,
      placeholder: nil,
      required: false,
      width: "full",
      value: nil,
      theme: {},
      input_only: false,
      **html_attributes
    )
      @field_name = field_name
      @label = label || field_name.to_s.humanize
      @placeholder = placeholder
      @required = required
      @width = width
      @value = value
      @theme = theme
      @input_only = input_only
      @help_text = html_attributes.delete(:help_text)
      @html_type = html_attributes.delete(:html_type)&.to_s
      @currency_symbol = html_attributes.delete(:currency_symbol)
      @html_attributes = html_attributes
    end

    def help_id
      return if help_text.blank? || input_only || hidden_input?

      "#{field_id}_help"
    end

    def leading_icon_path
      return if input_only || hidden_input?

      LEADING_ICON_PATHS[leading_icon_type]
    end

    private

    def field_type
      :text
    end

    def hidden_input?
      false
    end

    def wrapper_classes
      "w-full min-w-0"
    end

    def label_classes
      resolve_label_classes(theme)
    end

    def input_classes
      resolve_input_classes(theme)
    end

    def decorated_input_classes
      return if input_only
      return input_classes unless leading_icon_path

      "#{input_classes} pl-10!"
    end

    def required_indicator
      return "" unless required

      content_tag :span, "*", class: "text-red-500 ml-0.5"
    end

    def input_attributes
      override = html_attributes.deep_dup
      describedby = [override.dig(:aria, :describedby), help_id].compact.join(" ").presence
      if describedby
        override[:aria] = (override[:aria] || {}).merge(describedby: describedby)
      end

      base = {
        name: field_name,
        id: field_id,
        class: decorated_input_classes,
        placeholder: placeholder,
        required: required,
        value: value
      }

      merge_html_attributes(base, override)
    end

    def field_id
      html_attributes[:id] || "field_#{field_name.to_s.parameterize(separator: '_')}"
    end

    def leading_icon_type
      type = html_type.presence || input_type_token
      return "currency" if type == "currency" || currency_symbol.present?

      type
    end

    def input_type_token
      if instance_variable_defined?(:@input_type)
        @input_type.to_s
      else
        case field_type
        when :email then "email"
        when :date then "date"
        when :datetime then "datetime-local"
        when :time then "time"
        else field_type.to_s
        end
      end
    end
  end
end
