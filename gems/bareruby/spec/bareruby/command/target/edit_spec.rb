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
  end
end
