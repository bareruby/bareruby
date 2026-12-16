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
                  variable_definition name=self type=Object
                body
                  class @1
                    constant_path
                      constant_read name=BasicObject qualified=false @1
                    body
                      scope @1
                        variables
                          variable_definition name=self type=#<Class:BasicObject>
                  class @3
                    constant_path
                      constant_read name=Object qualified=false @3
                    body
                      scope @3
                        variables
                          variable_definition name=self type=#<Class:Object>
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
                        constant_read name=M qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:M>
                    class @8
                      constant_path
                        constant_read name=A qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:A>
                          body
                            constant_read name=C qualified=false owners=[] @11
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a class in the body of a module" do
      let(:source) { <<~RUBY }
        #{prelude}
        module M
          class C
          end
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    module @6
                      constant_path
                        constant_read name=M qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:M>
                          body
                            class @7
                              constant_path
                                constant_read name=C qualified=false @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:M::C>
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

    context "with calls of a method on a 32-bit and then on a 64-bit integer argument" do
      let(:source) { <<~RUBY }
        #{prelude}
        def id(x) = x
        a = id(1)
        b = id(3_000_000_000)
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                    variable_definition #1 name=a type=Int64
                    variable_definition #2 name=b type=Int64
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                    class @3
                      constant_path
                        constant_read name=Object qualified=false @3
                      body
                        scope @3
                          variables
                            variable_definition name=self type=#<Class:Object>
                    method_definition #3 name=id kind=def forwarding=false return_variable=#5 @6
                      positional_parameters
                        parameter variable=#4 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 name=x type=Int64
                            variable_definition #5 type=Int64
                          body
                            local_variable_read variable=#4 type=Int64 @6
                    write @7
                      target
                        local_variable_target variable=#1 @7
                      value
                        call name=id safe_navigation=false forwarding=false attribute_write=false callee=#3 @7
                          arguments
                            argument parameter=#4 @7
                              value
                                integer value=1 @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        call name=id safe_navigation=false forwarding=false attribute_write=false callee=#3 @8
                          arguments
                            argument parameter=#4 @8
                              value
                                integer value=3000000000 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a method on an integer, a float and a boolean argument" do
      let(:source) { <<~RUBY }
        #{prelude}
        def id(x) = x
        a = id(1)
        b = id(1.0)
        c = id(true)
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                    variable_definition #1 name=a type=Int32
                    variable_definition #2 name=b type=Float
                    variable_definition #3 name=c type=Bool
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                    class @3
                      constant_path
                        constant_read name=Object qualified=false @3
                      body
                        scope @3
                          variables
                            variable_definition name=self type=#<Class:Object>
                    method_definition #4 name=id kind=def forwarding=false return_variable=#6 @6
                      positional_parameters
                        parameter variable=#5 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 name=x type=Int32
                            variable_definition #6 type=Int32
                          body
                            local_variable_read variable=#5 type=Int32 @6
                    method_definition #7 name=id kind=def forwarding=false return_variable=#9 @6
                      positional_parameters
                        parameter variable=#8 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #8 name=x type=Float
                            variable_definition #9 type=Float
                          body
                            local_variable_read variable=#8 type=Float @6
                    method_definition #10 name=id kind=def forwarding=false return_variable=#12 @6
                      positional_parameters
                        parameter variable=#11 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #11 name=x type=Bool
                            variable_definition #12 type=Bool
                          body
                            local_variable_read variable=#11 type=Bool @6
                    write @7
                      target
                        local_variable_target variable=#1 @7
                      value
                        call name=id safe_navigation=false forwarding=false attribute_write=false callee=#4 @7
                          arguments
                            argument parameter=#5 @7
                              value
                                integer value=1 @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        call name=id safe_navigation=false forwarding=false attribute_write=false callee=#7 @8
                          arguments
                            argument parameter=#8 @8
                              value
                                float value="1.0" @8
                    write @9
                      target
                        local_variable_target variable=#3 @9
                      value
                        call name=id safe_navigation=false forwarding=false attribute_write=false callee=#10 @9
                          arguments
                            argument parameter=#11 @9
                              value
                                true @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a method on an unsigned and then on a signed integer argument" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Integer
          Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
        end
        def id(x) = x
        id(1.byte)
        id(1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class @6
                      constant_path
                        constant_read name=Integer qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #1 name=byte kind=native_def function=byte forwarding=false return_variable=#2 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self
                                    variable_definition #2 type=UInt8
                    method_definition #3 name=id kind=def forwarding=false return_variable=#5 @9
                      positional_parameters
                        parameter variable=#4 @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 name=x type=UInt8
                            variable_definition #5 type=UInt8
                          body
                            local_variable_read variable=#4 type=UInt8 @9
                    method_definition #6 name=id kind=def forwarding=false return_variable=#8 @9
                      positional_parameters
                        parameter variable=#7 @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=Object
                            variable_definition #7 name=x type=Int32
                            variable_definition #8 type=Int32
                          body
                            local_variable_read variable=#7 type=Int32 @9
                    call name=id safe_navigation=false forwarding=false attribute_write=false callee=#3 @10
                      arguments
                        argument parameter=#4 @10
                          value
                            call name=byte safe_navigation=false forwarding=false attribute_write=false callee=#1 @10
                              receiver
                                integer value=1 @10
                    call name=id safe_navigation=false forwarding=false attribute_write=false callee=#6 @11
                      arguments
                        argument parameter=#7 @11
                          value
                            integer value=1 @11
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls on an integer and a float argument of a method that returns with return" do
      let(:source) { <<~RUBY }
        #{prelude}
        def id(x)
          return x
        end
        id(1)
        id(1.0)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition #1 name=id kind=def forwarding=false return_variable=#3 @6
                      positional_parameters
                        parameter variable=#2 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #2 name=x type=Int32
                            variable_definition #3 type=Int32
                          body
                            return target=#1 @7
                              value
                                local_variable_read variable=#2 type=Int32 @7
                    method_definition #4 name=id kind=def forwarding=false return_variable=#6 @6
                      positional_parameters
                        parameter variable=#5 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 name=x type=Float
                            variable_definition #6 type=Float
                          body
                            return target=#4 @7
                              value
                                local_variable_read variable=#5 type=Float @7
                    call name=id safe_navigation=false forwarding=false attribute_write=false callee=#1 @9
                      arguments
                        argument parameter=#2 @9
                          value
                            integer value=1 @9
                    call name=id safe_navigation=false forwarding=false attribute_write=false callee=#4 @10
                      arguments
                        argument parameter=#5 @10
                          value
                            float value="1.0" @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a method from the top level and from the body of a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Module < Object
        end
        class Class < Module
        end
        def me = self
        me
        class A
          me
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class @6
                      constant_path
                        constant_read name=Module qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Module>
                    class @8
                      constant_path
                        constant_read name=Class qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Class>
                    method_definition #1 name=me kind=def forwarding=false return_variable=#3 @10
                      body
                        scope @10
                          variables
                            variable_definition #2 name=self type=Object
                            variable_definition #3 type=Object
                          body
                            local_variable_read variable=#2 type=Object @10
                    method_definition #4 name=me kind=def forwarding=false return_variable=#6 @10
                      body
                        scope @10
                          variables
                            variable_definition #5 name=self type=#<Class:A>
                            variable_definition #6 type=#<Class:A>
                          body
                            local_variable_read variable=#5 type=#<Class:A> @10
                    call name=me safe_navigation=false forwarding=false attribute_write=false callee=#1 @11
                    class @12
                      constant_path
                        constant_read name=A qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:A>
                          body
                            call name=me safe_navigation=false forwarding=false attribute_write=false callee=#4 @13
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call in the first body of a class of a singleton method that a later body of the class defines" do
      let(:source) { <<~RUBY }
        #{prelude}
        class A
          tag
        end
        class ::A
          def self.tag = 1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class @6
                      constant_path
                        constant_read name=A qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:A>
                          body
                            call name=tag safe_navigation=false forwarding=false attribute_write=false callee=#2 @7
                    class @9
                      constant_path
                        constant_read name=A qualified=true @9
                      body
                        scope @9
                          variables
                            variable_definition #1 name=self type=#<Class:A>
                          body
                            method_definition #2 name=tag kind=def forwarding=false return_variable=#3 @10
                              receiver
                                local_variable_read variable=#1 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=#<Class:A>
                                    variable_definition #3 type=Int32
                                  body
                                    integer value=1 @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call in the singleton class body of a class of a method of Class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Module < Object
        end
        class Class < Module
        end
        class Class
          def mark(x) = x
        end
        class A
          class << self
            def mark(x) = false
            result = mark(7)
          end
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class @6
                      constant_path
                        constant_read name=Module qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Module>
                    class @8
                      constant_path
                        constant_read name=Class qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Class>
                    class @10
                      constant_path
                        constant_read name=Class qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:Class>
                          body
                            method_definition #1 name=mark kind=def forwarding=false return_variable=#3 @11
                              positional_parameters
                                parameter variable=#2 @11
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=#<Class:#<Class:A>>
                                    variable_definition #2 name=x type=Int32
                                    variable_definition #3 type=Int32
                                  body
                                    local_variable_read variable=#2 type=Int32 @11
                    class @13
                      constant_path
                        constant_read name=A qualified=false @13
                      body
                        scope @13
                          variables
                            variable_definition #4 name=self type=#<Class:A>
                          body
                            singleton_class @14
                              expression
                                local_variable_read variable=#4 @14
                              body
                                scope @14
                                  variables
                                    variable_definition name=self type=#<Class:#<Class:A>>
                                    variable_definition #5 name=result type=Int32
                                  body
                                    method_definition name=mark kind=def forwarding=false return_variable=#7 @15
                                      positional_parameters
                                        parameter variable=#6 @15
                                      body
                                        scope @15
                                          variables
                                            variable_definition name=self
                                            variable_definition #6 name=x
                                            variable_definition #7
                                          body
                                            false @15
                                    write @16
                                      target
                                        local_variable_target variable=#5 @16
                                      value
                                        call name=mark safe_navigation=false forwarding=false attribute_write=false callee=#1 @16
                                          arguments
                                            argument parameter=#2 @16
                                              value
                                                integer value=7 @16
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls in the singleton class bodies of a module and of a class with a superclass" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Module < Object
        end
        class Class < Module
        end
        class Module
          def self.tag = 1
        end
        class Class
          def self.tag = 1.5
        end
        module M
        end
        class Parent
        end
        class Child < Parent
        end
        class << M
          tag
        end
        class << Child
          tag
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class @6
                      constant_path
                        constant_read name=Module qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Module>
                    class @8
                      constant_path
                        constant_read name=Class qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Class>
                    class @10
                      constant_path
                        constant_read name=Module qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition #1 name=self type=#<Class:Module>
                          body
                            method_definition #2 name=tag kind=def forwarding=false return_variable=#3 @11
                              receiver
                                local_variable_read variable=#1 @11
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=#<Class:#<Class:M>>
                                    variable_definition #3 type=Int32
                                  body
                                    integer value=1 @11
                    class @13
                      constant_path
                        constant_read name=Class qualified=false @13
                      body
                        scope @13
                          variables
                            variable_definition #4 name=self type=#<Class:Class>
                          body
                            method_definition #5 name=tag kind=def forwarding=false return_variable=#6 @14
                              receiver
                                local_variable_read variable=#4 @14
                              body
                                scope @14
                                  variables
                                    variable_definition name=self type=#<Class:#<Class:Child>>
                                    variable_definition #6 type=Float
                                  body
                                    float value="1.5" @14
                    module @16
                      constant_path
                        constant_read name=M qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=#<Class:M>
                    class @18
                      constant_path
                        constant_read name=Parent qualified=false @18
                      body
                        scope @18
                          variables
                            variable_definition name=self type=#<Class:Parent>
                    class @20
                      constant_path
                        constant_read name=Child qualified=false @20
                      body
                        scope @20
                          variables
                            variable_definition name=self type=#<Class:Child>
                    singleton_class @22
                      expression
                        constant_read name=M qualified=false @22
                      body
                        scope @22
                          variables
                            variable_definition name=self type=#<Class:#<Class:M>>
                          body
                            call name=tag safe_navigation=false forwarding=false attribute_write=false callee=#2 @23
                    singleton_class @25
                      expression
                        constant_read name=Child qualified=false @25
                      body
                        scope @25
                          variables
                            variable_definition name=self type=#<Class:#<Class:Child>>
                          body
                            call name=tag safe_navigation=false forwarding=false attribute_write=false callee=#5 @26
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a method that omit, pass and pass nil to a parameter with a default value" do
      let(:source) { <<~RUBY }
        #{prelude}
        def h(x, y = x) = y
        a = h(1)
        b = h(1, 2.0)
        c = h(1, nil)
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                    variable_definition #1 name=a type=Int32
                    variable_definition #2 name=b type=Float
                    variable_definition #3 name=c type=nil
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                    class @3
                      constant_path
                        constant_read name=Object qualified=false @3
                      body
                        scope @3
                          variables
                            variable_definition name=self type=#<Class:Object>
                    method_definition #4 name=h kind=def forwarding=false return_variable=#7 @6
                      positional_parameters
                        parameter variable=#5 @6
                        parameter variable=#6 @6
                          value
                            local_variable_read variable=#5 type=Int32 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 name=x type=Int32
                            variable_definition #6 name=y type=Int32
                            variable_definition #7 type=Int32
                          body
                            local_variable_read variable=#6 type=Int32 @6
                    method_definition #8 name=h kind=def forwarding=false return_variable=#11 @6
                      positional_parameters
                        parameter variable=#9 @6
                        parameter variable=#10 @6
                          value
                            local_variable_read variable=#9 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #9 name=x type=Int32
                            variable_definition #10 name=y type=Float
                            variable_definition #11 type=Float
                          body
                            local_variable_read variable=#10 type=Float @6
                    method_definition #12 name=h kind=def forwarding=false return_variable=#15 @6
                      positional_parameters
                        parameter variable=#13 @6
                        parameter variable=#14 @6
                          value
                            local_variable_read variable=#13 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #13 name=x type=Int32
                            variable_definition #14 name=y type=nil
                            variable_definition #15 type=nil
                          body
                            local_variable_read variable=#14 type=nil @6
                    write @7
                      target
                        local_variable_target variable=#1 @7
                      value
                        call name=h safe_navigation=false forwarding=false attribute_write=false callee=#4 @7
                          arguments
                            argument parameter=#5 @7
                              value
                                integer value=1 @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        call name=h safe_navigation=false forwarding=false attribute_write=false callee=#8 @8
                          arguments
                            argument parameter=#9 @8
                              value
                                integer value=1 @8
                            argument parameter=#10 @8
                              value
                                float value="2.0" @8
                    write @9
                      target
                        local_variable_target variable=#3 @9
                      value
                        call name=h safe_navigation=false forwarding=false attribute_write=false callee=#12 @9
                          arguments
                            argument parameter=#13 @9
                              value
                                integer value=1 @9
                            argument parameter=#14 @9
                              value
                                nil @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a method with keyword parameters that pass the keywords in two orders and omit one" do
      let(:source) { <<~RUBY }
        #{prelude}
        def k(a:, b: a) = b
        x = k(b: 2.0, a: 1)
        y = k(a: 1, b: 3.0)
        z = k(a: 1)
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                    variable_definition #1 name=x type=Float
                    variable_definition #2 name=y type=Float
                    variable_definition #3 name=z type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                    class @3
                      constant_path
                        constant_read name=Object qualified=false @3
                      body
                        scope @3
                          variables
                            variable_definition name=self type=#<Class:Object>
                    method_definition #4 name=k kind=def forwarding=false return_variable=#7 @6
                      keyword_parameters
                        parameter variable=#5 @6
                        parameter variable=#6 @6
                          value
                            local_variable_read variable=#5 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 name=a type=Int32
                            variable_definition #6 name=b type=Float
                            variable_definition #7 type=Float
                          body
                            local_variable_read variable=#6 type=Float @6
                    method_definition #8 name=k kind=def forwarding=false return_variable=#11 @6
                      keyword_parameters
                        parameter variable=#9 @6
                        parameter variable=#10 @6
                          value
                            local_variable_read variable=#9 type=Int32 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #9 name=a type=Int32
                            variable_definition #10 name=b type=Int32
                            variable_definition #11 type=Int32
                          body
                            local_variable_read variable=#10 type=Int32 @6
                    write @7
                      target
                        local_variable_target variable=#1 @7
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#4 @7
                          arguments
                            argument name=b parameter=#6 @7
                              value
                                float value="2.0" @7
                            argument name=a parameter=#5 @7
                              value
                                integer value=1 @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#4 @8
                          arguments
                            argument name=a parameter=#5 @8
                              value
                                integer value=1 @8
                            argument name=b parameter=#6 @8
                              value
                                float value="3.0" @8
                    write @9
                      target
                        local_variable_target variable=#3 @9
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#8 @9
                          arguments
                            argument name=a parameter=#9 @9
                              value
                                integer value=1 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method that forwards a positional and a keyword argument with ... after a parameter" do
      let(:source) { <<~RUBY }
        #{prelude}
        def g(a, b, k:) = b
        def f(a, ...) = g(a, ...)
        x = f(1, 2.0, k: true)
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                    variable_definition #1 name=x type=Float
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                    class @3
                      constant_path
                        constant_read name=Object qualified=false @3
                      body
                        scope @3
                          variables
                            variable_definition name=self type=#<Class:Object>
                    method_definition #2 name=g kind=def forwarding=false return_variable=#6 @6
                      positional_parameters
                        parameter variable=#3 @6
                        parameter variable=#4 @6
                      keyword_parameters
                        parameter variable=#5 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=a type=Int32
                            variable_definition #4 name=b type=Float
                            variable_definition #5 name=k type=Bool
                            variable_definition #6 type=Float
                          body
                            local_variable_read variable=#4 type=Float @6
                    method_definition #7 name=f kind=def forwarding=true return_variable=#9 @7
                      positional_parameters
                        parameter variable=#8 @7
                        parameter variable=#10
                      keyword_parameters
                        parameter variable=#11
                      body
                        scope @7
                          variables
                            variable_definition name=self type=Object
                            variable_definition #8 name=a type=Int32
                            variable_definition #9 type=Float
                            variable_definition #10 type=Float
                            variable_definition #11 name=k type=Bool
                          body
                            call name=g safe_navigation=false forwarding=true attribute_write=false callee=#2 @7
                              arguments
                                argument parameter=#3 @7
                                  value
                                    local_variable_read variable=#8 type=Int32 @7
                                argument parameter=#4 @7
                                  value
                                    local_variable_read variable=#10 type=Float @7
                                argument name=k parameter=#5 @7
                                  value
                                    local_variable_read variable=#11 type=Bool @7
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#7 @8
                          arguments
                            argument parameter=#8 @8
                              value
                                integer value=1 @8
                            argument parameter=#10 @8
                              value
                                float value="2.0" @8
                            argument name=k parameter=#11 @8
                              value
                                true @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls on an integer and a float argument of a method that forwards its arguments with ..." do
      let(:source) { <<~RUBY }
        #{prelude}
        def id(x) = x
        def fw(...) = id(...)
        a = fw(1)
        b = fw(1.0)
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                    variable_definition #1 name=a type=Int32
                    variable_definition #2 name=b type=Float
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                    class @3
                      constant_path
                        constant_read name=Object qualified=false @3
                      body
                        scope @3
                          variables
                            variable_definition name=self type=#<Class:Object>
                    method_definition #3 name=id kind=def forwarding=false return_variable=#5 @6
                      positional_parameters
                        parameter variable=#4 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 name=x type=Int32
                            variable_definition #5 type=Int32
                          body
                            local_variable_read variable=#4 type=Int32 @6
                    method_definition #6 name=id kind=def forwarding=false return_variable=#8 @6
                      positional_parameters
                        parameter variable=#7 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #7 name=x type=Float
                            variable_definition #8 type=Float
                          body
                            local_variable_read variable=#7 type=Float @6
                    method_definition #9 name=fw kind=def forwarding=true return_variable=#10 @7
                      positional_parameters
                        parameter variable=#11
                      body
                        scope @7
                          variables
                            variable_definition name=self type=Object
                            variable_definition #10 type=Int32
                            variable_definition #11 type=Int32
                          body
                            call name=id safe_navigation=false forwarding=true attribute_write=false callee=#3 @7
                              arguments
                                argument parameter=#4 @7
                                  value
                                    local_variable_read variable=#11 type=Int32 @7
                    method_definition #12 name=fw kind=def forwarding=true return_variable=#13 @7
                      positional_parameters
                        parameter variable=#14
                      body
                        scope @7
                          variables
                            variable_definition name=self type=Object
                            variable_definition #13 type=Float
                            variable_definition #14 type=Float
                          body
                            call name=id safe_navigation=false forwarding=true attribute_write=false callee=#6 @7
                              arguments
                                argument parameter=#7 @7
                                  value
                                    local_variable_read variable=#14 type=Float @7
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        call name=fw safe_navigation=false forwarding=false attribute_write=false callee=#9 @8
                          arguments
                            argument parameter=#11 @8
                              value
                                integer value=1 @8
                    write @9
                      target
                        local_variable_target variable=#2 @9
                      value
                        call name=fw safe_navigation=false forwarding=false attribute_write=false callee=#12 @9
                          arguments
                            argument parameter=#14 @9
                              value
                                float value="1.0" @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with || whose left side is an integer and whose right side is a float" do
      let(:source) { <<~RUBY }
        v = 1
        w = v || 2.5
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with && whose left side is false and whose right side is a float" do
      let(:source) { <<~RUBY }
        f = false && 2.5
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with || whose left side is true and whose right side is a float" do
      let(:source) { <<~RUBY }
        g = true || 2.5
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with && whose left side is true and whose right side is a float" do
      let(:source) { <<~RUBY }
        h = true && 2.5
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with && whose left side is a boolean and whose right side assigns an integer" do
      let(:source) { <<~RUBY }
        t = true
        t && (x = 1)
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an if whose result is discarded and whose branches give an integer and a float" do
      let(:source) { <<~RUBY }
        t = true
        if t then 1 else 2.5 end
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an if false whose body assigns a float to a local variable that holds an integer" do
      let(:source) { <<~RUBY }
        x = 1
        if false then x = 1.5 end
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an if whose condition is nil and whose branches give a float and an integer" do
      let(:source) { <<~RUBY }
        z = nil
        w = if z then 2.5 else 3 end
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an or-assignment of a float to a local variable that holds an integer" do
      let(:source) { <<~RUBY }
        x = 1
        x ||= 2.5
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with a method that returns an integer and then a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        def k
          return 1
          return 2.5
        end
        k
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with a child class that assigns a float to a class variable of its parent that holds an integer" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          @@a = 1
        end
        class Bar < Foo
          def self.set(v) = (@@a = v)
        end
        Bar.set(2.5)
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with a local variable assigned a signed integer, an unsigned integer and a float" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
        end
        b = 1
        b = 1.byte
        b = 1.5
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an or-assignment of a float to an attribute whose reader returns an integer" do
      let(:source) { <<~RUBY }
        class Integer
          def x = 1
          def x=(v)
            v
          end
        end
        2.x ||= 2.5
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an if on false && an assignment whose branches give a float and the assigned value" do
      let(:source) { <<~RUBY }
        if false && (z = true) then y = 2.5 else y = z end
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an if on true || an assignment whose branches give the assigned value and a float" do
      let(:source) { <<~RUBY }
        if true || (z = true) then y = z else y = 2.5 end
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with a read of a constant whose candidates hold an integer and a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        X = 1
        class Foo
          X = 1.5
          def self.m = X
        end
        Foo.m
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an assignment of an integer to the constant of a class" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Foo
        end
        Foo = 1
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end
    context "with a break of a float from a block of a method that returns an integer" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :==, function: :eq_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          def times
            i = 0
            while i < self
              yield i
              i += 1
            end
            self
          end
        end
        v = 5.times { |i| break 1.5 if i == 2 }
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with a Proc that its calls pass an integer and a float" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        pr = keep { |x| x }
        pr.call(1)
        pr.call(1.5)
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with a variable of Procs that take different numbers of parameters" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          def keep(&block) = block
        end
        m = keep { |a| a }
        m = keep { |a, b| a }
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with a variable of Procs that take keyword parameters of different names" do
      let(:source) { <<~RUBY }
        #{prelude}
        class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        pr = proc { |k: 1| k }
        pr.call
        pr = proc { |j: 1| j }
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an array literal of an integer and a float" do
      let(:source) { <<~RUBY }
        a = [1, 1.5]
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with an array that holds itself" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        g = []
        g[0] = g
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with arrays that one copy of a method makes and that an integer and a float are written to" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        def mk = []
        a = mk
        b = mk
        a[0] = 1
        b[0] = 1.5
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end

    context "with a method that calls itself with a block that wraps what the yield gives in an array" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def ==(other) = true
          def -(other) = self
        end
        def walk(n) = n == 0 ? [] : walk(n - 1) { [yield] }
        walk(3) { 1 }
      RUBY

      it { expect { subject }.to raise_error(BareRuby::Compiler::Error) }
    end
  end
end
