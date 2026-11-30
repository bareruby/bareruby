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

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    let(:program_header) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            scope
              scope @1
                variables
                  variable_definition name=self type=Object
    TEXT

    let(:prelude_classes) { <<~TEXT.chomp.gsub(/^/, " " * 12) }
      class @1
        constant_path
          variable_read name=BasicObject qualified=false @1
        body
          scope @1
            variables
              variable_definition name=self type=#<Class:BasicObject>
      class @3
        constant_path
          variable_read name=Object qualified=false @3
        body
          scope @3
            variables
              variable_definition name=self type=#<Class:Object>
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

    context "with a call of a method defined at the top level" do
      let(:source) { <<~RUBY }
        #{prelude}def id(x) = x
        a = id(1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
        #{prelude_classes}
                    method_definition #2 name=id kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=x type=Int32
                            variable_definition #4 type=Int32
                          body
                            variable_read qualified=false variable=#3 @5
                    write @6
                      target
                        variable_target qualified=false variable=#1 @6
                      value
                        call name=id safe_navigation=false forwarding=false callee=#2 @6
                          arguments
                            argument parameter=#3 @6
                              value
                                integer value=1 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call on an integer of a method of Integer" do
      let(:source) { <<~RUBY }
        class Integer
          def double = self
        end
        a = 1.double
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    class @1
                      constant_path
                        variable_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=double kind=def forwarding=false return_variable=#4 @2
                              body
                                scope @2
                                  variables
                                    variable_definition #3 name=self type=Int32
                                    variable_definition #4 type=Int32
                                  body
                                    variable_read qualified=false variable=#3 @2
                    write @4
                      target
                        variable_target qualified=false variable=#1 @4
                      value
                        call name=double safe_navigation=false forwarding=false callee=#2 @4
                          receiver
                            integer value=1 @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method that two modules included one after the other define" do
      let(:source) { <<~RUBY }
        module M
          def m = 1
        end
        module N
          def m = 1.5
        end
        class Integer
          include M
          include N
        end
        a = 1.m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Float
                  body
                    module @1
                      constant_path
                        variable_read name=M qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:M>
                          body
                            method_definition name=m kind=def forwarding=false return_variable=#2 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #2
                                  body
                                    integer value=1 @2
                    module @4
                      constant_path
                        variable_read name=N qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:N>
                          body
                            method_definition #3 name=m kind=def forwarding=false return_variable=#4 @5
                              body
                                scope @5
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #4 type=Float
                                  body
                                    float value="1.5" @5
                    class @7
                      constant_path
                        variable_read name=Integer qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:Integer>
                    write @11
                      target
                        variable_target qualified=false variable=#1 @11
                      value
                        call name=m safe_navigation=false forwarding=false callee=#3 @11
                          receiver
                            integer value=1 @11
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method that undef_method removes after an included module defines it" do
      let(:source) { <<~RUBY }
        module M
          def m = 1
        end
        class Integer
          include M
          undef_method :m
        end
        a = 1.m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a
                  body
                    module @1
                      constant_path
                        variable_read name=M qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:M>
                          body
                            method_definition name=m kind=def forwarding=false return_variable=#2 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #2
                                  body
                                    integer value=1 @2
                    class @4
                      constant_path
                        variable_read name=Integer qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition name=m kind=undef_method forwarding=false @6
                    write @8
                      target
                        variable_target qualified=false variable=#1 @8
                      value
                        call name=m safe_navigation=false forwarding=false @8
                          receiver
                            integer value=1 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call whose receiver class is not defined" do
      let(:source) { "missing(b = 1)\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=b type=Int32
                  body
                    call name=missing safe_navigation=false forwarding=false @1
                      arguments
                        argument @1
                          value
                            write @1
                              target
                                variable_target qualified=false variable=#1 @1
                              value
                                integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method that returns a value with return" do
      let(:source) { <<~RUBY }
        #{prelude}def f
          return 1
        end
        a = f
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
        #{prelude_classes}
                    method_definition #2 name=f kind=def forwarding=false return_variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 type=Int32
                          body
                            return target=#2 @6
                              value
                                integer value=1 @6
                    write @8
                      target
                        variable_target qualified=false variable=#1 @8
                      value
                        call name=f safe_navigation=false forwarding=false callee=#2 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method with an empty body" do
      let(:source) { <<~RUBY }
        #{prelude}def g
        end
        a = g
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=nil
                  body
        #{prelude_classes}
                    method_definition #2 name=g kind=def forwarding=false return_variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 type=nil
                    write @7
                      target
                        variable_target qualified=false variable=#1 @7
                      value
                        call name=g safe_navigation=false forwarding=false callee=#2 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
