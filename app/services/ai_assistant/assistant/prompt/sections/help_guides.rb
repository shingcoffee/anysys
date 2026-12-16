# frozen_string_literal: true

module AiAssistant
  module Assistant
    module Prompt
      module Sections
        # The customer help guides, so a "how do I…" question is answered with
        # a link to the guide rather than steps the model recalls. Paths are
        # listed in full because the model must never compose one.
        class HelpGuides < Section
          heads "Help guides"

          ENGLISH = "en"
          CHINESE = "zh-CN"

          private

          def body
            guides = context.help_guides
            return nil if guides.fetch(ENGLISH, []).empty?

            [instructions(guides.fetch(ENGLISH).first), home, listing(guides)].join("\n\n")
          end

          def instructions(example)
            <<~TEXT.strip
              The workspace has step-by-step guides for administrators. When the admin asks how to do something
              in the workspace (manage users, take payments, send email, publish the website, change settings),
              reply `chat` with a markdown link to the guide that covers it and one sentence on what it walks
              through, for example `[#{example.title}](#{example.path})`.

              - Link the guide in the language you reply in: its English path when you reply in English, its
                Chinese path when you reply in Chinese. Copy the path exactly as listed; never invent a path
                or link a guide that is not listed.
              - Don't retell the guide's steps: the link is the answer. When no guide covers the question, say
                so and link the guides home.
            TEXT
          end

          def home
            "Guides home: English `#{context.help_home_path(ENGLISH)}` · Chinese `#{context.help_home_path(CHINESE)}`"
          end

          def listing(guides)
            chinese = guides.fetch(CHINESE, []).index_by(&:slug)
            guides.fetch(ENGLISH).map do |guide|
              translated = chinese[guide.slug]
              [
                "- **#{plain(guide.title)}** — #{plain(guide.summary)}",
                "  English: `#{guide.path}`",
                ("  Chinese (#{plain(translated.title)}): `#{translated.path}`" if translated)
              ].compact.join("\n")
            end.join("\n")
          end
        end
      end
    end
  end
end
