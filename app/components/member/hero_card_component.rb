# frozen_string_literal: true

module Member
  class HeroCardComponent < ApplicationComponent
    include UsesSiteChrome
    def initialize(greeting:, name:, subhead:, status: nil, initials: nil)
      @greeting = greeting
      @name     = name
      @subhead  = subhead
      @status   = status
      @initials = initials
    end

    attr_reader :greeting, :name, :subhead, :status, :initials
  end
end
