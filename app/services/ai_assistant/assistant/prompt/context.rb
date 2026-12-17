# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      # Everything a prompt section is allowed to read. Sections receive this
      # and nothing else, so adding a section never widens their reach into the
      # conversation or the request.
      class Context
        REFERENCE_KEYS = %w[entity_id related_entity_id].freeze

        attr_reader :conversation, :mode

        # +catalog_entity_ids+: limits the entity catalog to these entities and
        # the ones they reference; nil lists every entity.
        # +domain_id+: limits the domains, entities, flowcharts and mentions
        # listed to that domain's. Without it a chat turn still lists only the
        # entities of the domain it works on (WorkingDomain), with the other
        # domains by name; when it works on none, the whole workspace's.
        def initialize(conversation:, mode:, catalog_entity_ids: nil, domain_id: nil)
          @conversation = conversation
          @mode = mode.to_sym
          @catalog_entity_ids = catalog_entity_ids
          @domain_id = domain_id
        end

        def customer_id
          conversation.customer_id
        end

        def customer
          conversation.customer
        end

        # Live customer-owned entity definitions for this tenant, in the
        # public vocabulary the operations speak.
        def entity_catalog
          @entity_catalog ||= @catalog_entity_ids ? scoped_entity_catalog : catalog_entries
        end

        # Customer-owned domains and the non-bridge entities placed in each;
        # while a turn works on one domain, only that domain lists them.
        def domain_catalog
          @domain_catalog ||= begin
            domains = EntityDomain.for_customer(customer_id).by_name
            domains = domains.where(id: @domain_id) if domain_scoped?
            domains = domains.to_a
            listed = working_domain ? [working_domain.id] : domains.map(&:id)
            memberships = EntityDomainMembership.for_customer(customer_id).where(entity_domain_id: listed)
            names_by_id = Entity.where(customer_id: customer_id, id: memberships.map(&:entity_id))
                                .non_bridge
                                .pluck(:id, :name)
                                .to_h
            grouped = memberships.group_by(&:entity_domain_id)
            domains.map do |domain|
              row = { "name" => domain.name, "description" => domain.description, "color" => domain.color }
              next row unless listed.include?(domain.id)

              row.merge("entities" => Array(grouped[domain.id]).filter_map do |membership|
                names_by_id.key?(membership.entity_id) && { "id" => membership.entity_id, "name" => names_by_id[membership.entity_id] }
              end)
            end
          end
        end

        # The domain this turn works on: the given domain_id's, else in chat
        # the one the conversation shows (WorkingDomain); nil when none.
        def working_domain
          return @working_domain if defined?(@working_domain)

          @working_domain =
            if domain_scoped?
              EntityDomain.for_customer(customer_id).find_by(id: @domain_id)
            elsif mode == :entity
              WorkingDomain.call(conversation: conversation, mentions: mentions, pinned_entity: pinned_entity)
            end
        end

        def native_tools?
          settings = AiAssistant::ProviderSettings.active_for(:generation)
          settings&.provider_class&.supports_native_tools? == true
        end

        def operations_context
          @operations_context ||= Operations::Context.new(
            customer: customer,
            actor: conversation.user,
            channel: "assistant",
            conversation: conversation
          )
        end

        def flowchart_catalog
          return [] unless flowchart_visible?

          @flowchart_catalog ||= begin
            catalog = FlowchartDefinitions::Catalog.for_customer(customer_id)
            domain_scoped? ? catalog.select { |row| domain_flowchart_ids.include?(row["id"]) } : catalog
          end
        end

        def flowchart_visible?
          FlowchartVisibility.allowed?(conversation.user)
        end

        # Whether this chat is the owner's builder or a customer admin's.
        def builder?
          capabilities.builder?
        end

        def tool?(name)
          capabilities.tool?(name)
        end

        # The tenant's domains by name and description only: the sub-systems a
        # customer admin may extend with a new build.
        def subsystems
          @subsystems ||= EntityDomain.for_customer(customer_id).by_name.map do |domain|
            { "name" => domain.name, "description" => domain.description }
          end
        end

        # The customer help guides, per locale, with the path each opens at.
        def help_guides
          @help_guides ||= CustomerDocs::Catalog::LOCALES.index_with do |locale|
            CustomerDocs::Repository.new(customer_id: customer_id, locale: locale, route_options: { locale: locale })
                                    .guide_groups.flat_map(&:entries)
          end
        end

        def help_home_path(locale)
          Rails.application.routes.url_helpers.admin_help_docs_path(customer_id, locale: locale)
        end

        # Whether a sub-system build started here makes staff journeys only.
        def admin_only_builds?
          return @admin_only_builds if defined?(@admin_only_builds)

          @admin_only_builds = AiAssistant::SubsystemBuild.admin_only_for?(customer)
        end

        def mentions
          @mentions ||= begin
            found = Mentions.for_message(
              conversation.messages.where(role: "user").order(:id).last,
              customer_id: customer_id,
              viewer: conversation.user
            )
            domain_scoped? ? found.select { |mention| in_domain?(mention) } : found
          end
        end

        # The entity this turn is about, if any.
        #
        # A mention replaces the workspace pin outright rather than falling
        # back to it: once the admin has named something, pointing the model at
        # whatever happens to be on screen would contradict the mention. So a
        # turn that mentions only a flowchart has no focused entity at all.
        def focused_entity
          return @focused_entity if defined?(@focused_entity)

          @focused_entity = mentions.any? ? mentioned_entity : listed(pinned_entity)
        end

        # The entity ids the catalog may list: the working domain's and the
        # ones the admin mentioned; nil when the whole workspace is listed.
        def listed_entity_ids
          return @listed_entity_ids if defined?(@listed_entity_ids)

          @listed_entity_ids = scoped? ? domain_entity_ids | mentions.select { |mention| mention.kind == "entity" }.map(&:id) : nil
        end

        def website_enabled?
          return @website_enabled if defined?(@website_enabled)

          @website_enabled = FeatureModules::Website::Registration.enabled_for?(customer_id)
        end

        def website
          return @website if defined?(@website)

          @website = Website.find_by(customer_id: customer_id)
        end

        def website_pages
          @website_pages ||= website ? website.pages.where(customer_id: customer_id).reorder(:position, :id).to_a : []
        end

        # Launched journeys this tenant's visitors can open, in domain order.
        def public_forms
          @public_forms ||= Journey.for_customer(customer_id).launched
                                   .for_any_audience([EntityAttributeAudience::PUBLIC]).in_order.to_a
        end

        # The website page pinned to the workspace preview. Artifact.resolve
        # already drops it once the Website module is off.
        def focused_website_page
          resolved = pinned_artifact
          resolved.record if resolved&.kind == "website_page"
        end

        # Images the admin attached in this conversation, addressable by token.
        def uploads
          @uploads ||= Websites::Assistant::Uploads.new(conversation: conversation)
        end

        # The parked update the admin has not yet approved, when it is still
        # live for this conversation. Nil for flowchart proposals, settled
        # invocations, and rows that do not belong to this tenant or thread.
        def pending_operation_proposal
          return @pending_operation_proposal if defined?(@pending_operation_proposal)

          @pending_operation_proposal = find_pending_operation_proposal
        end

        private

        def scoped_entity_catalog
          entries = catalog_entries(@catalog_entity_ids)
          entries + catalog_entries(entries.flat_map { |entry| referenced_entity_ids(entry) } - entries.pluck("id"))
        end

        def capabilities
          @capabilities ||= Capabilities.for(conversation.user)
        end

        def domain_scoped? = !@domain_id.nil?
        def scoped? = domain_scoped? || working_domain.present?

        def listed(entity)
          entity if entity && (listed_entity_ids.nil? || listed_entity_ids.include?(entity.id))
        end

        def domain_entity_ids
          @domain_entity_ids ||= EntityDomainMembership.for_customer(customer_id)
                                                       .where(entity_domain_id: @domain_id || working_domain&.id).pluck(:entity_id)
        end

        # The flowcharts the domain's pages process their submissions with.
        def domain_flowchart_ids
          @domain_flowchart_ids ||= Page.where(customer_id: customer_id).for_entities(domain_entity_ids)
                                        .where.not(flowchart_id: nil).distinct.pluck(:flowchart_id)
        end

        def in_domain?(mention)
          case mention.kind
          when "entity" then domain_entity_ids.include?(mention.id)
          when "flowchart" then domain_flowchart_ids.include?(mention.id)
          else false
          end
        end

        def catalog_entries(ids = nil)
          scope = Entity.where(customer_id: customer_id).non_bridge
          scope = scope.where(id: ids) unless ids.nil?
          scope = scope.where(id: listed_entity_ids) unless listed_entity_ids.nil?
          mapper = EntityDefinitions::Api::Mapper.new(customer: customer)
          scope.by_name.includes(current_version: :content).map { |entity| mapper.from_entity(entity) }
        end

        # Choice lists, aggregates and associations name the entity they read.
        def referenced_entity_ids(entry)
          sources = Array(entry["attributes"]).flat_map { |attribute| [attribute["options"], attribute["aggregate"]] }
          (sources + Array(entry["associations"])).grep(Hash).flat_map { |source| source.values_at(*REFERENCE_KEYS) }.compact
        end

        # The first entity named, which is the subject when several are (as in
        # "bridge @Student to @Course").
        def mentioned_entity
          mentions.find { |mention| mention.kind == "entity" }&.record
        end

        def pinned_entity
          resolved = pinned_artifact
          return nil unless resolved

          case resolved.kind
          when "entity" then resolved.record
          when "page" then resolved.record.entity
          end
        end

        def pinned_artifact
          return @pinned_artifact if defined?(@pinned_artifact)

          @pinned_artifact = Artifact.resolve(conversation, customer: customer, viewer: conversation.user)
        end

        def find_pending_operation_proposal
          message = conversation.messages.where(role: "assistant").with_pending_proposal.order(id: :desc).first
          proposal = message&.proposal(:pending)
          return unless proposal && proposal["kind"].to_s == "operation"

          invocation = OperationInvocation.find_by(
            id: proposal["invocation_id"],
            customer_id: customer_id,
            conversation_id: conversation.id
          )
          return unless invocation&.awaiting_confirmation?

          { "operation" => invocation.operation, "input" => invocation.input }
        end
      end
    end
  end
end
