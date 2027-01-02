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
end
