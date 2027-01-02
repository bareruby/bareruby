# frozen_string_literal: true

module BareRuby
  class CLI
    def initialize(argv)
      @argv = argv
    end

    def run
      case @argv.first
      when "--version", "-v" then $stdout.puts "bareruby #{VERSION}"
      end
      0
    end
  end
end
