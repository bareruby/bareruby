# frozen_string_literal: true

module BareRuby
  class CLI
    USAGE = <<~USAGE
      Usage: bareruby COMMAND

      Commands:
        target list      List the machines and the bindings that you can choose

      Options:
        -h, --help       Show this message
        -v, --version    Show the version
    USAGE

    def initialize(argv)
      @argv = argv
    end

    def run
      case @argv
      in ["--version" | "-v", *] then $stdout.puts "bareruby #{VERSION}"
      in [] | ["--help" | "-h", *] then $stdout.puts USAGE
      in ["target", "list", *argv] then list_targets(argv)
      else
        # warn prints nothing when Ruby runs with -W0.
        $stderr.print USAGE
        return 1
      end
      0
    end

    private

    def list_targets(argv)
      set_up_bundle
      require_relative "command/target/list"
      Command::Target::List.new(argv).run
    end

    def set_up_bundle
      require "bundler"
      # Without silence, Bundler prints its progress to the standard output when Gemfile.lock is missing or out of date.
      Bundler.ui.silence { Bundler.setup }
    end
  end
end
