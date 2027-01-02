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
  end
end
