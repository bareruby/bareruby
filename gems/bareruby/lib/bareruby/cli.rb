# frozen_string_literal: true

module BareRuby
  class CLI
    USAGE = <<~USAGE
      Usage: bareruby COMMAND

      Options:
        -h, --help       Show this message
        -v, --version    Show the version
    USAGE

    def initialize(argv)
      @argv = argv
    end

    def run
      case @argv.first
      when "--version", "-v" then $stdout.puts "bareruby #{VERSION}"
      when "--help", "-h", nil then $stdout.puts USAGE
      end
      0
    end
  end
end
