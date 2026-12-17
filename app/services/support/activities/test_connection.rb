# frozen_string_literal: true

module Support
  module Activities
    class TestConnection < Base
      def call
        with_zammad(detailed: true) do
          me = Support::Zammad::Connection.open { |client| client.user.find("me") }
          Result.ok(Support::Zammad::Coerce.hash(me).slice(:id, :email, :firstname, :lastname))
        end
      end
    end
  end
end
