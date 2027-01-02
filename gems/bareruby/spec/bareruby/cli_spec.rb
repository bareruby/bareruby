# frozen_string_literal: true

RSpec.describe BareRuby::CLI do
  describe "#run" do
    subject(:run) { described_class.new(argv).run }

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
  end
end
