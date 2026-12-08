# frozen_string_literal: true

module Operations
  class SetDomainSkeleton < Base
    include DomainLookup

    key "set_domain_skeleton"
    version 1
    title "Set domain skeleton"
    summary "Set the default visual style for all public and member form pages in one sub-system of this workspace. Name the domain as list_catalog lists it. Send an active page style key from list_catalog's page_skeletons, or none to clear the default. Does not change per-page overrides. Applies immediately."
    schema "set_domain_skeleton.json"
    annotations read_only: false, destructive: false, idempotent: true, confirmation: :never
    insert_defaults false

    register!

    def validate(input)
      [domain_violation(input["domain"]), skeleton_violation(input["skeleton"])].compact
    end

    def plan(input)
      domain = named_domain(input["domain"])
      domain ? [{ "kind" => "domain", "action" => "updated", "name" => domain.name }] : []
    end

    def perform(input)
      domain = named_domain(input["domain"])
      key = input["skeleton"].to_s == "none" ? nil : input["skeleton"].to_s
      result = EntityDomains::Activities::Save.call(
        domain: domain,
        params: { "name" => domain.name, "page_skeleton_key" => key.to_s },
        customer_id: context.customer.id
      )
      unless result.success?
        return Outcome.invalid(operation: self.class.key, violations: [
          skeleton_violation(input["skeleton"]) || Violation.new(code: "schema.invalid")
        ].compact)
      end

      Outcome.succeeded(
        operation: self.class.key,
        data: { "domain" => domain.name, "page_skeleton" => domain.reload.page_skeleton_key },
        effects: [{ "kind" => "domain", "action" => "updated", "name" => domain.name }]
      )
    end

    private

    def skeleton_violation(key)
      token = key.to_s
      return if token == "none"
      return if PageSkeleton.active.exists?(key: token)

      Violation.new(pointer: "/skeleton", code: "page_skeleton.not_found", details: { "key" => token })
    end
  end
end
