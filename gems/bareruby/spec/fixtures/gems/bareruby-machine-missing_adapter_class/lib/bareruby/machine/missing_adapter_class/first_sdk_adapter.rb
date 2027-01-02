# frozen_string_literal: true

require "bareruby/machine/adapter"

module BareRuby
  module Machine
    module MissingAdapterClass
      class SecondSDKAdapter < BareRuby::Machine::Adapter
      end
    end
  end
end
