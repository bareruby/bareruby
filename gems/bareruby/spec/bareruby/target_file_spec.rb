# frozen_string_literal: true

require "bareruby/target_file"
require "fileutils"
require "tmpdir"

RSpec.describe BareRuby::TargetFile do
  let(:target_file) { described_class.new(root) }
  let(:root) { Dir.mktmpdir }
  let(:path) { File.join(root, "config/target.yml") }

  before { FileUtils.mkdir_p(File.dirname(path)) }

  after { FileUtils.remove_entry(root) }

  describe "#read" do
    subject(:targets) { target_file.read }

    context "with the file that the new command creates" do
      before { File.write(path, <<~YAML) }
        ---
        targets: []
      YAML

      it { is_expected.to be_empty }
    end

    context "with two targets" do
      before { File.write(path, <<~YAML) }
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
          boards:
          - blink_01
      YAML

      let(:simulator) { { "name" => "simulator", "machine" => "host", "binding" => "host" } }
      let(:simulator_program) { { "app_root_file" => "app/main.rb", "boards" => [] } }
      let(:blink) { { "name" => "blink", "machine" => "example-board", "binding" => "example-first_sdk" } }
      let(:blink_program) { { "app_root_file" => "app/blink.rb", "boards" => ["blink_01"] } }

      it { is_expected.to match([simulator.merge(simulator_program), blink.merge(blink_program)]) }
    end
  end

  describe "config/target.yml after #write with the targets that #read returns" do
    subject { File.read(path) }

    context "with keys that a user added" do
      let(:expected_text) { <<~YAML }
        ---
        owner: workshop
        targets:
        - name: simulator
          note: for tests
          machine: host
          binding: host
          app_root_file: app/main.rb
          boards: []
        - name: blink
          machine: example-board
          binding: example-first_sdk
          app_root_file: app/blink.rb
          boards:
          - blink_02
          - blink_01
        revision: 3
      YAML

      before do
        File.write(path, expected_text)
        target_file.write(target_file.read)
      end

      it { is_expected.to eq(expected_text) }
    end

    context "with comments and blank lines" do
      let(:text) { <<~YAML }
        # The targets of the workshop
        targets:

          - name: simulator # no board
            machine: host
      YAML

      before do
        File.write(path, text)
        target_file.write(target_file.read)
      end

      let(:expected_text) { <<~YAML }
        ---
        targets:
        - name: simulator
          machine: host
      YAML

      it { is_expected.to eq(expected_text) }
    end

    context "with the flow style and quotation marks" do
      let(:text) { <<~YAML }
        targets:
          - {name: "blink", boards: [blink_01, 'blink_02']}
          - {name: simulator, boards: []}
      YAML

      before do
        File.write(path, text)
        target_file.write(target_file.read)
      end

      let(:expected_text) { <<~YAML }
        ---
        targets:
        - name: blink
          boards:
          - blink_01
          - blink_02
        - name: simulator
          boards: []
      YAML

      it { is_expected.to eq(expected_text) }
    end
  end

  describe "config/target.yml after #write with other targets" do
    subject { File.read(path) }

    context "with the file that the new command creates" do
      let(:targets) { [{ "name" => "simulator", "boards" => [] }, { "name" => "blink", "boards" => ["blink_01"] }] }

      before do
        File.write(path, "---\ntargets: []\n")
        target_file.write(targets)
      end

      let(:expected_text) { <<~YAML }
        ---
        targets:
        - name: simulator
          boards: []
        - name: blink
          boards:
          - blink_01
      YAML

      it { is_expected.to eq(expected_text) }
    end
  end
end
