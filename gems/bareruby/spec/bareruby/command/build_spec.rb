# frozen_string_literal: true

require "bareruby/command/build"
require "bundler"
require "fileutils"
require "tmpdir"

RSpec.describe BareRuby::Command::Build do
  let(:root) { Dir.mktmpdir }
  let(:text) { <<~YAML }
    ---
    targets:
    - name: blink
      machine: host
      binding: host
      app_root_file: app/blink.rb
      boards: []
  YAML

  before do
    allow(Bundler).to receive(:root).and_return(root)
    FileUtils.mkdir_p(File.join(root, "config"))
    File.write(File.join(root, "config/target.yml"), text)
  end

  after { FileUtils.remove_entry(root) }

  describe "#run" do
    subject(:run) { described_class.new(argv).run }

    context "with --target that does not have its value" do
      let(:argv) { ["--target"] }

      it { expect { run }.to raise_error(BareRuby::Error, "missing argument: --target") }
    end

    context "with an option that does not exist" do
      let(:argv) { %w[--target blink --board blink_01] }

      it { expect { run }.to raise_error(BareRuby::Error, "invalid option: --board") }
    end

    context "with the name of a target without --target" do
      let(:argv) { %w[blink] }

      it { expect { run }.to raise_error(BareRuby::Error, "invalid argument: blink") }
    end

    context "without targets in config/target.yml" do
      let(:argv) { [] }
      let(:text) { "---\ntargets: []\n" }

      let(:expected_text) { <<~TEXT.chomp }
        no targets are registered in config/target.yml.
        Run `bareruby target add` to register a target.
      TEXT

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "without a value for targets in config/target.yml" do
      let(:argv) { [] }
      let(:text) { "---\ntargets:\n" }

      let(:expected_text) { <<~TEXT.chomp }
        no targets are registered in config/target.yml.
        Run `bareruby target add` to register a target.
      TEXT

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with a target that is not compiled before a target whose gems are not in the bundle" do
      let(:argv) { [] }
      let(:text) { <<~YAML }
        ---
        targets:
        - name: simulator
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
        - name: blink
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/blink.rb
          boards: []
      YAML

      it { expect { run }.to raise_error(BareRuby::Error, /\Athe gem bareruby-machine-example-board is not in the bundle/) }
    end
  end
end
