# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  describe "#infer" do
    subject { bareruby_ast.inspect_text }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:program_header) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            scope
              scope @1
                variables
                  variable_definition name=self type=Object
    TEXT

    context "with an integer literal of the largest 32-bit value" do
      let(:source) { "a = 2_147_483_647\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        integer value=2147483647 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an integer literal of the smallest 32-bit value" do
      let(:source) { "a = -2_147_483_648\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        integer value=-2147483648 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an integer literal beyond 32 bits" do
      let(:source) { "a = 2_147_483_648\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int64
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        integer value=2147483648 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a float literal" do
      let(:source) { "a = 1.5\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Float
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        float value="1.5" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with true" do
      let(:source) { "a = true\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Bool
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        true @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with false" do
      let(:source) { "a = false\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Bool
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with nil" do
      let(:source) { "a = nil\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=nil
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        nil @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a local variable read into another local variable" do
      let(:source) { <<~RUBY }
        a = 1
        b = a
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                    variable_definition #2 name=b type=Int32
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        integer value=1 @1
                    write @2
                      target
                        variable_target qualified=false variable=#2 @2
                      value
                        variable_read qualified=false variable=#1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a value of a node of a later work" do
      let(:source) { "a = :s\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a
                  body
                    write @1
                      target
                        variable_target qualified=false variable=#1 @1
                      value
                        symbol value=s @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an assignment in the body of an if" do
      let(:source) { <<~RUBY }
        if true
          b = 1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=b
                  body
                    if @1
                      predicate
                        true @1
                      statements
                        write @2
                          target
                            variable_target qualified=false variable=#1 @2
                          value
                            integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an assignment in the body of a class" do
      let(:source) { <<~RUBY }
        class A
          x = 1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
                    class @1
                      constant_path
                        variable_read name=A qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:A>
                            variable_definition #1 name=x type=Int32
                          body
                            write @2
                              target
                                variable_target qualified=false variable=#1 @2
                              value
                                integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with native method definitions whose types are Int, Byte, Int? and Byte?" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :f, function: :f_int, returns: Int, parameters: { self: Int, value: Byte }
          Primitive.native_def :g, function: :g_opt, returns: Int?, parameters: { value: Byte? }
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
                    class @1
                      constant_path
                        variable_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition name=f kind=native_def function=f_int forwarding=false return_variable=#2 @2
                              positional_parameters
                                parameter variable=#1 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #1 name=value type=UInt8
                                    variable_definition #2 type=Int32
                            method_definition name=g kind=native_def function=g_opt forwarding=false return_variable=#4 @3
                              positional_parameters
                                parameter variable=#3 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #3 name=value type=UInt8?
                                    variable_definition #4 type=Int32?
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
