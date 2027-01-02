# frozen_string_literal: true

require "fileutils"
require_relative "../version"

module BareRuby
  module Command
    class New
      GITIGNORE = <<~TEXT
        /.bareruby/
        /build/
      TEXT

      GEMFILE = <<~RUBY.freeze
        # frozen_string_literal: true

        source "https://rubygems.org"

        gem "bareruby", "~> #{VERSION}"
        gem "bareruby-stdlib", "~> #{VERSION}"
      RUBY

      MAIN_RB = <<~RUBY
        require "onboard_led"

        led = OnboardLED.new

        loop do
          led.on
          sleep_ms(500)
          led.off
          sleep_ms(500)
        end
      RUBY

      TARGET_YML = <<~YAML
        ---
        targets: []
      YAML

      FILES = {
        ".gitignore" => GITIGNORE, "Gemfile" => GEMFILE, "app/main.rb" => MAIN_RB, "config/target.yml" => TARGET_YML
      }.freeze

      def initialize(argv)
        @argv = argv
      end

      def run
        name = project_name
        create_directory(name)
        FILES.each { |path, content| write(File.join(name, path), content) }
        $stdout.puts <<~TEXT

          Next steps:
            cd #{name}
            bundle install
            bareruby target add
        TEXT
      end

      private

      def project_name
        case @argv
        in [name] then name
        else raise Error, "specify one project name: bareruby new NAME"
        end
      end

      def create_directory(name)
        Dir.mkdir(name)
      rescue Errno::EEXIST
        raise Error, "#{name} already exists"
      end

      def write(path, content)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, content)
        $stdout.puts "Created #{path}"
      end
    end
  end
end
