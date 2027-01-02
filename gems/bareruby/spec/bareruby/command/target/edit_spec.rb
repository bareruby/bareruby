# frozen_string_literal: true

require "bareruby/command/target/edit"
require "bundler"
require "fileutils"
require "tmpdir"

RSpec.describe BareRuby::Command::Target::Edit do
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

    context "with --app-root-file" do
      let(:argv) { %w[--target blink --app-root-file app/fade.rb] }

      let(:expected_text) { <<~TEXT }
        Changed this target in config/target.yml:

        - name: blink
          note: on the shelf
          machine: host
          binding: host
          app_root_file: app/fade.rb
          boards:
          - blink_01
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
    end

    context "with --name and --app-root-file" do
      let(:argv) { %w[--target blink --name fade --app-root-file app/fade.rb] }

      let(:expected_text) { <<~TEXT }
        Changed this target in config/target.yml:

        - name: fade
          note: on the shelf
          machine: host
          binding: host
          app_root_file: app/fade.rb
          boards:
          - blink_01
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
    end

    context "with --name that the target already has" do
      let(:argv) { %w[--target blink --name blink] }

      it { expect { run }.to output(/^- name: blink$/).to_stdout }
    end

    context "with --name of another target" do
      let(:argv) { %w[--target blink --name sensor] }

      let(:expected_text) { <<~TEXT.chomp }
        the target name sensor is already used.
        Use a different name for each target.
      TEXT

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with --name that contains an uppercase letter" do
      let(:argv) { %w[--target blink --name Fade] }

      let(:expected_text) { <<~TEXT.chomp }
        the target name "Fade" cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
      TEXT

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with a name that no target has" do
      let(:argv) { %w[--target led --name fade] }

      let(:expected_text) { <<~TEXT.chomp }
        targets not found in config/target.yml: led
        Registered targets: simulator, blink, sensor
      TEXT

      it { expect { run }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with --target twice" do
      let(:argv) { %w[--target simulator --target blink --name fade] }

      it { expect { run }.to raise_error(BareRuby::Error, "specify only one --target NAME") }
    end

    context "without --target" do
      let(:argv) { %w[--name fade] }

      it { expect { run }.to raise_error(BareRuby::Error, "specify the target to edit with --target NAME") }
    end

    context "without --name and --app-root-file" do
      let(:argv) { %w[--target blink] }

      it { expect { run }.to raise_error(BareRuby::Error, "specify --name, --app-root-file, or both") }
    end

    context "with --target that does not have its value" do
      let(:argv) { ["--target"] }

      it { expect { run }.to raise_error(BareRuby::Error, "missing argument: --target") }
    end

    context "with --machine" do
      let(:argv) { %w[--target blink --machine host] }

      it { expect { run }.to raise_error(BareRuby::Error, "invalid option: --machine") }
    end
  end

  describe "config/target.yml after #run" do
    subject { File.read(path) }

    context "with --app-root-file" do
      before { described_class.new(%w[--target blink --app-root-file app/fade.rb]).run }

      it { is_expected.to eq(text.sub("app/blink.rb", "app/fade.rb")) }
    end

    context "with --name" do
      before { described_class.new(%w[--target blink --name fade]).run }

      it { is_expected.to eq(text.sub("name: blink", "name: fade")) }
    end

    context "with --name that the target already has" do
      before { described_class.new(%w[--target blink --name blink]).run }

      it { is_expected.to eq(text) }
    end

    context "with --name of another target" do
      before do
        described_class.new(%w[--target blink --name sensor]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "with --name that contains an uppercase letter" do
      before do
        described_class.new(%w[--target blink --name Fade]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "with a name that no target has" do
      before do
        described_class.new(%w[--target led --name fade]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "with --target twice" do
      before do
        described_class.new(%w[--target simulator --target blink --name fade]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "without --target" do
      before do
        described_class.new(%w[--name fade]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "without --name and --app-root-file" do
      before do
        described_class.new(%w[--target blink]).run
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

    context "with --name" do
      let(:directories) { %w[.bareruby/compile/blink .bareruby/build/blink build/blink] }

      before { described_class.new(%w[--target blink --name fade]).run }

      it { is_expected.to contain_exactly(".bareruby/compile", ".bareruby/build", "build") }
    end

    context "with --app-root-file" do
      let(:directories) { %w[.bareruby/compile/blink .bareruby/build/blink build/blink] }

      before { described_class.new(%w[--target blink --app-root-file app/fade.rb]).run }

      it { is_expected.to contain_exactly(".bareruby/compile", ".bareruby/build", "build") }
    end

    context "with the directories of another target" do
      let(:directories) { %w[.bareruby/compile/sensor .bareruby/build/sensor build/sensor] }

      before { described_class.new(%w[--target blink --name fade]).run }

      it { is_expected.to include(*directories) }
    end

    context "with --name of another target" do
      let(:directories) { %w[.bareruby/compile/blink .bareruby/build/blink build/blink] }

      before do
        described_class.new(%w[--target blink --name sensor]).run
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
        described_class.new(["--target", "", "--name", "blink"]).run
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to include(*directories) }
    end
  end
end
