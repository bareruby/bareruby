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
        Created blink/.gitignore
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

    context "with the name of a directory that exists" do
      let(:argv) { ["blink"] }

      before { Dir.mkdir("blink") }

      it { expect { run }.to raise_error(BareRuby::Error, "blink already exists") }
    end

    context "with the name of a file that exists" do
      let(:argv) { ["blink"] }

      before { File.write("blink", "") }

      it { expect { run }.to raise_error(BareRuby::Error, "blink already exists") }
    end

    context "without a name" do
      let(:argv) { [] }

      it { expect { run }.to raise_error(BareRuby::Error, "specify one project name: bareruby new NAME") }
    end

    context "with two names" do
      let(:argv) { %w[blink sensor] }

      it { expect { run }.to raise_error(BareRuby::Error, "specify one project name: bareruby new NAME") }
    end
  end

  describe "the paths in the directory after #run raises BareRuby::Error" do
    subject { Dir.glob("**/*") }

    context "with the name of a directory that exists" do
      before do
        Dir.mkdir("blink")
        described_class.new(["blink"]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to match(["blink"]) }
    end

    context "with two names" do
      before do
        described_class.new(%w[blink sensor]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to be_empty }
    end
  end

  describe ".gitignore after #run" do
    subject { File.read("blink/.gitignore") }

    context "with a name that is not used" do
      before { described_class.new(["blink"]).run }

      let(:expected_text) { <<~TEXT }
        /.bareruby/
        /build/
      TEXT

      it { is_expected.to eq(expected_text) }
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
