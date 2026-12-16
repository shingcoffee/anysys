# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      # Assembles the system prompt from an ordered list of sections.
      #
      # The running order below IS the prompt outline, and it is the only place
      # that changes when a section is added, removed or moved. Sections are
      # independent: each renders from {Context} alone and drops itself when it
      # has nothing to contribute.
      class Composer
        # Ordering rationale: identity first, then what the platform can do,
        # then the machine contract, then how to apply it, then examples, and
        # finally the tenant's own data so the most situational context sits
        # closest to the conversation.
        OUTLINES = {
          entity: [
            Sections::Role,
            Sections::EntityPlatform,
            Sections::EntityCapabilities,
            Sections::OperationTools,
            Sections::Clarifying,
            Sections::EntityAuthoring,
            Sections::EntityExamples,
            Sections::PageProcessing,
            Sections::SubsystemBuilds,
            Sections::FlowchartHandoff,
            Sections::WebsiteSectionKit,
            Sections::WebsiteContract,
            Sections::WebsiteAuthoring,
            Sections::HelpGuides,
            Sections::EntityCatalog,
            Sections::EntityFocus,
            Sections::PendingProposal,
            Sections::WebsiteCatalog,
            Sections::WebsiteImages,
            Sections::Mentions
          ].freeze,
          # The entity chat as a customer admin gets it: sub-system builds,
          # website pages and help guides, with no entity, page or flowchart
          # authoring.
          customer: [
            Sections::CustomerRole,
            Sections::OperationTools,
            Sections::Clarifying,
            Sections::SubsystemBuilds,
            Sections::WebsiteSectionKit,
            Sections::WebsiteContract,
            Sections::WebsiteAuthoring,
            Sections::HelpGuides,
            Sections::SubsystemCatalog,
            Sections::WebsiteCatalog,
            Sections::WebsiteImages
          ].freeze,
          flowchart: [
            Sections::Role,
            Sections::FlowchartContract,
            Sections::EntityCatalog,
            Sections::FlowchartCatalog,
            Sections::Mentions
          ].freeze,
          # A build writes processing for one page it already chose, so the
          # model is shown no chat role, flowchart catalog or mentions.
          processing: [
            Sections::ProcessingContract,
            Sections::ProcessingEntities
          ].freeze
        }.freeze

        MODES = OUTLINES.keys.freeze

        def self.call(context:)
          new(context: context).call
        end

        def initialize(context:)
          @context = context
          @outline = OUTLINES.fetch(outline_key) do
            raise ArgumentError, "unsupported prompt mode: #{context.mode}"
          end
        end

        # @return [String] the system message content
        def call
          @outline.filter_map { |section| section.new(@context).render }.join("\n\n")
        end

        private

        def outline_key
          @context.mode == :entity && !@context.builder? ? :customer : @context.mode
        end
      end
    end
  end
end
