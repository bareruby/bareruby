# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes do
  describe "#run" do
    subject { described_class.new(bareruby_ast).run.result.inspect_text }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    let(:source_header) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            scope
              scope @1
                variables
                  variable_definition name=self
                body
                  class @1
                    constant_path
                      variable_read name=BasicObject qualified=false @1
                    body
                      scope @1
                        variables
                          variable_definition name=self
                  class @3
                    constant_path
                      variable_read name=Object qualified=false @3
                    body
                      scope @3
                        variables
                          variable_definition name=self
    TEXT

    context "with the definitions of BasicObject and Object" do
      let(:source) { prelude }

      let(:expected_text) { "#{source_header}\n" }

      it { is_expected.to eq(expected_text) }
    end

    context "with a class with a superclass, an include and an extend in its body" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
        end
        class A < Object
          include M
          extend M
          C
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    module @6
                      constant_path
                        variable_read name=M qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self
                    class @8
                      constant_path
                        variable_read name=A qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self
                          body
                            variable_read name=C qualified=false @11
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with undef_method of two names" do
      let(:source) { <<~RUBY }
        #{prelude}
        undef_method :a, :b
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=a kind=undef_method forwarding=false @6
                    method_definition name=b kind=undef_method forwarding=false @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
