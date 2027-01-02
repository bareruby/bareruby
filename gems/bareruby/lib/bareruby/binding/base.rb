# frozen_string_literal: true

module BareRuby
  module Binding
    class Base
      def install_tools(adapter); end

      def cxx_command(adapter)
        raise NotImplementedError, "#{self.class} must define cxx_command"
      end

      def build(adapter, generated_sources:, native_sources:, include_directory:, work_directory:)
        raise NotImplementedError, "#{self.class} must define build"
      end
    end
  end
end
