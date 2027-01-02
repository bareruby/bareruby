# frozen_string_literal: true

require "bareruby/command/target/remove"
require "bundler"
require "fileutils"
require "tmpdir"

RSpec.describe BareRuby::Command::Target::Remove do
  let(:root) { Dir.mktmpdir }
  let(:path) { File.join(root, "config/target.yml") }
  let(:text) { <<~YAML }
    ---
    targets:
    - name: simulator
      machine: host
      binding: host
      app_root_file: app/main.rb
      boards: []
    - name: blink
      note: on the shelf
      machine: host
      binding: host
      app_root_file: app/blink.rb
      boards:
      - blink_01
    - name: sensor
      machine: host
      binding: host
      app_root_file: app/sensor.rb
      boards: []
  YAML

  before do
    allow(Bundler).to receive(:root).and_return(root)
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, text)
    $stdout = StringIO.new
  end

  after do
    $stdout = STDOUT
    FileUtils.remove_entry(root)
  end

  describe "#run" do
    subject(:run) { described_class.new(argv).run }

    context "with the name of a target that has a board and a key that a user added" do
      let(:argv) { %w[--target blink] }

      let(:expected_text) { <<~TEXT }
        Removed this target from config/target.yml:

        - name: blink
          note: on the shelf
          machine: host
          binding: host
          app_root_file: app/blink.rb
          boards:
          - blink_01
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
    end

    context "with --target twice" do
      let(:argv) { %w[--target simulator --target blink] }

      it { expect { run }.to raise_error(BareRuby::Error, "specify only one --target NAME") }
    end

    context "without --target" do
      let(:argv) { [] }

      it { expect { run }.to raise_error(BareRuby::Error, "specify the target to remove with --target NAME") }
    end

    context "with --target that does not have its value" do
      let(:argv) { ["--target"] }

      it { expect { run }.to raise_error(BareRuby::Error, "missing argument: --target") }
    end

    context "with an option that does not exist" do
      let(:argv) { %w[--target blink --board blink_01] }

      it { expect { run }.to raise_error(BareRuby::Error, "invalid option: --board") }
    end

    context "with a name that contains an uppercase letter and that a user wrote by hand" do
      let(:argv) { %w[--target Blink] }
      let(:text) { <<~YAML }
        ---
        targets:
        - name: Blink
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      YAML

      let(:expected_text) { <<~TEXT.chomp }
        the target name "Blink" in config/target.yml cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
        Fix the name in config/target.yml.
      TEXT

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end
  end

  describe "config/target.yml after #run" do
    subject { File.read(path) }

    context "with the name of a target between two other targets" do
      before { described_class.new(%w[--target blink]).run }

      let(:expected_text) { <<~YAML }
        ---
        targets:
        - name: simulator
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
        - name: sensor
          machine: host
          binding: host
          app_root_file: app/sensor.rb
          boards: []
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with the name of a target whose gems are not in the bundle" do
      let(:text) { <<~YAML }
        ---
        targets:
        - name: blink
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/main.rb
          boards: []
      YAML

      before do
        allow(Gem).to receive(:loaded_specs).and_return({})
        described_class.new(%w[--target blink]).run
      end

      it { is_expected.to eq("---\ntargets: []\n") }
    end

    context "with a name that no target has" do
      before do
        described_class.new(%w[--target led]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "with --target twice" do
      before do
        described_class.new(%w[--target simulator --target blink]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "without --target" do
      before do
        described_class.new([]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "with --target that does not have its value" do
      before do
        described_class.new(["--target"]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "with a name that contains an uppercase letter and that a user wrote by hand" do
      let(:text) { <<~YAML }
        ---
        targets:
        - name: Blink
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      YAML

      before do
        described_class.new(%w[--target Blink]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end
  end

  describe "directories of generated files after #run" do
    subject { Dir.glob("{.bareruby/*,build}{,/*}", base: root) }

    before do
      FileUtils.mkdir_p(directories.map { |directory| File.join(root, directory) })
      directories.each { |directory| File.write(File.join(root, directory, "main.cpp"), "") }
    end

    context "with the directories of the target" do
      let(:directories) { %w[.bareruby/compile/blink .bareruby/build/blink build/blink] }

      before { described_class.new(%w[--target blink]).run }

      it { is_expected.to contain_exactly(".bareruby/compile", ".bareruby/build", "build") }
    end

    context "with the directories of another target" do
      let(:directories) { %w[.bareruby/compile/sensor .bareruby/build/sensor build/sensor] }

      before { described_class.new(%w[--target blink]).run }

      it { is_expected.to include(*directories) }
    end

    context "with only one of the directories of the target" do
      let(:directories) { %w[.bareruby/compile/blink] }

      before { described_class.new(%w[--target blink]).run }

      it { is_expected.to contain_exactly(".bareruby/compile") }
    end

    context "with a name that no target has" do
      let(:directories) { %w[.bareruby/compile/led .bareruby/build/led build/led] }

      before do
        described_class.new(%w[--target led]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to include(*directories) }
    end

    context "with an empty name that a user wrote by hand" do
      let(:text) { <<~YAML }
        ---
        targets:
        - name: ""
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      YAML
      let(:directories) { %w[.bareruby/compile/sensor .bareruby/build/sensor build/sensor] }

      before do
        described_class.new(["--target", ""]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to include(*directories) }
    end

    context "with a name that contains an uppercase letter and that a user wrote by hand" do
      let(:text) { <<~YAML }
        ---
        targets:
        - name: Blink
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
      YAML
      let(:directories) { %w[.bareruby/compile/Blink .bareruby/build/Blink build/Blink] }

      before do
        described_class.new(%w[--target Blink]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to include(*directories) }
    end
  end
end
