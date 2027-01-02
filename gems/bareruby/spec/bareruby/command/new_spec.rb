# frozen_string_literal: true

require "bareruby/command/new"
require "bundler"
require "tmpdir"

RSpec.describe BareRuby::Command::New do
  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before { $stdout = StringIO.new }

  after { $stdout = STDOUT }

  describe "#run" do
    subject(:run) { described_class.new(argv).run }

    context "with a name that is not used" do
      let(:argv) { ["blink"] }

      let(:expected_text) { <<~TEXT }
        Created blink/Gemfile
        Created blink/app/main.rb
        Created blink/config/target.yml

        Next steps:
          cd blink
          bundle install
          bareruby target add
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
    end
  end

  describe "app/main.rb after #run" do
    subject { File.read("blink/app/main.rb") }

    context "with a name that is not used" do
      before { described_class.new(["blink"]).run }

      let(:expected_text) { <<~RUBY }
        require "onboard_led"

        led = OnboardLED.new

        loop do
          led.on
          sleep_ms(500)
          led.off
          sleep_ms(500)
        end
      RUBY

      it { is_expected.to eq(expected_text) }
    end
  end

  describe "config/target.yml after #run" do
    subject { File.read("blink/config/target.yml") }

    context "with a name that is not used" do
      before { described_class.new(["blink"]).run }

      let(:expected_text) { <<~YAML }
        ---
        targets: []
      YAML

      it { is_expected.to eq(expected_text) }
    end
  end

  describe "Gemfile after #run" do
    subject { File.read("blink/Gemfile") }

    context "with a name that is not used" do
      before { described_class.new(["blink"]).run }

      let(:expected_text) { <<~RUBY }
        # frozen_string_literal: true

        source "https://rubygems.org"

        gem "bareruby", "~> #{BareRuby::VERSION}"
        gem "bareruby-stdlib", "~> #{BareRuby::VERSION}"
      RUBY

      it { is_expected.to eq(expected_text) }
    end
  end

  describe "the dependencies that Bundler reads from Gemfile after #run" do
    subject { Bundler::Definition.build("blink/Gemfile", nil, nil).dependencies.map(&:to_s) }

    context "with a name that is not used" do
      before { described_class.new(["blink"]).run }

      let(:expected_dependencies) { ["bareruby (~> #{BareRuby::VERSION})", "bareruby-stdlib (~> #{BareRuby::VERSION})"] }

      it { is_expected.to match(expected_dependencies) }
    end
  end
end
