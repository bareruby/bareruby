# frozen_string_literal: true

require "bareruby/command/target/list"
require "tmpdir"

RSpec.describe BareRuby::CLI do
  describe "#run" do
    subject(:run) { described_class.new(argv).run }

    let(:usage) { <<~TEXT }
      Usage: bareruby COMMAND

      Commands:
        new NAME         Create a project with a sample program that blinks an LED
        target add       Register a target: a machine, a binding, and a program to run on them
        target list      List the machines and the bindings that you can choose
        target edit      Change the name or the program of a target
        target remove    Remove a target from config/target.yml
        build            Build the program of each target from its compiled files

      Options:
        -h, --help       Show this message
        -v, --version    Show the version
    TEXT

    before do
      $stdout = StringIO.new
      $stderr = StringIO.new
    end

    after do
      $stdout = STDOUT
      $stderr = STDERR
    end

    context "with --version" do
      let(:argv) { ["--version"] }

      it { expect { run }.to output("bareruby #{BareRuby::VERSION}\n").to_stdout }
      it { is_expected.to eq(0) }
    end

    context "with -v" do
      let(:argv) { ["-v"] }

      it { expect { run }.to output("bareruby #{BareRuby::VERSION}\n").to_stdout }
      it { is_expected.to eq(0) }
    end

    context "with --help" do
      let(:argv) { ["--help"] }

      it { expect { run }.to output(usage).to_stdout }
      it { is_expected.to eq(0) }
    end

    context "with -h" do
      let(:argv) { ["-h"] }

      it { expect { run }.to output(usage).to_stdout }
      it { is_expected.to eq(0) }
    end

    context "without arguments" do
      let(:argv) { [] }

      it { expect { run }.to output(usage).to_stdout }
      it { is_expected.to eq(0) }
    end

    context "with new and a name" do
      around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

      let(:argv) { %w[new blink] }

      it { expect { run }.to output(/^Next steps:$/).to_stdout }
      it { is_expected.to eq(0) }
    end

    context "with target add and a missing option" do
      let(:argv) { %w[target add --name simulator --machine host] }

      it { expect { run }.to output("bareruby: specify the missing options: --app-root-file\n").to_stderr }
      it { is_expected.to eq(1) }
    end

    context "with target list" do
      let(:argv) { %w[target list] }

      let(:expected_text) { <<~TEXT }
        MACHINE  BINDING
        host     host
      TEXT

      it { expect { run }.to output(expected_text).to_stdout }
      it { is_expected.to eq(0) }
    end

    context "with target edit and a missing option" do
      let(:argv) { %w[target edit] }

      it { expect { run }.to output("bareruby: specify the target to edit with --target NAME\n").to_stderr }
      it { is_expected.to eq(1) }
    end

    context "with target remove and a missing option" do
      let(:argv) { %w[target remove] }

      it { expect { run }.to output("bareruby: specify the target to remove with --target NAME\n").to_stderr }
      it { is_expected.to eq(1) }
    end

    context "when the command raises BareRuby::Error" do
      let(:argv) { %w[target list] }

      before { allow(BareRuby::Command::Target::List).to receive(:new).and_raise(BareRuby::Error, "the reason") }

      it { expect { run }.to output("bareruby: the reason\n").to_stderr }
      it { is_expected.to eq(1) }
    end

    context "when Ctrl+C interrupts the command" do
      let(:argv) { %w[target list] }

      before { allow(BareRuby::Command::Target::List).to receive(:new).and_raise(Interrupt) }

      it { expect { run }.to output("\n").to_stderr }
      it { is_expected.to eq(130) }
    end

    context "with target and a command that does not exist" do
      let(:argv) { %w[target unknown] }

      it { expect { run }.to output(usage).to_stderr }
      it { is_expected.to eq(1) }
    end

    context "with a command that does not exist" do
      let(:argv) { ["unknown"] }

      it { expect { run }.to output(usage).to_stderr }
      it { is_expected.to eq(1) }
    end
  end
end
