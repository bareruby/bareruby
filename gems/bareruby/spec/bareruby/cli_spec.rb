# frozen_string_literal: true

RSpec.describe BareRuby::CLI do
  describe "#run" do
    subject(:run) { described_class.new(argv).run }

    let(:usage) { <<~TEXT }
      Usage: bareruby COMMAND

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

    context "with a command that does not exist" do
      let(:argv) { ["unknown"] }

      it { expect { run }.to output(usage).to_stderr }
      it { is_expected.to eq(1) }
    end
  end
end
