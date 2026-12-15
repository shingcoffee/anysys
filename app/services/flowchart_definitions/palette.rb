# frozen_string_literal: true

module FlowchartDefinitions
  # Machine-readable catalog of palette categories, step actions, and
  # structural element types for the assistant flowchart prompt.
  # Step actions come from CodeGenerators::ActionCatalog.export.
  class Palette
    ELEMENT_TYPES = %w[start end process decision loop subflow].freeze

    # Behaviour the element config_schema cannot express. Field names, roles,
    # defaults and visibility come from ElementCatalog via SchemaGenerator.
    ELEMENT_DOCS = [
      {
        "type" => "start",
        "description" => "Entry point. Exactly one per flowchart, with no incoming connections; every other " \
                         "element must be reachable from it. No config fields: the run's seeded variables " \
                         "(params, bound_entity, customer_id, current_user_id, audience, locale) are already in " \
                         "ctx when it starts.",
        "properties" => {
          "label" => "Display label",
          "description" => "Optional notes"
        }
      },
      {
        "type" => "end",
        "description" => "Exit point. At least one per flowchart, with no outgoing connections. Reaching any End " \
                         "finishes the run successfully; to refuse, use a failing step instead. responseType " \
                         "value writes returnValue to ctx[:response] for a parent that runs this flowchart as a " \
                         "subflow; a page flowchart needs none.",
        "properties" => {
          "label" => "Display label",
          "description" => "Optional notes"
        }
      },
      {
        "type" => "process",
        "description" => "Ordered container of step actions; put the business logic here. Steps run top to " \
                         "bottom, each reading what earlier steps wrote to ctx, and the first step that fails " \
                         "refuses the submission with its message. Each step names a registered palette action " \
                         "and MUST include a config object using that action's config_fields.",
        "properties" => {
          "label" => "Display label",
          "steps" => "Array of { action (canonical ActionCatalog key), config (required object of declared fields), selectionLabels (optional) }",
          "description" => "Optional notes"
        }
      },
      {
        "type" => "decision",
        "description" => "Routes to one of >= 2 outgoing connections, listed in branch order; it never writes " \
                         "variables or refuses. Each connection carries label and matchValue; blank matchValue = Otherwise (at most one). routeBy value: matchValue is compared with subject, values unique. routeBy condition: matchValue \"true\" (Yes, required), \"false\" (No) or blank. Every conditions field is a flat group {type: \"group\", joins: [\"AND\"|\"OR\" per gap], conditions: [{kind: \"field\", leftOperand, operator, rightOperand}]}.",
        "properties" => {
          "label" => "Display label",
          "description" => "Optional notes"
        }
      },
      {
        "type" => "loop",
        "description" => "Repeats its body. It has exactly two outgoing connections: one into the body, whose " \
                         "last element connects back to the loop, and one exit followed when the loop finishes. " \
                         "while: runs while condition holds (runOnceFirst checks after the first pass). " \
                         "for_each: walks collection, a ctx path without the ctx. prefix, binding itemVariable " \
                         "and indexVariable for the body. Loops do not nest. Reaching maxIterations fails the run.",
        "properties" => {
          "label" => "Display label",
          "description" => "Optional notes"
        }
      },
      {
        "type" => "subflow",
        "description" => "Runs another launched flowchart (flowchartId) as one step. The child sees this run's " \
                         "variables plus any inputVariables, and what it writes comes back under the same names; " \
                         "when the child refuses, this run refuses with its messages. One outgoing connection.",
        "properties" => {
          "label" => "Display label",
          "description" => "Optional notes"
        }
      }
    ].freeze

    CATEGORY_DOCS = {
      "model" => "Read and write this tenant's entity records. The submitted page record is already ctx[:model]: " \
                 "save it with build_contract, validate_contract and save_model, and set fields the system fills " \
                 "with update_model after it. Follow a reference with referenced_record, a record's rows with " \
                 "child_records and a link's far end with related_record; list, count or total records with " \
                 "query_models, count_records or aggregate_query; take from a limited number such as seats or " \
                 "stock with adjust_number.",
      "validation" => "Check values and refuse the submission with a message the person sees. build_contract and " \
                      "validate_contract apply the entity's own rules before save_model; validate_value checks one " \
                      "value's format (email, phone, range, list); fail_with_error refuses on purpose for a business " \
                      "rule, usually behind a decision.",
      "data" => "Work out values in ctx without touching records: assign, calculate, compare, format, convert, " \
                "parse and reshape values, dates, strings and lists, or read a tenant setting. Results live only " \
                "in ctx until a Records step stores them, such as update_model.",
      "workflow" => "Move work through a business process. transition_state changes a status along its allowed " \
                    "changes (on a page record leave transitions empty to follow the entity's lifecycle), " \
                    "evaluate_rules looks up a result in a decision table (pricing tiers, eligibility, routing), and " \
                    "select_assignee picks the person who handles the record.",
      "finance" => "Money arithmetic that always adds up: calculate_pricing totals line items with discounts, tax " \
                   "and shipping, allocate_amount splits an amount into parts, and build_installment_plan makes a " \
                   "repayment schedule. They write results to ctx; store them with a Records step.",
      "communication" => "Tell people or other systems what happened: send_email with the recipients, subject and " \
                         "body written in the step, send_template_email only for an email template the user named, " \
                         "send_sms, create_notification for an in-app notice, send_chat_message, send_webhook and " \
                         "api_call. Use only addresses the admin gave, and never put a password, token or secret " \
                         "into a step.",
      "security" => "Accounts, credentials and data protection: authenticate and authorize users, register_member to " \
                    "sign a visitor up as a member, generate and verify tokens and signatures, and hash, encrypt, " \
                    "mask or sanitize data. Ordinary page processing rarely needs these.",
      "background" => "enqueue_job runs an allow-listed job later or on a schedule, such as a reminder. The submit " \
                      "does not wait for it.",
      "file" => "Make and move files: generate_document renders a PDF, generate_file writes a data file, " \
                "upload_file and download_file move files in and out of file fields, and compress_files and " \
                "decompress_files handle archives.",
      "caching" => "Keep a computed value in the tenant's cache for reuse across runs (cache_fetch, cache_read, " \
                   "cache_write, cache_delete). Rarely needed in page processing.",
      "concurrency" => "acquire_lock and release_lock stop two submits from processing the same thing at once. " \
                       "adjust_number already locks the record it changes, so use these only for other shared work.",
      "resilience" => "Guard against repeats and floods: idempotency_check stops a double click from processing " \
                      "the same request twice, and rate_limiter caps how often a step may pass.",
      "scheduling" => "Calendar rules: business_hours_check tests opening hours, deadline_check compares a due date " \
                      "or cutoff with now, and next_occurrence finds the next date of a repeating schedule.",
      "payments" => "request_payment takes a payment for what was submitted and refund_payment returns one. " \
                    "request_payment ends the run: place it last, after everything it charges for is saved, and put " \
                    "the status a successful payment sets in its paidFields instead of setting it on submit.",
      "outcome" => "Decide what happens after a successful submit: set_submission_outcome sets the message the " \
                   "person sees, skip_journey_steps leaves later journey steps out, and hand_off_to_module sends the " \
                   "person on to a module after the submission saves.",
      "service" => "invoke_service calls an allow-listed application service by name. Use it only for a service " \
                   "the user named; the other categories cover email, payments and HTTP calls.",
      "utility" => "Helpers for special cases: AI completions on submitted text, audit log entries, barcodes and QR " \
                   "codes, currency conversion, geolocation, translation and Liquid template rendering."
    }.freeze

    CONNECTION_DOC = "Directed arrow {from, to} between element ids; the run follows it when the source element " \
                     "succeeds. Only a decision has several outgoing connections: each carries matchValue (and a " \
                     "label), listed in branch order. A step that refuses the submission leaves the happy path on " \
                     "its own, so never draw failure arrows."

    def self.document
      @document ||= Assistant::SchemaGenerator.palette_document
    end

    def self.prompt
      Assistant::SchemaGenerator.prompt_palette
    end

    def self.reset!
      @document = nil
      @action_index = nil
      Assistant::SchemaGenerator.reset!
      UiConfigSchema.reset!
      StructureSchema.reset!
      Assistant::SchemaValidator.reset!
    end

    def self.human_label(key)
      key.to_s.tr("_", " ").split.map(&:capitalize).join(" ")
    end

    def self.known_action?(key)
      action_index.key?(key.to_s)
    end

    def self.action(key)
      action_index[key.to_s]
    end

    def self.canonical_key(key)
      row = action(key)
      row && row["action"]
    end

    def self.canonical_keys
      document.fetch("step_actions").map { |row| row["action"] }
    end

    # Config fields of a step action or element type that take {key, value} rows.
    def self.mapping_fields(key)
      row = action(key) || document.fetch("element_types").find { |element| element["type"] == key.to_s }
      Array(row && row["config_fields"]).filter_map { |field| field["name"] if field["role"] == "mapping" }
    end

    def self.action_index
      @action_index ||= document.fetch("step_actions").index_by { |row| row["action"] }
    end
    private_class_method :action_index
  end
end
