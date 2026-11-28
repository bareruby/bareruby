# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST do
  describe "#run" do
    subject { described_class.new(bareruby_ast).run.result.inspect_text }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:bareruby_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }

    let(:source_header) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            statements
    TEXT

    context "with an if without syntax sugar" do
      let(:source) { <<~RUBY }
        if A
          1
        else
          2
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                if @1
                  predicate
                    constant_read name=A lexical_scope=0 @1
                  statements
                    integer value=1 @2
                  subsequent
                    integer value=2 @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
