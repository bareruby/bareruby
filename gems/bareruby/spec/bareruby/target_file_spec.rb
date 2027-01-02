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

    context "without the file" do
      let(:expected_text) { "config/target.yml was not found in #{root}" }

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with an anchor and an alias" do
      before { File.write(path, <<~YAML) }
        targets:
        - name: simulator
          app_root_file: &program app/main.rb
        - name: blink
          app_root_file: *program
      YAML

      let(:expected_text) { <<~TEXT.chomp }
        config/target.yml contains a YAML alias, which bareruby does not read.
        Write the value itself in the place of each alias.
      TEXT

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with a syntax error of YAML" do
      before { File.write(path, "targets: [\n") }

      it { expect { targets }.to raise_error(BareRuby::Error, %r{\Aconfig/target\.yml cannot be read: .* at line 2}) }
    end

    context "with a value that YAML reads as a date" do
      before { File.write(path, "targets:\n- name: 2027-01-02\n") }

      let(:expected_text) { "config/target.yml cannot be read: Tried to load unspecified class: Date" }

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with a name that contains a path after a name that targets can have" do
      before { File.write(path, "targets:\n- name: blink\n- name: ../app\n") }

      let(:expected_text) { <<~TEXT.chomp }
        the target name "../app" in config/target.yml cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
        Fix the name in config/target.yml.
      TEXT

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with an empty name" do
      before { File.write(path, "targets:\n- name: \"\"\n") }

      let(:expected_text) { <<~TEXT.chomp }
        the target name "" in config/target.yml cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
        Fix the name in config/target.yml.
      TEXT

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with a name that contains an uppercase letter" do
      before { File.write(path, "targets:\n- name: Blink\n") }

      let(:expected_text) { <<~TEXT.chomp }
        the target name "Blink" in config/target.yml cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
        Fix the name in config/target.yml.
      TEXT

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with a name that YAML reads as a number" do
      before { File.write(path, "targets:\n- name: 2027\n") }

      let(:expected_text) { <<~TEXT.chomp }
        the target name 2027 in config/target.yml cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
        Fix the name in config/target.yml.
      TEXT

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with a target that does not have a name" do
      before { File.write(path, "targets:\n- machine: host\n") }

      let(:expected_text) { <<~TEXT.chomp }
        the target name nil in config/target.yml cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
        Fix the name in config/target.yml.
      TEXT

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with two targets of the same name" do
      before { File.write(path, "targets:\n- name: simulator\n- name: blink\n- name: simulator\n") }

      let(:expected_text) { <<~TEXT.chomp }
        the target name simulator is used by more than one target in config/target.yml.
        Use a different name for each target, and fix the names in config/target.yml.
      TEXT

      it { expect { targets }.to raise_error(BareRuby::Error, expected_text) }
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

  describe "#write" do
    subject(:write) { target_file.write(targets) }

    before { File.write(path, "---\ntargets: []\n") }

    context "with a name of lowercase letters, digits, underscores, and hyphens" do
      let(:targets) { [{ "name" => "2nd_board-a" }] }

      it { expect { write }.not_to raise_error }
    end

    context "with a name that contains an uppercase letter" do
      let(:targets) { [{ "name" => "simulator" }, { "name" => "Blink" }] }

      let(:expected_text) { <<~TEXT.chomp }
        the target name "Blink" cannot be used.
        Use lowercase letters, digits, _, and - in the name, and start it with a lowercase letter or a digit.
      TEXT

      it { expect { write }.to raise_error(BareRuby::Error, expected_text) }
    end

    context "with a name that starts with a hyphen" do
      let(:targets) { [{ "name" => "-blink" }] }

      it { expect { write }.to raise_error(BareRuby::Error, /\Athe target name "-blink" cannot be used\.$/) }
    end

    context "with a name that contains a letter outside ASCII" do
      let(:targets) { [{ "name" => "blinké" }] }

      it { expect { write }.to raise_error(BareRuby::Error, /\Athe target name "blinké" cannot be used\.$/) }
    end

    context "with a name that ends with a newline" do
      let(:targets) { [{ "name" => "blink\n" }] }

      it { expect { write }.to raise_error(BareRuby::Error, /\Athe target name "blink\\n" cannot be used\.$/) }
    end

    context "with an empty name" do
      let(:targets) { [{ "name" => "" }] }

      it { expect { write }.to raise_error(BareRuby::Error, /\Athe target name "" cannot be used\.$/) }
    end

    context "with a name that YAML reads as a number" do
      let(:targets) { [{ "name" => 2027 }] }

      it { expect { write }.to raise_error(BareRuby::Error, /\Athe target name 2027 cannot be used\.$/) }
    end

    context "with a target that does not have a name" do
      let(:targets) { [{ "machine" => "host" }] }

      it { expect { write }.to raise_error(BareRuby::Error, /\Athe target name nil cannot be used\.$/) }
    end

    context "with two targets of the same name" do
      let(:targets) { [{ "name" => "simulator" }, { "name" => "blink" }, { "name" => "simulator" }] }

      let(:expected_text) { <<~TEXT.chomp }
        the target name simulator is already used.
        Use a different name for each target.
      TEXT

      it { expect { write }.to raise_error(BareRuby::Error, expected_text) }
    end
  end

  describe "config/target.yml after #write raises BareRuby::Error" do
    subject { File.read(path) }

    let(:text) { "# The targets of the workshop\ntargets: []\n" }

    before { File.write(path, text) }

    context "with a name that contains an uppercase letter" do
      before do
        target_file.write([{ "name" => "Blink" }])
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end

    context "with two targets of the same name" do
      before do
        target_file.write([{ "name" => "blink" }, { "name" => "blink" }])
      rescue BareRuby::Error
        nil
      end

      it { is_expected.to eq(text) }
    end
  end
end
