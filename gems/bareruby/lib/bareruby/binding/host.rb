# frozen_string_literal: true

require "open3"
require_relative "base"

module BareRuby
  module Binding
    class Host < Base
      def cxx_command(_adapter) = ["g++"]

      def build(adapter, generated_sources:, native_sources:, include_directory:, work_directory:)
        program = File.join(work_directory, "main")
        command = [*cxx_command(adapter), "-O2", "-flto", "-I", include_directory, "-o", program]
        messages, status = Open3.capture2e(*command, *generated_sources, *native_sources)
        raise Error, "g++ cannot build the program:\n#{messages.chomp}" unless status.success?

        $stderr.print messages
        [program]
      rescue Errno::ENOENT
        raise Error, "the host binding needs g++, which was not found in PATH"
      end
    end
  end
end
