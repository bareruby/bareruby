# frozen_string_literal: true

require_relative "base"

module BareRuby
  module Binding
    class Host < Base
      def cxx_command(_adapter) = ["g++"]
    end
  end
end
