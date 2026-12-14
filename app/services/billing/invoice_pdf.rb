# frozen_string_literal: true

require "prawn"

Prawn::Fonts::AFM.hide_m17n_warning = true

module Billing
  # Renders one invoice as a PDF document (bytes) in the current locale.
  #
  #   pdf = Billing::InvoicePdf.new(invoice)
  #   pdf.render   # => "%PDF-1.4..."
  #   pdf.filename # => "INV-42-00001.pdf"
  #
  # Prawn core has no table primitive, so line items are laid out as fixed
  # columns of text boxes.
  class InvoicePdf
    COLUMNS = [
      { key: :description, ratio: 0.34, align: :left },
      { key: :kind,        ratio: 0.14, align: :left },
      { key: :qty,         ratio: 0.08, align: :right },
      { key: :unit_price,  ratio: 0.22, align: :right },
      { key: :amount,      ratio: 0.22, align: :right }
    ].freeze
    CELL_PADDING = 6
    BODY_SIZE = 10
    MUTED = "6B7280"
    RULE = "E5E7EB"

    def initialize(invoice)
      @invoice = invoice
    end

    def render
      Prawn::Document.new(page_size: "A4", margin: 48, info: { Title: title }) do |doc|
        @doc = doc
        apply_font!
        write_header
        write_facts
        write_line_items
        write_totals
        doc.number_pages "<page> / <total>", at: [doc.bounds.right - 80, doc.bounds.bottom - 16], width: 80, align: :right, size: 8
      end.render
    end

    def filename = "#{invoice.number.presence || "invoice-#{invoice.id}"}.pdf"

    private

    attr_reader :invoice, :doc

    def title
      I18n.t("comp_billing.invoice_detail.invoice_number", number: invoice.number.presence || I18n.t("comp_billing.invoice_detail.draft"))
    end

    def write_header
      text(title, size: 20, style: :bold)
      doc.move_down 4
      text(I18n.t("comp_billing.invoice_table.statuses.#{invoice.status}"), size: BODY_SIZE, color: MUTED)
      text(I18n.t("comp_billing.invoice_detail.issued", date: date_label(invoice.issued_at)), size: BODY_SIZE, color: MUTED)
      doc.move_down 16
    end

    def write_facts
      period = if invoice.period_start && invoice.period_end
                 I18n.t("comp_billing.period_range", start: date_label(invoice.period_start), end: date_label(invoice.period_end))
               else
                 em_dash
               end
      facts = [
        [I18n.t("comp_billing.invoice_detail.customer"), invoice.customer&.name.presence || em_dash],
        [I18n.t("comp_billing.invoice_detail.billing_period"), period],
        [I18n.t("comp_billing.invoice_detail.due_date"), date_label(invoice.due_at)],
        [I18n.t("comp_billing.invoice_detail.paid_at"), invoice.paid_at.present? ? I18n.l(invoice.paid_at, format: :short) : em_dash]
      ]
      width = doc.bounds.width / 2
      facts.each_slice(2) do |pair|
        top = doc.cursor
        bottom = pair.each_with_index.map do |(label, value), index|
          doc.bounding_box([index * width, top], width: width - CELL_PADDING) do
            text(label, size: 8, color: MUTED)
            text(value, size: BODY_SIZE, style: :bold)
          end
          doc.cursor
        end.min
        doc.move_cursor_to bottom
        doc.move_down 8
      end
      doc.move_down 12
    end

    def write_line_items
      text(I18n.t("comp_billing.invoice_detail.line_items"), size: 12, style: :bold)
      doc.move_down 6
      header = COLUMNS.to_h { |column| [column[:key], column_label(column[:key])] }
      write_row(header, style: :bold, color: MUTED)
      if invoice.line_items.empty?
        doc.move_down CELL_PADDING
        text(I18n.t("comp_billing.invoice_detail.no_line_items"), size: BODY_SIZE, color: MUTED, align: :center)
        doc.move_down CELL_PADDING
      end
      invoice.line_items.each do |item|
        write_row({
          description: item.description.to_s,
          kind: kind_label(item.kind),
          qty: item.quantity.to_s,
          unit_price: money(item.unit_amount_cents),
          amount: money(item.amount_cents)
        })
      end
    end

    def write_row(cells, style: :normal, color: nil)
      widths = COLUMNS.map { |column| doc.bounds.width * column[:ratio] }
      height = COLUMNS.each_with_index.map do |column, index|
        doc.height_of(printable(cells[column[:key]]), width: widths[index] - CELL_PADDING, size: BODY_SIZE)
      end.max + (CELL_PADDING * 2)
      doc.start_new_page if doc.cursor < height
      top = doc.cursor
      x = 0
      COLUMNS.each_with_index do |column, index|
        doc.text_box printable(cells[column[:key]]),
                     at: [x, top - CELL_PADDING], width: widths[index] - CELL_PADDING, height: height,
                     size: BODY_SIZE, align: column[:align], style: style, color: color
        x += widths[index]
      end
      doc.move_down height
      doc.stroke_color RULE
      doc.stroke_horizontal_rule
      doc.stroke_color "000000"
    end

    def write_totals
      rows = [[I18n.t("comp_billing.invoice_detail.subtotal"), money(invoice.subtotal_cents)]]
      rows << [I18n.t("comp_billing.invoice_detail.discount"), "-#{money(invoice.discount_cents)}"] if invoice.discount_cents.positive?
      rows << [I18n.t("comp_billing.invoice_detail.tax"), money(invoice.tax_cents)] if invoice.tax_cents.positive?
      rows << [I18n.t("comp_billing.invoice_detail.total"), money(invoice.total_cents)]
      label_width, value_width = 100, 180
      doc.move_down 12
      doc.start_new_page if doc.cursor < rows.size * 20
      rows.each_with_index do |(label, value), index|
        total = index == rows.size - 1
        size = total ? 12 : BODY_SIZE
        style = total ? :bold : :normal
        top = doc.cursor
        doc.text_box printable(label), at: [doc.bounds.width - label_width - value_width, top], width: label_width, size: size, style: style
        doc.text_box printable(value), at: [doc.bounds.width - value_width, top], width: value_width, size: size, align: :right, style: style
        doc.move_down size + 8
      end
    end

    def column_label(key)
      key == :description ? I18n.t("common.labels.description") : I18n.t("comp_billing.invoice_detail.#{key}")
    end

    def kind_label(kind)
      Billing::InvoiceLineItem::KINDS.include?(kind.to_s) ? I18n.t("comp_billing.invoice_detail.kinds.#{kind}") : kind.to_s
    end

    def money(cents)
      formatted = I18n.t("comp_billing.money", amount: Billing::CurrencyResolver.format(cents.to_i.abs, invoice.currency), currency: invoice.currency)
      cents.to_i.negative? ? "-#{formatted}" : formatted
    end

    def date_label(value) = value.present? ? I18n.l(value.to_date, format: :long) : em_dash
    def em_dash = I18n.t("common.labels.em_dash")

    def text(value, **options)
      doc.text printable(value), **options
    end

    # Helvetica only covers Windows-1252 and the CJK font has no Latin glyphs,
    # so Helvetica stays primary with the CJK font as a per-glyph fallback.
    # A glyph neither font has becomes "?" instead of raising.
    def printable(value)
      value.to_s.each_char.map { |char| renderable?(char) ? char : "?" }.join
    end

    def renderable?(char)
      char.encode("Windows-1252")
      true
    rescue EncodingError
      cjk_font&.glyph_present?(char) || false
    end

    def apply_font!
      return unless (path = FlowchartRuntime::Document.cjk_font_path)

      doc.font_families.update("CJK" => { normal: path, bold: path })
      doc.fallback_fonts(["CJK"])
      @cjk_font = doc.find_font("CJK")
    end

    attr_reader :cjk_font
  end
end
