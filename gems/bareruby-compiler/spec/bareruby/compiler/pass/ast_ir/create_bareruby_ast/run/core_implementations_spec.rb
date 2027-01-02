# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST do
  include BrastTree

  describe "#run" do
    subject(:paths) { children(tree, :programs).map { it[:fields].fetch(:path) } }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { %w[main.rb kernel.rb board.rb].each { File.write(it, "1\n") } }

    let(:inputs) { compile_context("main.rb", core_implementations:) }
    let(:tree) { described_class.new(inputs).run.result.to_tree }

    context "without core implementations" do
      let(:core_implementations) { [] }

      it { is_expected.to eq(%w[main.rb]) }
    end

    context "with two core implementations" do
      let(:core_implementations) { %w[kernel.rb board.rb] }

      it { is_expected.to eq(%w[kernel.rb board.rb main.rb]) }
    end
  end
end
