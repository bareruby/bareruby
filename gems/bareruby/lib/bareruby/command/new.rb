# frozen_string_literal: true

require "fileutils"

module BareRuby
  module Command
    class New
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

      FILES = { "app/main.rb" => MAIN_RB, "config/target.yml" => TARGET_YML }.freeze

      def initialize(argv)
        @argv = argv
      end

      def run
        name = @argv.first
        FILES.each { |path, content| write(File.join(name, path), content) }
      end

      private

      def write(path, content)
        FileUtils.mkdir_p(File.dirname(path))
        File.write(path, content)
      end
    end
  end
end
