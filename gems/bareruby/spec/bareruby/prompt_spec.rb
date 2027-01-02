# frozen_string_literal: true

require "bareruby/prompt"
require "support/pseudo_terminal"

RSpec.describe BareRuby::Prompt do
  let(:lib_directory) { File.expand_path("../../lib", __dir__) }
  let(:command) { [RbConfig.ruby, "-I", lib_directory, "-r", "bareruby", "-r", "bareruby/prompt", "-e", script] }

  describe "#terminal?" do
    subject { PseudoTerminal.capture2e(*command, **options).first }

    let(:script) { "$stderr.print BareRuby::Prompt.new.terminal?" }

    context "with a terminal" do
      let(:options) { {} }

      it { is_expected.to eq("true") }
    end

    context "with a standard input that is not a terminal" do
      let(:options) { { in: File::NULL } }

      it { is_expected.to eq("false") }
    end

    context "with a standard output that is not a terminal" do
      let(:options) { { out: File::NULL } }

      it { is_expected.to eq("false") }
    end
  end
end
