# frozen_string_literal: true

require "bareruby/command/target/add"
require "bundler"
require "fileutils"
require "tmpdir"

RSpec.describe BareRuby::Command::Target::Add do
  let(:root) { Dir.mktmpdir }
  let(:path) { File.join(root, "config/target.yml") }
  let(:gems_directory) { File.expand_path("../../../fixtures/gems", __dir__) }
  let(:gem_directories) { gem_names.map { |name| File.join(gems_directory, name) } }
  let(:gemspec_paths) { gem_names.map { |name| File.join(gems_directory, name, "#{name}.gemspec") } }
  let(:gemspecs) { gemspec_paths.map { |gemspec_path| Gem::Specification.load(gemspec_path) } }

  before do
    allow(Bundler).to receive(:root).and_return(root)
    allow(Gem).to receive(:loaded_specs).and_return(gemspecs.to_h { |gemspec| [gemspec.name, gemspec] })
    $LOAD_PATH.unshift(*gem_directories.map { |directory| File.join(directory, "lib") })
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, "---\ntargets: []\n")
    $stdout = StringIO.new
  end

  after do
    $stdout = STDOUT
    $LOAD_PATH.shift(gem_directories.size)
    FileUtils.remove_entry(root)
  end

  describe "#run" do
    subject(:run) { described_class.new(argv).run }

    context "with every item of a target of a machine gem" do
      let(:gem_names) { %w[bareruby-machine-example-board bareruby-binding-example-first_sdk] }
      let(:machine_options) { %w[--machine example-board --binding example-first_sdk] }
      let(:argv) { ["--name", "blink", *machine_options, "--app-root-file", "app/main.rb"] }

      let(:expected_text) { <<~TEXT }
        Added this target to config/target.yml:

        - name: blink
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/main.rb
          boards: []
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
    end

    context "without --binding for a machine that supports one binding" do
      let(:gem_names) { [] }
      let(:argv) { %w[--name simulator --machine host --app-root-file app/main.rb] }

      let(:expected_text) { <<~TEXT }
        Added this target to config/target.yml:

        - name: simulator
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
    end

    context "without options" do
      let(:gem_names) { [] }
      let(:argv) { [] }

      let(:expected_text) { "specify the missing options: --name, --machine, --binding, --app-root-file" }

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "without --name and --app-root-file" do
      let(:gem_names) { [] }
      let(:argv) { %w[--machine host] }

      let(:expected_text) { "specify the missing options: --name, --app-root-file" }

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "without --binding for a machine that supports two bindings" do
      let(:gem_names) { %w[bareruby-machine-example-board bareruby-binding-example-first_sdk] }
      let(:argv) { %w[--name blink --machine example-board --app-root-file app/main.rb] }

      let(:expected_text) { "specify the missing options: --binding" }

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end
  end

  describe "config/target.yml after #run" do
    subject { File.read(path) }

    context "with a target that is registered before" do
      let(:gem_names) { [] }
      let(:machine_options) { %w[--machine host --binding host] }

      before do
        described_class.new(["--name", "first", *machine_options, "--app-root-file", "app/main.rb"]).run
        described_class.new(["--name", "second", *machine_options, "--app-root-file", "app/blink.rb"]).run
      end

      let(:expected_text) { <<~YAML }
        ---
        targets:
        - name: first
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
        - name: second
          machine: host
          binding: host
          app_root_file: app/blink.rb
          boards: []
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "without --app-root-file" do
      let(:gem_names) { [] }

      before do
        described_class.new(%w[--name simulator --machine host]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq("---\ntargets: []\n") }
    end
  end
end
