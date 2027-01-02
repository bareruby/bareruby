# frozen_string_literal: true

module BareRuby
  class CLI
    USAGE = <<~USAGE
      Usage: bareruby COMMAND

      Commands:
        new NAME         Create a project with a sample program that blinks an LED
        target add       Register a target: a machine, a binding, and a program to run on them
        target list      List the machines and the bindings that you can choose
        target edit      Change the name or the program of a target
        target remove    Remove a target from config/target.yml
        build            Build the program of each target from its compiled files

      Options:
        -h, --help       Show this message
        -v, --version    Show the version
    USAGE

    def initialize(argv)
      # In the C locale, Ruby gives arguments outside ASCII as binary data, which YAML.dump writes as !binary.
      @argv = argv.map { |arg| arg.encoding == Encoding::BINARY ? arg.dup.force_encoding(Encoding::UTF_8) : arg }
    end

    def run
      run_command
    rescue Error => e
      # warn prints nothing when Ruby runs with -W0.
      $stderr.print "bareruby: #{e.message}\n"
      1
    rescue Interrupt
      # Ctrl+C can leave the cursor on the line of a question, where the shell would continue with its prompt.
      $stderr.puts
      # Shells use 128 + the signal number for a process that a signal ended. SIGINT is 2.
      130
    end

    private

    def run_command
      case @argv
      in ["--version" | "-v", *] then $stdout.puts "bareruby #{VERSION}"
      in [] | ["--help" | "-h", *] then $stdout.puts USAGE
      in ["new", *argv] then create_project(argv)
      in ["target", *argv] then return run_target_command(argv)
      in ["build", *argv] then build_targets(argv)
      else return report_unknown_command
      end
      0
    end

    def run_target_command(argv)
      case argv
      in ["add", *options] then add_target(options)
      in ["list", *options] then list_targets(options)
      in ["edit", *options] then edit_target(options)
      in ["remove", *options] then remove_target(options)
      else return report_unknown_command
      end
      0
    end

    def report_unknown_command
      # warn prints nothing when Ruby runs with -W0.
      $stderr.print USAGE
      1
    end

    def create_project(argv)
      require_relative "command/new"
      Command::New.new(argv).run
    end

    def add_target(argv)
      set_up_bundle
      require_relative "command/target/add"
      Command::Target::Add.new(argv).run
    end

    def list_targets(argv)
      set_up_bundle
      require_relative "command/target/list"
      Command::Target::List.new(argv).run
    end

    def edit_target(argv)
      set_up_bundle
      require_relative "command/target/edit"
      Command::Target::Edit.new(argv).run
    end

    def remove_target(argv)
      set_up_bundle
      require_relative "command/target/remove"
      Command::Target::Remove.new(argv).run
    end

    def build_targets(argv)
      set_up_bundle
      require_relative "command/build"
      Command::Build.new(argv).run
    end

    def set_up_bundle
      require "bundler"
      # Without silence, Bundler prints its progress to the standard output when Gemfile.lock is missing or out of date.
      Bundler.ui.silence { Bundler.setup }
    rescue Bundler::GemfileNotFound
      raise Error, "no Gemfile was found in this directory or the directories above it. " \
                   "Run this command inside a project."
    rescue Bundler::GemNotFound => e
      raise Error, "#{e.message.chomp}\nRun `bundle install` to install the gems of the project."
    end
  end
end
