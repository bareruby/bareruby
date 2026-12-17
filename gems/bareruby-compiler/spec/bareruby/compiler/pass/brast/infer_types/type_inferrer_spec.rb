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

    context "with an integer literal of the largest 32-bit value" do
      let(:source) { "a = 2_147_483_647\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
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
                        local_variable_target variable=#1 @1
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
                        local_variable_target variable=#1 @1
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
                        local_variable_target variable=#1 @1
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
                        local_variable_target variable=#1 @1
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
                        local_variable_target variable=#1 @1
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
                        local_variable_target variable=#1 @1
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
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        local_variable_read variable=#1 type=Int32 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with string and symbol literals" do
      let(:source) { <<~RUBY }
        a = "x"
        b = ?c
        c = :s
        d = :"q r"
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=String
                    variable_definition #2 name=b type=String
                    variable_definition #3 name=c type=Symbol
                    variable_definition #4 name=d type=Symbol
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        string value="x" @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        string value="c" @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        symbol value=s @3
                    write @4
                      target
                        local_variable_target variable=#4 @4
                      value
                        symbol value=q r @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an interpolated string of an integer, a string, values that may be nil and empty statements" do
      let(:source) { <<~'RUBY' }
        class Integer
          def to_s = "i"
        end
        class NilClass
          def to_s = "n"
        end
        x = 1
        s = "t"
        y = (2 if x)
        z = ("u" if x)
        e = "#{x}#{s}#{y}#{z}#{}"
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Int32
                    variable_definition #2 name=s type=String
                    variable_definition #3 name=y type=Int32?
                    variable_definition #4 name=z type=String?
                    variable_definition #5 name=e type=String
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #6 name=to_s kind=def forwarding=false return_variable=#7 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #7 type=String
                                  body
                                    string value="i" @2
                    class @4
                      constant_path
                        constant_read name=NilClass qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:NilClass>
                          body
                            method_definition #8 name=to_s kind=def forwarding=false return_variable=#9 @5
                              body
                                scope @5
                                  variables
                                    variable_definition name=self type=nil
                                    variable_definition #9 type=String
                                  body
                                    string value="n" @5
                    write @7
                      target
                        local_variable_target variable=#1 @7
                      value
                        integer value=1 @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        string value="t" @8
                    write @9
                      target
                        local_variable_target variable=#3 @9
                      value
                        if @9
                          predicate
                            local_variable_read variable=#1 type=Int32 @9
                          statements reachable=true
                            integer value=2 @9
                    write @10
                      target
                        local_variable_target variable=#4 @10
                      value
                        if @10
                          predicate
                            local_variable_read variable=#1 type=Int32 @10
                          statements reachable=true
                            string value="u" @10
                    write @11
                      target
                        local_variable_target variable=#5 @11
                      value
                        interpolated_string @11
                          parts
                            embedded_statements type=Int32 callee=#6 @11
                              body
                                local_variable_read variable=#1 type=Int32 @11
                            embedded_statements type=String @11
                              body
                                local_variable_read variable=#2 type=String @11
                            embedded_statements type=Int32? callee=#6 nil_callee=#8 @11
                              body
                                local_variable_read variable=#3 type=Int32? @11
                            embedded_statements type=String? nil_callee=#8 @11
                              body
                                local_variable_read variable=#4 type=String? @11
                            embedded_statements type=nil callee=#8 @11
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an interpolated string of a value of a child class of String" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Class
          def new(...)
            Primitive.new_instance(...)
          end
        end
        class String
        end
        class MyStr < String
          def to_s = "y"
        end
        m = MyStr.new
        e = "#{m}"
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=m type=MyStr
                    variable_definition #2 name=e type=String
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                          body
                            method_definition #3 name=initialize kind=def forwarding=false return_variable=#4 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=MyStr
                                    variable_definition #4 type=nil
                    class @4
                      constant_path
                        constant_read name=Object qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Object>
                    class @6
                      constant_path
                        constant_read name=Class qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Class>
                          body
                            method_definition #5 name=new kind=def forwarding=true return_variable=#6 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:MyStr>
                                    variable_definition #6 type=MyStr
                                  body
                                    new_instance forwarding=true callee=#3 @8
                    class @11
                      constant_path
                        constant_read name=String qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:String>
                    class @13
                      constant_path
                        constant_read name=MyStr qualified=false @13
                      body
                        scope @13
                          variables
                            variable_definition name=self type=#<Class:MyStr>
                          body
                            method_definition name=to_s kind=def forwarding=false return_variable=#7 @14
                              body
                                scope @14
                                  variables
                                    variable_definition name=self
                                    variable_definition #7
                                  body
                                    string value="y" @14
                    write @16
                      target
                        local_variable_target variable=#1 @16
                      value
                        call name=new safe_navigation=false forwarding=false attribute_write=false callee=#5 @16
                          receiver
                            constant_read name=MyStr qualified=false type=#<Class:MyStr> owners=[:Object] @16
                    write @17
                      target
                        local_variable_target variable=#2 @17
                      value
                        interpolated_string @17
                          parts
                            embedded_statements type=MyStr @17
                              body
                                local_variable_read variable=#1 type=MyStr @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with range literals with both ends, without an end, without a beginning and with a call on a range" do
      let(:source) { <<~RUBY }
        class Range
          def first_end = 1
        end
        a = 1..2.5
        b = (1...)
        c = ..3
        e = (1..2).first_end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Range[Int32, Float]
                    variable_definition #2 name=b type=Range[Int32, nil]
                    variable_definition #3 name=c type=Range[nil, Int32]
                    variable_definition #4 name=e type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Range qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Range>
                          body
                            method_definition #5 name=first_end kind=def forwarding=false return_variable=#6 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Range[Int32, Int32]
                                    variable_definition #6 type=Int32
                                  body
                                    integer value=1 @2
                    write @4
                      target
                        local_variable_target variable=#1 @4
                      value
                        range exclude_end=false @4
                          left
                            integer value=1 @4
                          right
                            float value="2.5" @4
                    write @5
                      target
                        local_variable_target variable=#2 @5
                      value
                        range exclude_end=true @5
                          left
                            integer value=1 @5
                    write @6
                      target
                        local_variable_target variable=#3 @6
                      value
                        range exclude_end=false @6
                          right
                            integer value=3 @6
                    write @7
                      target
                        local_variable_target variable=#4 @7
                      value
                        call name=first_end safe_navigation=false forwarding=false attribute_write=false callee=#5 @7
                          receiver
                            range exclude_end=false @7
                              left
                                integer value=1 @7
                              right
                                integer value=2 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a range literal whose beginning returns from the method" do
      let(:source) { <<~RUBY }
        #{prelude}def f
          r = ((return 1)..2)
          3
        end
        a = f
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
        #{prelude_classes}
                    method_definition #2 name=f kind=def forwarding=false return_variable=#4 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=r type=Range[nil, Int32]
                            variable_definition #4 type=Int32
                          body
                            write @6
                              target
                                local_variable_target variable=#3 @6
                              value
                                range exclude_end=false @6
                                  left
                                    return target=#2 @6
                                      value
                                        integer value=1 @6
                                  right
                                    integer value=2 @6
                            integer value=3 @7
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#2 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with array literals of integers, an integer and nil, no elements, words and an array" do
      let(:source) { <<~RUBY }
        a = [1, 2]
        b = [1, nil]
        c = []
        d = %w[x y]
        e = [d]
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Array[Int32]
                    variable_definition #2 name=b type=Array[Int32?]
                    variable_definition #3 name=c type=Array[never]
                    variable_definition #4 name=d type=Array[String]
                    variable_definition #5 name=e type=Array[Array[String]]
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        array @1
                          elements
                            integer value=1 @1
                            integer value=2 @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        array @2
                          elements
                            integer value=1 @2
                            nil @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        array @3
                    write @4
                      target
                        local_variable_target variable=#4 @4
                      value
                        array @4
                          elements
                            string value="x" @4
                            string value="y" @4
                    write @5
                      target
                        local_variable_target variable=#5 @5
                      value
                        array @5
                          elements
                            local_variable_read variable=#4 type=Array[String] @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an array literal whose element returns from the method" do
      let(:source) { <<~RUBY }
        #{prelude}def f
          r = [(return 1)]
          3
        end
        a = f
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
        #{prelude_classes}
                    method_definition #2 name=f kind=def forwarding=false return_variable=#4 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=r type=Array[nil]
                            variable_definition #4 type=Int32
                          body
                            write @6
                              target
                                local_variable_target variable=#3 @6
                              value
                                array @6
                                  elements
                                    statements @6
                                      body
                                        return target=#2 @6
                                          value
                                            integer value=1 @6
                            integer value=3 @7
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#2 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with arrays of an integer and of nil that one variable may hold and an array of arrays" do
      let(:source) { <<~RUBY }
        a = [1]
        b = [nil]
        c = [3]
        t = true
        x = t ? a : b
        e = [[1], []]
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Array[Int32?]
                    variable_definition #2 name=b type=Array[Int32?]
                    variable_definition #3 name=c type=Array[Int32]
                    variable_definition #4 name=t type=Bool
                    variable_definition #5 name=x type=Array[Int32?]
                    variable_definition #6 name=e type=Array[Array[Int32]]
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        array @1
                          elements
                            integer value=1 @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        array @2
                          elements
                            nil @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        array @3
                          elements
                            integer value=3 @3
                    write @4
                      target
                        local_variable_target variable=#4 @4
                      value
                        true @4
                    write @5
                      target
                        local_variable_target variable=#5 @5
                      value
                        if @5
                          predicate
                            local_variable_read variable=#4 type=Bool @5
                          statements reachable=true
                            local_variable_read variable=#1 type=Array[Int32?] @5
                          subsequent reachable=true
                            local_variable_read variable=#2 type=Array[Int32?] @5
                    write @6
                      target
                        local_variable_target variable=#6 @6
                      value
                        array @6
                          elements
                            array @6
                              elements
                                integer value=1 @6
                            array @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with reads, writes and the length of an array through two variables and a read of an empty array" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def length = Primitive.array_length
          def [](index) = Primitive.array_element(index)
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        a = [1]
        b = a
        b[1] = nil
        c = a[0]
        d = a.length
        e = (b[2] = 7)
        f = [][0]
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Array[Int32?]
                    variable_definition #2 name=b type=Array[Int32?]
                    variable_definition #3 name=c type=Int32?
                    variable_definition #4 name=d type=Int32
                    variable_definition #5 name=e type=Int32
                    variable_definition #6 name=f type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Array qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Array>
                          body
                            method_definition #7 name=length kind=def forwarding=false return_variable=#8 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Array[Int32?]
                                    variable_definition #8 type=Int32
                                  body
                                    primitive_call name=array_length @6
                            method_definition #9 name=[] kind=def forwarding=false return_variable=#11 @7
                              positional_parameters
                                parameter variable=#10 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Array[Int32?]
                                    variable_definition #10 name=index type=Int32
                                    variable_definition #11 type=Int32?
                                  body
                                    primitive_call name=array_element @7
                                      arguments
                                        argument @7
                                          value
                                            local_variable_read variable=#10 type=Int32 @7
                            method_definition #12 name=[] kind=def forwarding=false return_variable=#14 @7
                              positional_parameters
                                parameter variable=#13 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Array[never]
                                    variable_definition #13 name=index type=Int32
                                    variable_definition #14 type=nil
                                  body
                                    primitive_call name=array_element @7
                                      arguments
                                        argument @7
                                          value
                                            local_variable_read variable=#13 type=Int32 @7
                            method_definition #15 name=[]= kind=def forwarding=false return_variable=#18 @8
                              positional_parameters
                                parameter variable=#16 @8
                                parameter variable=#17 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=Array[Int32?]
                                    variable_definition #16 name=index type=Int32
                                    variable_definition #17 name=value type=nil
                                    variable_definition #18 type=nil
                                  body
                                    primitive_call name=array_store @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#16 type=Int32 @9
                                        argument @9
                                          value
                                            local_variable_read variable=#17 type=nil @9
                            method_definition #19 name=[]= kind=def forwarding=false return_variable=#22 @8
                              positional_parameters
                                parameter variable=#20 @8
                                parameter variable=#21 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=Array[Int32?]
                                    variable_definition #20 name=index type=Int32
                                    variable_definition #21 name=value type=Int32
                                    variable_definition #22 type=Int32
                                  body
                                    primitive_call name=array_store @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#20 type=Int32 @9
                                        argument @9
                                          value
                                            local_variable_read variable=#21 type=Int32 @9
                    write @12
                      target
                        local_variable_target variable=#1 @12
                      value
                        array @12
                          elements
                            integer value=1 @12
                    write @13
                      target
                        local_variable_target variable=#2 @13
                      value
                        local_variable_read variable=#1 type=Array[Int32?] @13
                    call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#15 @14
                      receiver
                        local_variable_read variable=#2 type=Array[Int32?] @14
                      arguments
                        argument parameter=#16 @14
                          value
                            integer value=1 @14
                        argument parameter=#17 @14
                          value
                            nil @14
                    write @15
                      target
                        local_variable_target variable=#3 @15
                      value
                        call name=[] safe_navigation=false forwarding=false attribute_write=false callee=#9 @15
                          receiver
                            local_variable_read variable=#1 type=Array[Int32?] @15
                          arguments
                            argument parameter=#10 @15
                              value
                                integer value=0 @15
                    write @16
                      target
                        local_variable_target variable=#4 @16
                      value
                        call name=length safe_navigation=false forwarding=false attribute_write=false callee=#7 @16
                          receiver
                            local_variable_read variable=#1 type=Array[Int32?] @16
                    write @17
                      target
                        local_variable_target variable=#5 @17
                      value
                        call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#19 @17
                          receiver
                            local_variable_read variable=#2 type=Array[Int32?] @17
                          arguments
                            argument parameter=#20 @17
                              value
                                integer value=2 @17
                            argument parameter=#21 @17
                              value
                                integer value=7 @17
                    write @18
                      target
                        local_variable_target variable=#6 @18
                      value
                        call name=[] safe_navigation=false forwarding=false attribute_write=false callee=#12 @18
                          receiver
                            array @18
                          arguments
                            argument parameter=#13 @18
                              value
                                integer value=0 @18
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with arrays that copies of one method make for an integer and a float and their lengths" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def length = Primitive.array_length
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        def mk(x) = []
        a = mk(1)
        b = mk(1.5)
        a.length
        b.length
        a[0] = 1
        b[0] = 1.5
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Array[Int32]
                    variable_definition #2 name=b type=Array[Float]
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Array qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Array>
                          body
                            method_definition #3 name=length kind=def forwarding=false return_variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Array[Int32]
                                    variable_definition #4 type=Int32
                                  body
                                    primitive_call name=array_length @6
                            method_definition #5 name=length kind=def forwarding=false return_variable=#6 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Array[Float]
                                    variable_definition #6 type=Int32
                                  body
                                    primitive_call name=array_length @6
                            method_definition #7 name=[]= kind=def forwarding=false return_variable=#10 @7
                              positional_parameters
                                parameter variable=#8 @7
                                parameter variable=#9 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Array[Int32]
                                    variable_definition #8 name=index type=Int32
                                    variable_definition #9 name=value type=Int32
                                    variable_definition #10 type=Int32
                                  body
                                    primitive_call name=array_store @8
                                      arguments
                                        argument @8
                                          value
                                            local_variable_read variable=#8 type=Int32 @8
                                        argument @8
                                          value
                                            local_variable_read variable=#9 type=Int32 @8
                            method_definition #11 name=[]= kind=def forwarding=false return_variable=#14 @7
                              positional_parameters
                                parameter variable=#12 @7
                                parameter variable=#13 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Array[Float]
                                    variable_definition #12 name=index type=Int32
                                    variable_definition #13 name=value type=Float
                                    variable_definition #14 type=Float
                                  body
                                    primitive_call name=array_store @8
                                      arguments
                                        argument @8
                                          value
                                            local_variable_read variable=#12 type=Int32 @8
                                        argument @8
                                          value
                                            local_variable_read variable=#13 type=Float @8
                    method_definition #15 name=mk kind=def forwarding=false return_variable=#17 @11
                      positional_parameters
                        parameter variable=#16 @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=Object
                            variable_definition #16 name=x type=Int32
                            variable_definition #17 type=Array[Int32]
                          body
                            array @11
                    method_definition #18 name=mk kind=def forwarding=false return_variable=#20 @11
                      positional_parameters
                        parameter variable=#19 @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=Object
                            variable_definition #19 name=x type=Float
                            variable_definition #20 type=Array[Float]
                          body
                            array @11
                    write @12
                      target
                        local_variable_target variable=#1 @12
                      value
                        call name=mk safe_navigation=false forwarding=false attribute_write=false callee=#15 @12
                          arguments
                            argument parameter=#16 @12
                              value
                                integer value=1 @12
                    write @13
                      target
                        local_variable_target variable=#2 @13
                      value
                        call name=mk safe_navigation=false forwarding=false attribute_write=false callee=#18 @13
                          arguments
                            argument parameter=#19 @13
                              value
                                float value="1.5" @13
                    call name=length safe_navigation=false forwarding=false attribute_write=false callee=#3 @14
                      receiver
                        local_variable_read variable=#1 type=Array[Int32] @14
                    call name=length safe_navigation=false forwarding=false attribute_write=false callee=#5 @15
                      receiver
                        local_variable_read variable=#2 type=Array[Float] @15
                    call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#7 @16
                      receiver
                        local_variable_read variable=#1 type=Array[Int32] @16
                      arguments
                        argument parameter=#8 @16
                          value
                            integer value=0 @16
                        argument parameter=#9 @16
                          value
                            integer value=1 @16
                    call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#11 @17
                      receiver
                        local_variable_read variable=#2 type=Array[Float] @17
                      arguments
                        argument parameter=#12 @17
                          value
                            integer value=0 @17
                        argument parameter=#13 @17
                          value
                            float value="1.5" @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with reads of arrays that copies of one method make from integers and from floats" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def [](index) = Primitive.array_element(index)
        end
        def pair(x, y) = [x, y]
        p = pair(1, 2)
        q = pair(1.5, 2.5)
        r = p[0]
        s = q[0]
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=p type=Array[Int32]
                    variable_definition #2 name=q type=Array[Float]
                    variable_definition #3 name=r type=Int32?
                    variable_definition #4 name=s type=Float?
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Array qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Array>
                          body
                            method_definition #5 name=[] kind=def forwarding=false return_variable=#7 @6
                              positional_parameters
                                parameter variable=#6 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Array[Int32]
                                    variable_definition #6 name=index type=Int32
                                    variable_definition #7 type=Int32?
                                  body
                                    primitive_call name=array_element @6
                                      arguments
                                        argument @6
                                          value
                                            local_variable_read variable=#6 type=Int32 @6
                            method_definition #8 name=[] kind=def forwarding=false return_variable=#10 @6
                              positional_parameters
                                parameter variable=#9 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Array[Float]
                                    variable_definition #9 name=index type=Int32
                                    variable_definition #10 type=Float?
                                  body
                                    primitive_call name=array_element @6
                                      arguments
                                        argument @6
                                          value
                                            local_variable_read variable=#9 type=Int32 @6
                    method_definition #11 name=pair kind=def forwarding=false return_variable=#14 @8
                      positional_parameters
                        parameter variable=#12 @8
                        parameter variable=#13 @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=Object
                            variable_definition #12 name=x type=Int32
                            variable_definition #13 name=y type=Int32
                            variable_definition #14 type=Array[Int32]
                          body
                            array @8
                              elements
                                local_variable_read variable=#12 type=Int32 @8
                                local_variable_read variable=#13 type=Int32 @8
                    method_definition #15 name=pair kind=def forwarding=false return_variable=#18 @8
                      positional_parameters
                        parameter variable=#16 @8
                        parameter variable=#17 @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=Object
                            variable_definition #16 name=x type=Float
                            variable_definition #17 name=y type=Float
                            variable_definition #18 type=Array[Float]
                          body
                            array @8
                              elements
                                local_variable_read variable=#16 type=Float @8
                                local_variable_read variable=#17 type=Float @8
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#11 @9
                          arguments
                            argument parameter=#12 @9
                              value
                                integer value=1 @9
                            argument parameter=#13 @9
                              value
                                integer value=2 @9
                    write @10
                      target
                        local_variable_target variable=#2 @10
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#15 @10
                          arguments
                            argument parameter=#16 @10
                              value
                                float value="1.5" @10
                            argument parameter=#17 @10
                              value
                                float value="2.5" @10
                    write @11
                      target
                        local_variable_target variable=#3 @11
                      value
                        call name=[] safe_navigation=false forwarding=false attribute_write=false callee=#5 @11
                          receiver
                            local_variable_read variable=#1 type=Array[Int32] @11
                          arguments
                            argument parameter=#6 @11
                              value
                                integer value=0 @11
                    write @12
                      target
                        local_variable_target variable=#4 @12
                      value
                        call name=[] safe_navigation=false forwarding=false attribute_write=false callee=#8 @12
                          receiver
                            local_variable_read variable=#2 type=Array[Float] @12
                          arguments
                            argument parameter=#9 @12
                              value
                                integer value=0 @12
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that calls itself with an array it makes" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def ==(other) = true
          def -(other) = self
        end
        def r(n, a) = n == 0 ? a : r(n - 1, [1])
        x = r(3, [2])
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Array[Int32]
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=== kind=def forwarding=false return_variable=#4 @6
                              positional_parameters
                                parameter variable=#3 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #3 name=other type=Int32
                                    variable_definition #4 type=Bool
                                  body
                                    true @6
                            method_definition #5 name=- kind=def forwarding=false return_variable=#8 @7
                              positional_parameters
                                parameter variable=#7 @7
                              body
                                scope @7
                                  variables
                                    variable_definition #6 name=self type=Int32
                                    variable_definition #7 name=other type=Int32
                                    variable_definition #8 type=Int32
                                  body
                                    local_variable_read variable=#6 type=Int32 @7
                    method_definition #9 name=r kind=def forwarding=false return_variable=#12 @9
                      positional_parameters
                        parameter variable=#10 @9
                        parameter variable=#11 @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=Object
                            variable_definition #10 name=n type=Int32
                            variable_definition #11 name=a type=Array[Int32]
                            variable_definition #12 type=Array[Int32]
                          body
                            if @9
                              predicate
                                call name=== safe_navigation=false forwarding=false attribute_write=false callee=#2 @9
                                  receiver
                                    local_variable_read variable=#10 type=Int32 @9
                                  arguments
                                    argument parameter=#3 @9
                                      value
                                        integer value=0 @9
                              statements reachable=true
                                local_variable_read variable=#11 type=Array[Int32] @9
                              subsequent reachable=true
                                call name=r safe_navigation=false forwarding=false attribute_write=false callee=#13 @9
                                  arguments
                                    argument parameter=#14 @9
                                      value
                                        call name=- safe_navigation=false forwarding=false attribute_write=false callee=#5 @9
                                          receiver
                                            local_variable_read variable=#10 type=Int32 @9
                                          arguments
                                            argument parameter=#7 @9
                                              value
                                                integer value=1 @9
                                    argument parameter=#15 @9
                                      value
                                        array @9
                                          elements
                                            integer value=1 @9
                    method_definition #13 name=r kind=def forwarding=false return_variable=#16 @9
                      positional_parameters
                        parameter variable=#14 @9
                        parameter variable=#15 @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=Object
                            variable_definition #14 name=n type=Int32
                            variable_definition #15 name=a type=Array[Int32]
                            variable_definition #16 type=Array[Int32]
                          body
                            if @9
                              predicate
                                call name=== safe_navigation=false forwarding=false attribute_write=false callee=#2 @9
                                  receiver
                                    local_variable_read variable=#14 type=Int32 @9
                                  arguments
                                    argument parameter=#3 @9
                                      value
                                        integer value=0 @9
                              statements reachable=true
                                local_variable_read variable=#15 type=Array[Int32] @9
                              subsequent reachable=true
                                call name=r safe_navigation=false forwarding=false attribute_write=false callee=#17 @9
                                  arguments
                                    argument parameter=#18 @9
                                      value
                                        call name=- safe_navigation=false forwarding=false attribute_write=false callee=#5 @9
                                          receiver
                                            local_variable_read variable=#14 type=Int32 @9
                                          arguments
                                            argument parameter=#7 @9
                                              value
                                                integer value=1 @9
                                    argument parameter=#19 @9
                                      value
                                        array @9
                                          elements
                                            integer value=1 @9
                    method_definition #17 name=r kind=def forwarding=false return_variable=#20 @9
                      positional_parameters
                        parameter variable=#18 @9
                        parameter variable=#19 @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=Object
                            variable_definition #18 name=n type=Int32
                            variable_definition #19 name=a type=Array[Int32]
                            variable_definition #20 type=Array[Int32]
                          body
                            if @9
                              predicate
                                call name=== safe_navigation=false forwarding=false attribute_write=false callee=#2 @9
                                  receiver
                                    local_variable_read variable=#18 type=Int32 @9
                                  arguments
                                    argument parameter=#3 @9
                                      value
                                        integer value=0 @9
                              statements reachable=true
                                local_variable_read variable=#19 type=Array[Int32] @9
                              subsequent reachable=true
                                call name=r safe_navigation=false forwarding=false attribute_write=false callee=#17 @9
                                  arguments
                                    argument parameter=#18 @9
                                      value
                                        call name=- safe_navigation=false forwarding=false attribute_write=false callee=#5 @9
                                          receiver
                                            local_variable_read variable=#18 type=Int32 @9
                                          arguments
                                            argument parameter=#7 @9
                                              value
                                                integer value=1 @9
                                    argument parameter=#19 @9
                                      value
                                        array @9
                                          elements
                                            integer value=1 @9
                    write @10
                      target
                        local_variable_target variable=#1 @10
                      value
                        call name=r safe_navigation=false forwarding=false attribute_write=false callee=#9 @10
                          arguments
                            argument parameter=#10 @10
                              value
                                integer value=3 @10
                            argument parameter=#11 @10
                              value
                                array @10
                                  elements
                                    integer value=2 @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with yields of an array to blocks that take two, one, a comma, defaults and a keyword" do
      let(:source) { <<~RUBY }
        #{prelude}def pair = yield([1, 2])
        def maybe = yield(([3] if false))
        def two = yield([1, 2], 3)
        a = pair { |p, q| q }
        b = pair { |p| p }
        c = pair { |p,| p }
        d = pair { |p, q = 9| q }
        e = pair { |p = 5| p }
        f = pair { |p, k: 1| p }
        g = maybe { |p, q| p }
        h = two { |p, q| p }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32?
                    variable_definition #2 name=b type=Array[Int32]
                    variable_definition #3 name=c type=Int32?
                    variable_definition #4 name=d type=Int32
                    variable_definition #5 name=e type=Array[Int32]
                    variable_definition #6 name=f type=Array[Int32]
                    variable_definition #7 name=g type=Int32?
                    variable_definition #8 name=h type=Array[Int32]
                  body
        #{prelude_classes}
                    method_definition #9 name=pair kind=def forwarding=false return_variable=#10 @5
                      block_parameter
                        parameter variable=#11
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #10 type=Array[Int32]
                            variable_definition #11 type=Proc[(Array[Int32], k: Int32) -> Array[Int32]]
                          body
                            yield block_parameter=#11 callees=[#47] @5
                              arguments
                                argument @5
                                  value
                                    array @5
                                      elements
                                        integer value=1 @5
                                        integer value=2 @5
                    method_definition #12 name=pair kind=def forwarding=false return_variable=#13 @5
                      block_parameter
                        parameter variable=#14
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #13 type=Int32?
                            variable_definition #14 type=Proc[(Int32?, Int32?) -> Int32?]
                          body
                            yield block_parameter=#14 callees=[#30] @5
                              arguments
                                argument @5
                                  value
                                    array @5
                                      elements
                                        integer value=1 @5
                                        integer value=2 @5
                    method_definition #15 name=pair kind=def forwarding=false return_variable=#16 @5
                      block_parameter
                        parameter variable=#17
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #16 type=Array[Int32]
                            variable_definition #17 type=Proc[(Array[Int32]) -> Array[Int32]]
                          body
                            yield block_parameter=#17 callees=[#34, #44] @5
                              arguments
                                argument @5
                                  value
                                    array @5
                                      elements
                                        integer value=1 @5
                                        integer value=2 @5
                    method_definition #18 name=pair kind=def forwarding=false return_variable=#19 @5
                      block_parameter
                        parameter variable=#20
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #19 type=Int32?
                            variable_definition #20 type=Proc[(Int32?) -> Int32?]
                          body
                            yield block_parameter=#20 callees=[#37] @5
                              arguments
                                argument @5
                                  value
                                    array @5
                                      elements
                                        integer value=1 @5
                                        integer value=2 @5
                    method_definition #21 name=pair kind=def forwarding=false return_variable=#22 @5
                      block_parameter
                        parameter variable=#23
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #22 type=Int32
                            variable_definition #23 type=Proc[(Int32?, Int32) -> Int32]
                          body
                            yield block_parameter=#23 callees=[#40] @5
                              arguments
                                argument @5
                                  value
                                    array @5
                                      elements
                                        integer value=1 @5
                                        integer value=2 @5
                    method_definition #24 name=maybe kind=def forwarding=false return_variable=#25 @6
                      block_parameter
                        parameter variable=#26
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #25 type=Int32?
                            variable_definition #26 type=Proc[(Int32?, Int32?) -> Int32?]
                          body
                            yield block_parameter=#26 callees=[#51] @6
                              arguments
                                argument @6
                                  value
                                    statements @6
                                      body
                                        if @6
                                          predicate
                                            false @6
                                          statements reachable=false
                                            array @6
                                              elements
                                                integer value=3 @6
                    method_definition #27 name=two kind=def forwarding=false return_variable=#28 @7
                      block_parameter
                        parameter variable=#29
                      body
                        scope @7
                          variables
                            variable_definition name=self type=Object
                            variable_definition #28 type=Array[Int32]
                            variable_definition #29 type=Proc[(Array[Int32], Int32) -> Array[Int32]]
                          body
                            yield block_parameter=#29 callees=[#55] @7
                              arguments
                                argument @7
                                  value
                                    array @7
                                      elements
                                        integer value=1 @7
                                        integer value=2 @7
                                argument @7
                                  value
                                    integer value=3 @7
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#12 @8
                          block
                            block #30 trailing_comma=false return_variable=#33 @8
                              positional_parameters
                                parameter variable=#31 @8
                                parameter variable=#32 @8
                              body
                                scope @8
                                  variables
                                    variable_definition #31 name=p type=Int32?
                                    variable_definition #32 name=q type=Int32?
                                    variable_definition #33 type=Int32?
                                  body
                                    local_variable_read variable=#32 type=Int32? @8
                    write @9
                      target
                        local_variable_target variable=#2 @9
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#15 @9
                          block
                            block #34 trailing_comma=false return_variable=#36 @9
                              positional_parameters
                                parameter variable=#35 @9
                              body
                                scope @9
                                  variables
                                    variable_definition #35 name=p type=Array[Int32]
                                    variable_definition #36 type=Array[Int32]
                                  body
                                    local_variable_read variable=#35 type=Array[Int32] @9
                    write @10
                      target
                        local_variable_target variable=#3 @10
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#18 @10
                          block
                            block #37 trailing_comma=true return_variable=#39 @10
                              positional_parameters
                                parameter variable=#38 @10
                              body
                                scope @10
                                  variables
                                    variable_definition #38 name=p type=Int32?
                                    variable_definition #39 type=Int32?
                                  body
                                    local_variable_read variable=#38 type=Int32? @10
                    write @11
                      target
                        local_variable_target variable=#4 @11
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#21 @11
                          block
                            block #40 trailing_comma=false return_variable=#43 @11
                              positional_parameters
                                parameter variable=#41 @11
                                parameter variable=#42 @11
                                  value
                                    integer value=9 @11
                              body
                                scope @11
                                  variables
                                    variable_definition #41 name=p type=Int32?
                                    variable_definition #42 name=q type=Int32
                                    variable_definition #43 type=Int32
                                  body
                                    local_variable_read variable=#42 type=Int32 @11
                    write @12
                      target
                        local_variable_target variable=#5 @12
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#15 @12
                          block
                            block #44 trailing_comma=false return_variable=#46 @12
                              positional_parameters
                                parameter variable=#45 @12
                                  value
                                    integer value=5 @12
                              body
                                scope @12
                                  variables
                                    variable_definition #45 name=p type=Array[Int32]
                                    variable_definition #46 type=Array[Int32]
                                  body
                                    local_variable_read variable=#45 type=Array[Int32] @12
                    write @13
                      target
                        local_variable_target variable=#6 @13
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#9 @13
                          block
                            block #47 trailing_comma=false return_variable=#50 @13
                              positional_parameters
                                parameter variable=#48 @13
                              keyword_parameters
                                parameter variable=#49 @13
                                  value
                                    integer value=1 @13
                              body
                                scope @13
                                  variables
                                    variable_definition #48 name=p type=Array[Int32]
                                    variable_definition #49 name=k type=Int32
                                    variable_definition #50 type=Array[Int32]
                                  body
                                    local_variable_read variable=#48 type=Array[Int32] @13
                    write @14
                      target
                        local_variable_target variable=#7 @14
                      value
                        call name=maybe safe_navigation=false forwarding=false attribute_write=false callee=#24 @14
                          block
                            block #51 trailing_comma=false return_variable=#54 @14
                              positional_parameters
                                parameter variable=#52 @14
                                parameter variable=#53 @14
                              body
                                scope @14
                                  variables
                                    variable_definition #52 name=p type=Int32?
                                    variable_definition #53 name=q type=Int32?
                                    variable_definition #54 type=Int32?
                                  body
                                    local_variable_read variable=#52 type=Int32? @14
                    write @15
                      target
                        local_variable_target variable=#8 @15
                      value
                        call name=two safe_navigation=false forwarding=false attribute_write=false callee=#27 @15
                          block
                            block #55 trailing_comma=false return_variable=#58 @15
                              positional_parameters
                                parameter variable=#56 @15
                                parameter variable=#57 @15
                              body
                                scope @15
                                  variables
                                    variable_definition #56 name=p type=Array[Int32]
                                    variable_definition #57 name=q type=Int32
                                    variable_definition #58 type=Array[Int32]
                                  body
                                    local_variable_read variable=#56 type=Array[Int32] @15
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a rescue modifier whose rescue clause no exception reaches" do
      let(:source) { "a = (1 rescue 2)\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        begin @1
                          statements
                            integer value=1 @1
                          rescue_clauses
                            rescue @1
                              statements reachable=false
                                integer value=2 @1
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
                    variable_definition #1 name=b type=Int32
                  body
                    if @1
                      predicate
                        true @1
                      statements reachable=true
                        write @2
                          target
                            local_variable_target variable=#1 @2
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
                        constant_read name=A qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:A>
                            variable_definition #1 name=x type=Int32
                          body
                            write @2
                              target
                                local_variable_target variable=#1 @2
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
                        constant_read name=Integer qualified=false @1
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
                            local_variable_read variable=#3 type=Int32 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=id safe_navigation=false forwarding=false attribute_write=false callee=#2 @6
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
                        constant_read name=Integer qualified=false @1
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
                                    local_variable_read variable=#3 type=Int32 @2
                    write @4
                      target
                        local_variable_target variable=#1 @4
                      value
                        call name=double safe_navigation=false forwarding=false attribute_write=false callee=#2 @4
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
                        constant_read name=M qualified=false @1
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
                        constant_read name=N qualified=false @4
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
                        constant_read name=Integer qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:Integer>
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#3 @11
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
                        constant_read name=M qualified=false @1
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
                        constant_read name=Integer qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition name=m kind=undef_method forwarding=false @6
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false @8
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
                    call name=missing safe_navigation=false forwarding=false attribute_write=false @1
                      arguments
                        argument @1
                          value
                            write @1
                              target
                                local_variable_target variable=#1 @1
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
                        local_variable_target variable=#1 @8
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#2 @8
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
                        local_variable_target variable=#1 @7
                      value
                        call name=g safe_navigation=false forwarding=false attribute_write=false callee=#2 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method on an argument whose type is not decided" do
      let(:source) { <<~RUBY }
        #{prelude}def stuck = stuck
        def id(x) = x
        id(stuck)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    method_definition #1 name=stuck kind=def forwarding=false return_variable=#2 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #2
                          body
                            call name=stuck safe_navigation=false forwarding=false attribute_write=false callee=#1 @5
                    method_definition name=id kind=def forwarding=false return_variable=#4 @6
                      positional_parameters
                        parameter variable=#3 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self
                            variable_definition #3 name=x
                            variable_definition #4
                          body
                            local_variable_read variable=#3 @6
                    call name=id safe_navigation=false forwarding=false attribute_write=false @7
                      arguments
                        argument @7
                          value
                            call name=stuck safe_navigation=false forwarding=false attribute_write=false callee=#1 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a native method whose argument matches the type of one row exactly" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :add, function: :add_float, returns: Float, parameters: { other: Float }
        end
        a = 1.add(1.5)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Float
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition name=add kind=native_def function=add_int forwarding=false return_variable=#3 @2
                              positional_parameters
                                parameter variable=#2 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #2 name=other type=Int32
                                    variable_definition #3 type=Int32
                            method_definition #4 name=add kind=native_def function=add_float forwarding=false return_variable=#6 @3
                              positional_parameters
                                parameter variable=#5 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=other type=Float
                                    variable_definition #6 type=Float
                    write @5
                      target
                        local_variable_target variable=#1 @5
                      value
                        call name=add safe_navigation=false forwarding=false attribute_write=false callee=#4 @5
                          receiver
                            integer value=1 @5
                          arguments
                            argument parameter=#5 @5
                              value
                                float value="1.5" @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a native method whose argument two rows accept by widening" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :small, function: :small, returns: Int16, parameters: {}
          Primitive.native_def :wide, function: :wide_32, returns: Int32, parameters: { other: Int32 }
          Primitive.native_def :wide, function: :wide_64, returns: Int64, parameters: { other: Int64 }
        end
        a = 1.wide(1.small)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=small kind=native_def function=small forwarding=false return_variable=#3 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #3 type=Int16
                            method_definition #4 name=wide kind=native_def function=wide_32 forwarding=false return_variable=#6 @3
                              positional_parameters
                                parameter variable=#5 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=other type=Int32
                                    variable_definition #6 type=Int32
                            method_definition name=wide kind=native_def function=wide_64 forwarding=false return_variable=#8 @4
                              positional_parameters
                                parameter variable=#7 @4
                              body
                                scope @4
                                  variables
                                    variable_definition name=self
                                    variable_definition #7 name=other type=Int64
                                    variable_definition #8 type=Int64
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=wide safe_navigation=false forwarding=false attribute_write=false callee=#4 @6
                          receiver
                            integer value=1 @6
                          arguments
                            argument parameter=#5 @6
                              value
                                call name=small safe_navigation=false forwarding=false attribute_write=false callee=#2 @6
                                  receiver
                                    integer value=1 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a native method whose argument of a child class two rows of its ancestors accept" do
      let(:source) { <<~RUBY }
        class Grand
        end
        class Parent < Grand
        end
        class Child < Parent
        end
        class Integer
          Primitive.native_def :child, function: :child, returns: Child, parameters: {}
          Primitive.native_def :take, function: :take_parent, returns: Int, parameters: { value: Parent }
          Primitive.native_def :take, function: :take_grand, returns: Float, parameters: { value: Grand }
        end
        a = 1.take(1.child)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Grand qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Grand>
                    class @3
                      constant_path
                        constant_read name=Parent qualified=false @3
                      body
                        scope @3
                          variables
                            variable_definition name=self type=#<Class:Parent>
                    class @5
                      constant_path
                        constant_read name=Child qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Child>
                    class @7
                      constant_path
                        constant_read name=Integer qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=child kind=native_def function=child forwarding=false return_variable=#3 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self
                                    variable_definition #3 type=Child
                            method_definition #4 name=take kind=native_def function=take_parent forwarding=false return_variable=#6 @9
                              positional_parameters
                                parameter variable=#5 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=value type=Parent
                                    variable_definition #6 type=Int32
                            method_definition name=take kind=native_def function=take_grand forwarding=false return_variable=#8 @10
                              positional_parameters
                                parameter variable=#7 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self
                                    variable_definition #7 name=value type=Grand
                                    variable_definition #8 type=Float
                    write @12
                      target
                        local_variable_target variable=#1 @12
                      value
                        call name=take safe_navigation=false forwarding=false attribute_write=false callee=#4 @12
                          receiver
                            integer value=1 @12
                          arguments
                            argument parameter=#5 @12
                              value
                                call name=child safe_navigation=false forwarding=false attribute_write=false callee=#2 @12
                                  receiver
                                    integer value=1 @12
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a native method whose rows differ in the type of self" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :f, function: :f_32, returns: Int, parameters: { self: Int }
          Primitive.native_def :f, function: :f_64, returns: Float, parameters: { self: Int64 }
        end
        a = 1.f
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=f kind=native_def function=f_32 forwarding=false return_variable=#3 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #3 type=Int32
                            method_definition name=f kind=native_def function=f_64 forwarding=false return_variable=#4 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self type=Int64
                                    variable_definition #4 type=Float
                    write @5
                      target
                        local_variable_target variable=#1 @5
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#2 @5
                          receiver
                            integer value=1 @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a native method that two rows accept with neither better than the other" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :g, function: :g_left, returns: Int, parameters: { left: Int64, right: Int }
          Primitive.native_def :g, function: :g_right, returns: Float, parameters: { left: Int, right: Int64 }
        end
        a = 1.g(1, 1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Float
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition name=g kind=native_def function=g_left forwarding=false return_variable=#4 @2
                              positional_parameters
                                parameter variable=#2 @2
                                parameter variable=#3 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #2 name=left type=Int64
                                    variable_definition #3 name=right type=Int32
                                    variable_definition #4 type=Int32
                            method_definition #5 name=g kind=native_def function=g_right forwarding=false return_variable=#8 @3
                              positional_parameters
                                parameter variable=#6 @3
                                parameter variable=#7 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #6 name=left type=Int32
                                    variable_definition #7 name=right type=Int64
                                    variable_definition #8 type=Float
                    write @5
                      target
                        local_variable_target variable=#1 @5
                      value
                        call name=g safe_navigation=false forwarding=false attribute_write=false callee=#5 @5
                          receiver
                            integer value=1 @5
                          arguments
                            argument parameter=#6 @5
                              value
                                integer value=1 @5
                            argument parameter=#7 @5
                              value
                                integer value=1 @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a native method that no row accepts" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :h, function: :h_float, returns: Float, parameters: { value: Float }
        end
        a = 1.h(1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition name=h kind=native_def function=h_float forwarding=false return_variable=#3 @2
                              positional_parameters
                                parameter variable=#2 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #2 name=value type=Float
                                    variable_definition #3 type=Float
                    write @4
                      target
                        local_variable_target variable=#1 @4
                      value
                        call name=h safe_navigation=false forwarding=false attribute_write=false @4
                          receiver
                            integer value=1 @4
                          arguments
                            argument @4
                              value
                                integer value=1 @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a local variable assigned a 32-bit and then a 64-bit integer" do
      let(:source) { <<~RUBY }
        a = 1
        a = 3_000_000_000
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int64
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
                    write @2
                      target
                        local_variable_target variable=#1 @2
                      value
                        integer value=3000000000 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a local variable assigned an 8-bit and then a 16-bit unsigned integer" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :byte, function: :byte, returns: Byte, parameters: {}
          Primitive.native_def :half, function: :half, returns: UInt16, parameters: {}
        end
        a = 1.byte
        a = 1.half
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=UInt16
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=byte kind=native_def function=byte forwarding=false return_variable=#3 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #3 type=UInt8
                            method_definition #4 name=half kind=native_def function=half forwarding=false return_variable=#5 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 type=UInt16
                    write @5
                      target
                        local_variable_target variable=#1 @5
                      value
                        call name=byte safe_navigation=false forwarding=false attribute_write=false callee=#2 @5
                          receiver
                            integer value=1 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=half safe_navigation=false forwarding=false attribute_write=false callee=#4 @6
                          receiver
                            integer value=1 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a method on a 32-bit and then on a 64-bit integer" do
      let(:source) { <<~RUBY }
        class Integer
          def me = self
        end
        a = 1.me
        b = 3_000_000_000.me
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int64
                    variable_definition #2 name=b type=Int64
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #3 name=me kind=def forwarding=false return_variable=#5 @2
                              body
                                scope @2
                                  variables
                                    variable_definition #4 name=self type=Int64
                                    variable_definition #5 type=Int64
                                  body
                                    local_variable_read variable=#4 type=Int64 @2
                    write @4
                      target
                        local_variable_target variable=#1 @4
                      value
                        call name=me safe_navigation=false forwarding=false attribute_write=false callee=#3 @4
                          receiver
                            integer value=1 @4
                    write @5
                      target
                        local_variable_target variable=#2 @5
                      value
                        call name=me safe_navigation=false forwarding=false attribute_write=false callee=#3 @5
                          receiver
                            integer value=3000000000 @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method that returns a 32-bit integer with return and ends with a 64-bit integer" do
      let(:source) { <<~RUBY }
        #{prelude}def f(c)
          return 1 if c
          3_000_000_000
        end
        a = f(true)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int64
                  body
        #{prelude_classes}
                    method_definition #2 name=f kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=c type=Bool
                            variable_definition #4 type=Int64
                          body
                            if @6
                              predicate
                                local_variable_read variable=#3 type=Bool @6
                              statements reachable=true
                                return target=#2 @6
                                  value
                                    integer value=1 @6
                            integer value=3000000000 @7
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#2 @9
                          arguments
                            argument parameter=#3 @9
                              value
                                true @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method with a parameter with a default value between two required parameters" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a, b = 1.0, c) = b
        r = m(1, 2)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Float
                  body
        #{prelude_classes}
                    method_definition #2 name=m kind=def forwarding=false return_variable=#6 @5
                      positional_parameters
                        parameter variable=#3 @5
                        parameter variable=#4 @5
                          value
                            float value="1.0" @5
                        parameter variable=#5 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=a type=Int32
                            variable_definition #4 name=b type=Float
                            variable_definition #5 name=c type=Int32
                            variable_definition #6 type=Float
                          body
                            local_variable_read variable=#4 type=Float @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#2 @6
                          arguments
                            argument parameter=#3 @6
                              value
                                integer value=1 @6
                            argument parameter=#5 @6
                              value
                                integer value=2 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a default value that calls a method on the receiver without naming it" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def bar = 1
          def m(a = bar) = a
        end
        r = 5.m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=bar kind=def forwarding=false return_variable=#3 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #3 type=Int32
                                  body
                                    integer value=1 @6
                            method_definition #4 name=m kind=def forwarding=false return_variable=#6 @7
                              positional_parameters
                                parameter variable=#5 @7
                                  value
                                    call name=bar safe_navigation=false forwarding=false attribute_write=false callee=#2 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #5 name=a type=Int32
                                    variable_definition #6 type=Int32
                                  body
                                    local_variable_read variable=#5 type=Int32 @7
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#4 @9
                          receiver
                            integer value=5 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an operator assignment to a local variable whose operator returns a 64-bit integer" do
      let(:source) { <<~RUBY }
        class Integer
          def +(other) = other
        end
        a = 1
        b = (a += 2_147_483_648)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int64
                    variable_definition #2 name=b type=Int64
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #3 name=+ kind=def forwarding=false return_variable=#5 @2
                              positional_parameters
                                parameter variable=#4 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #4 name=other type=Int64
                                    variable_definition #5 type=Int64
                                  body
                                    local_variable_read variable=#4 type=Int64 @2
                    write @4
                      target
                        local_variable_target variable=#1 @4
                      value
                        integer value=1 @4
                    write @5
                      target
                        local_variable_target variable=#2 @5
                      value
                        write @5
                          target
                            local_variable_target variable=#1 @5
                          value
                            call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#3 @5
                              receiver
                                local_variable_read variable=#1 type=Int32 @5
                              arguments
                                argument parameter=#4 @5
                                  value
                                    integer value=2147483648 @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an attribute assignment whose setter returns a value of another type" do
      let(:source) { <<~RUBY }
        class Integer
          def x=(v)
            1
          end
        end
        r = (2.x = 1.5)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Float
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=x= kind=def forwarding=false return_variable=#4 @2
                              positional_parameters
                                parameter variable=#3 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #3 name=v type=Float
                                    variable_definition #4 type=Int32
                                  body
                                    integer value=1 @3
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#2 @6
                          receiver
                            integer value=2 @6
                          arguments
                            argument parameter=#3 @6
                              value
                                float value="1.5" @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an index assignment" do
      let(:source) { <<~RUBY }
        class Integer
          def []=(i, v)
            i
          end
        end
        r = (2[1] = 2.5)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Float
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=[]= kind=def forwarding=false return_variable=#5 @2
                              positional_parameters
                                parameter variable=#3 @2
                                parameter variable=#4 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #3 name=i type=Int32
                                    variable_definition #4 name=v type=Float
                                    variable_definition #5 type=Int32
                                  body
                                    local_variable_read variable=#3 type=Int32 @3
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#2 @6
                          receiver
                            integer value=2 @6
                          arguments
                            argument parameter=#3 @6
                              value
                                integer value=1 @6
                            argument parameter=#4 @6
                              value
                                float value="2.5" @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to an attribute and to an index of a receiver that may be nil" do
      let(:source) { <<~RUBY }
        class NilClass
          def x=(v)
            v
          end
        end
        class Integer
          def x=(v)
            v
          end
          def []=(i, v)
            v
          end
        end
        t = true
        a = (t ? 1 : nil)
        a.x = 2
        a[0] = 3
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                  body
                    class @1
                      constant_path
                        constant_read name=NilClass qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:NilClass>
                          body
                            method_definition #3 name=x= kind=def forwarding=false return_variable=#5 @2
                              positional_parameters
                                parameter variable=#4 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=nil
                                    variable_definition #4 name=v type=Int32
                                    variable_definition #5 type=Int32
                                  body
                                    local_variable_read variable=#4 type=Int32 @3
                    class @6
                      constant_path
                        constant_read name=Integer qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #6 name=x= kind=def forwarding=false return_variable=#8 @7
                              positional_parameters
                                parameter variable=#7 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #7 name=v type=Int32
                                    variable_definition #8 type=Int32
                                  body
                                    local_variable_read variable=#7 type=Int32 @8
                            method_definition #9 name=[]= kind=def forwarding=false return_variable=#12 @10
                              positional_parameters
                                parameter variable=#10 @10
                                parameter variable=#11 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #10 name=i type=Int32
                                    variable_definition #11 name=v type=Int32
                                    variable_definition #12 type=Int32
                                  body
                                    local_variable_read variable=#11 type=Int32 @11
                    write @14
                      target
                        local_variable_target variable=#1 @14
                      value
                        true @14
                    write @15
                      target
                        local_variable_target variable=#2 @15
                      value
                        if @15
                          predicate
                            local_variable_read variable=#1 type=Bool @15
                          statements reachable=true
                            integer value=1 @15
                          subsequent reachable=true
                            nil @15
                    call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#6 nil_callee=#3 @16
                      receiver
                        local_variable_read variable=#2 type=Int32? @16
                      arguments
                        argument parameter=#7 @16
                          value
                            integer value=2 @16
                    call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#9 @17
                      receiver
                        local_variable_read variable=#2 type=Int32? @17
                      arguments
                        argument parameter=#10 @17
                          value
                            integer value=0 @17
                        argument parameter=#11 @17
                          value
                            integer value=3 @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to an attribute and to an index of native methods with arguments that may be nil" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :x=, function: :set_x, returns: Int, parameters: { v: Int }
          Primitive.native_def :[]=, function: :store, returns: Int, parameters: { i: Int, v: Int }
        end
        t = true
        a = (t ? 1 : nil)
        c = 1
        c.x = a
        c[a] = a
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=c type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #4 name=x= kind=native_def function=set_x forwarding=false return_variable=#6 @2
                              positional_parameters
                                parameter variable=#5 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=v type=Int32
                                    variable_definition #6 type=Int32
                            method_definition #7 name=[]= kind=native_def function=store forwarding=false return_variable=#10 @3
                              positional_parameters
                                parameter variable=#8 @3
                                parameter variable=#9 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #8 name=i type=Int32
                                    variable_definition #9 name=v type=Int32
                                    variable_definition #10 type=Int32
                    write @5
                      target
                        local_variable_target variable=#1 @5
                      value
                        true @5
                    write @6
                      target
                        local_variable_target variable=#2 @6
                      value
                        if @6
                          predicate
                            local_variable_read variable=#1 type=Bool @6
                          statements reachable=true
                            integer value=1 @6
                          subsequent reachable=true
                            nil @6
                    write @7
                      target
                        local_variable_target variable=#3 @7
                      value
                        integer value=1 @7
                    call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#4 @8
                      receiver
                        local_variable_read variable=#3 type=Int32 @8
                      arguments
                        argument parameter=#5 @8
                          value
                            local_variable_read variable=#2 type=Int32? @8
                      nil_argument_paths
                        nil_argument_path nil_arguments=[0] @8
                    call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#7 @9
                      receiver
                        local_variable_read variable=#3 type=Int32 @9
                      arguments
                        argument parameter=#8 @9
                          value
                            local_variable_read variable=#2 type=Int32? @9
                        argument parameter=#9 @9
                          value
                            local_variable_read variable=#2 type=Int32? @9
                      nil_argument_paths
                        nil_argument_path nil_arguments=[0] @9
                        nil_argument_path nil_arguments=[1] @9
                        nil_argument_path nil_arguments=[0, 1] @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with operator assignments whose current values and arguments may be nil" do
      let(:source) { <<~RUBY }
        class Integer
          def +(o) = o
          Primitive.native_def :-, function: :sub, returns: Int, parameters: { other: Int }
          def x = 1
          def x=(v)
            v
          end
        end
        t = true
        a = (t ? 1 : nil)
        c = 1
        c -= a
        a.x += 1
        r = (a += 1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=c type=Int32
                    variable_definition #4 name=r type=Int32
                    variable_definition #5 type=Int32?
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #6 name=+ kind=def forwarding=false return_variable=#8 @2
                              positional_parameters
                                parameter variable=#7 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #7 name=o type=Int32
                                    variable_definition #8 type=Int32
                                  body
                                    local_variable_read variable=#7 type=Int32 @2
                            method_definition #9 name=- kind=native_def function=sub forwarding=false return_variable=#11 @3
                              positional_parameters
                                parameter variable=#10 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #10 name=other type=Int32
                                    variable_definition #11 type=Int32
                            method_definition #12 name=x kind=def forwarding=false return_variable=#13 @4
                              body
                                scope @4
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #13 type=Int32
                                  body
                                    integer value=1 @4
                            method_definition #14 name=x= kind=def forwarding=false return_variable=#16 @5
                              positional_parameters
                                parameter variable=#15 @5
                              body
                                scope @5
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #15 name=v type=Int32
                                    variable_definition #16 type=Int32
                                  body
                                    local_variable_read variable=#15 type=Int32 @6
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        true @9
                    write @10
                      target
                        local_variable_target variable=#2 @10
                      value
                        if @10
                          predicate
                            local_variable_read variable=#1 type=Bool @10
                          statements reachable=true
                            integer value=1 @10
                          subsequent reachable=true
                            nil @10
                    write @11
                      target
                        local_variable_target variable=#3 @11
                      value
                        integer value=1 @11
                    write @12
                      target
                        local_variable_target variable=#3 @12
                      value
                        call name=- safe_navigation=false forwarding=false attribute_write=false callee=#9 @12
                          receiver
                            local_variable_read variable=#3 type=Int32 @12
                          arguments
                            argument parameter=#10 @12
                              value
                                local_variable_read variable=#2 type=Int32? @12
                          nil_argument_paths
                            nil_argument_path nil_arguments=[0] @12
                    statements @13
                      body
                        write @13
                          target
                            local_variable_target variable=#5 @13
                          value
                            local_variable_read variable=#2 type=Int32? @13
                        call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#14 @13
                          receiver
                            local_variable_read variable=#5 type=Int32? @13
                          arguments
                            argument parameter=#15 @13
                              value
                                call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#6 @13
                                  receiver
                                    call name=x safe_navigation=false forwarding=false attribute_write=false callee=#12 @13
                                      receiver
                                        local_variable_read variable=#5 type=Int32? @13
                                  arguments
                                    argument parameter=#7 @13
                                      value
                                        integer value=1 @13
                    write @14
                      target
                        local_variable_target variable=#4 @14
                      value
                        write @14
                          target
                            local_variable_target variable=#2 @14
                          value
                            call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#6 @14
                              receiver
                                local_variable_read variable=#2 type=Int32? @14
                              arguments
                                argument parameter=#7 @14
                                  value
                                    integer value=1 @14
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an operator assignment to an attribute" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :+, function: :add_float, returns: Float, parameters: { other: Float }
          def x = 1
          def x=(v)
            v
          end
        end
        r = (2.x += 1.5)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Float
                    variable_definition #2 type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition name=+ kind=native_def function=add_int forwarding=false return_variable=#4 @2
                              positional_parameters
                                parameter variable=#3 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #3 name=other type=Int32
                                    variable_definition #4 type=Int32
                            method_definition #5 name=+ kind=native_def function=add_float forwarding=false return_variable=#7 @3
                              positional_parameters
                                parameter variable=#6 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #6 name=other type=Float
                                    variable_definition #7 type=Float
                            method_definition #8 name=x kind=def forwarding=false return_variable=#9 @4
                              body
                                scope @4
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #9 type=Int32
                                  body
                                    integer value=1 @4
                            method_definition #10 name=x= kind=def forwarding=false return_variable=#12 @5
                              positional_parameters
                                parameter variable=#11 @5
                              body
                                scope @5
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #11 name=v type=Float
                                    variable_definition #12 type=Float
                                  body
                                    local_variable_read variable=#11 type=Float @6
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        statements @9
                          body
                            write @9
                              target
                                local_variable_target variable=#2 @9
                              value
                                integer value=2 @9
                            call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#10 @9
                              receiver
                                local_variable_read variable=#2 type=Int32 @9
                              arguments
                                argument parameter=#11 @9
                                  value
                                    call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#5 @9
                                      receiver
                                        call name=x safe_navigation=false forwarding=false attribute_write=false callee=#8 @9
                                          receiver
                                            local_variable_read variable=#2 type=Int32 @9
                                      arguments
                                        argument parameter=#6 @9
                                          value
                                            float value="1.5" @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an operator assignment to an index" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :+, function: :add_float, returns: Float, parameters: { other: Float }
          def [](i) = i
          def []=(i, v)
            v
          end
        end
        r = (2[1] += 2)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32
                    variable_definition #2 type=Int32
                    variable_definition #3 type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #4 name=+ kind=native_def function=add_int forwarding=false return_variable=#6 @2
                              positional_parameters
                                parameter variable=#5 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=other type=Int32
                                    variable_definition #6 type=Int32
                            method_definition name=+ kind=native_def function=add_float forwarding=false return_variable=#8 @3
                              positional_parameters
                                parameter variable=#7 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #7 name=other type=Float
                                    variable_definition #8 type=Float
                            method_definition #9 name=[] kind=def forwarding=false return_variable=#11 @4
                              positional_parameters
                                parameter variable=#10 @4
                              body
                                scope @4
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #10 name=i type=Int32
                                    variable_definition #11 type=Int32
                                  body
                                    local_variable_read variable=#10 type=Int32 @4
                            method_definition #12 name=[]= kind=def forwarding=false return_variable=#15 @5
                              positional_parameters
                                parameter variable=#13 @5
                                parameter variable=#14 @5
                              body
                                scope @5
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #13 name=i type=Int32
                                    variable_definition #14 name=v type=Int32
                                    variable_definition #15 type=Int32
                                  body
                                    local_variable_read variable=#14 type=Int32 @6
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        statements @9
                          body
                            write @9
                              target
                                local_variable_target variable=#2 @9
                              value
                                integer value=2 @9
                            write @9
                              target
                                local_variable_target variable=#3 @9
                              value
                                integer value=1 @9
                            call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#12 @9
                              receiver
                                local_variable_read variable=#2 type=Int32 @9
                              arguments
                                argument parameter=#13 @9
                                  value
                                    local_variable_read variable=#3 type=Int32 @9
                                argument parameter=#14 @9
                                  value
                                    call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#4 @9
                                      receiver
                                        call name=[] safe_navigation=false forwarding=false attribute_write=false callee=#9 @9
                                          receiver
                                            local_variable_read variable=#2 type=Int32 @9
                                          arguments
                                            argument parameter=#10 @9
                                              value
                                                local_variable_read variable=#3 type=Int32 @9
                                      arguments
                                        argument parameter=#5 @9
                                          value
                                            integer value=2 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with logical assignments to an attribute and to an index" do
      let(:source) { <<~RUBY }
        class Integer
          def x = nil
          def x=(v)
            v
          end
          def [](i) = i
          def []=(i, v)
            v
          end
        end
        2.x ||= 2.5
        2[1] &&= 3.5
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 type=Int32
                    variable_definition #2 type=Int32
                    variable_definition #3 type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #4 name=x kind=def forwarding=false return_variable=#5 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #5 type=nil
                                  body
                                    nil @2
                            method_definition #6 name=x= kind=def forwarding=false return_variable=#8 @3
                              positional_parameters
                                parameter variable=#7 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #7 name=v type=Float
                                    variable_definition #8 type=Float
                                  body
                                    local_variable_read variable=#7 type=Float @4
                            method_definition #9 name=[] kind=def forwarding=false return_variable=#11 @6
                              positional_parameters
                                parameter variable=#10 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #10 name=i type=Int32
                                    variable_definition #11 type=Int32
                                  body
                                    local_variable_read variable=#10 type=Int32 @6
                            method_definition #12 name=[]= kind=def forwarding=false return_variable=#15 @7
                              positional_parameters
                                parameter variable=#13 @7
                                parameter variable=#14 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #13 name=i type=Int32
                                    variable_definition #14 name=v type=Float
                                    variable_definition #15 type=Float
                                  body
                                    local_variable_read variable=#14 type=Float @8
                    statements @11
                      body
                        write @11
                          target
                            local_variable_target variable=#1 @11
                          value
                            integer value=2 @11
                        or @11
                          left
                            call name=x safe_navigation=false forwarding=false attribute_write=false callee=#4 @11
                              receiver
                                local_variable_read variable=#1 type=Int32 @11
                          right reachable=true
                            call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#6 @11
                              receiver
                                local_variable_read variable=#1 type=Int32 @11
                              arguments
                                argument parameter=#7 @11
                                  value
                                    float value="2.5" @11
                    statements @12
                      body
                        write @12
                          target
                            local_variable_target variable=#2 @12
                          value
                            integer value=2 @12
                        write @12
                          target
                            local_variable_target variable=#3 @12
                          value
                            integer value=1 @12
                        and @12
                          left
                            call name=[] safe_navigation=false forwarding=false attribute_write=false callee=#9 @12
                              receiver
                                local_variable_read variable=#2 type=Int32 @12
                              arguments
                                argument parameter=#10 @12
                                  value
                                    local_variable_read variable=#3 type=Int32 @12
                          right reachable=true
                            call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#12 @12
                              receiver
                                local_variable_read variable=#2 type=Int32 @12
                              arguments
                                argument parameter=#13 @12
                                  value
                                    local_variable_read variable=#3 type=Int32 @12
                                argument parameter=#14 @12
                                  value
                                    float value="3.5" @12
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with if expressions whose branches give nil, two integer widths, and a boolean and nil" do
      let(:source) { <<~RUBY }
        t = true
        a = if t then 1 end
        b = (t ? 1 : 2_147_483_648)
        c = (t ? true : nil)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=b type=Int64
                    variable_definition #4 name=c type=Bool?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        if @2
                          predicate
                            local_variable_read variable=#1 type=Bool @2
                          statements reachable=true
                            integer value=1 @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        if @3
                          predicate
                            local_variable_read variable=#1 type=Bool @3
                          statements reachable=true
                            integer value=1 @3
                          subsequent reachable=true
                            integer value=2147483648 @3
                    write @4
                      target
                        local_variable_target variable=#4 @4
                      value
                        if @4
                          predicate
                            local_variable_read variable=#1 type=Bool @4
                          statements reachable=true
                            true @4
                          subsequent reachable=true
                            nil @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with local variables read after an assignment in one branch, in both branches and in their own value" do
      let(:source) { <<~RUBY }
        t = true
        if t then x = 1 end
        y = x
        if t then z = 1 else z = 2 end
        w = z
        v = v
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=x type=Int32?
                    variable_definition #3 name=y type=Int32?
                    variable_definition #4 name=z type=Int32
                    variable_definition #5 name=w type=Int32
                    variable_definition #6 name=v type=nil
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    if @2
                      predicate
                        local_variable_read variable=#1 type=Bool @2
                      statements reachable=true
                        write @2
                          target
                            local_variable_target variable=#2 @2
                          value
                            integer value=1 @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        local_variable_read variable=#2 type=Int32? @3
                    if @4
                      predicate
                        local_variable_read variable=#1 type=Bool @4
                      statements reachable=true
                        write @4
                          target
                            local_variable_target variable=#4 @4
                          value
                            integer value=1 @4
                      subsequent reachable=true
                        write @4
                          target
                            local_variable_target variable=#4 @4
                          value
                            integer value=2 @4
                    write @5
                      target
                        local_variable_target variable=#5 @5
                      value
                        local_variable_read variable=#4 type=Int32 @5
                    write @6
                      target
                        local_variable_target variable=#6 @6
                      value
                        local_variable_read variable=#6 type=nil @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end
    context "with methods whose if has a branch that returns" do
      let(:source) { <<~RUBY }
        #{prelude}def f(c)
          x = if c then return 1.5 else 2.5 end
          x
        end
        def g(c)
          if c then y = 1 else return 2 end
          y
        end
        f(true)
        g(true)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    method_definition #1 name=f kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#2 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #2 name=c type=Bool
                            variable_definition #3 name=x type=Float
                            variable_definition #4 type=Float
                          body
                            write @6
                              target
                                local_variable_target variable=#3 @6
                              value
                                if @6
                                  predicate
                                    local_variable_read variable=#2 type=Bool @6
                                  statements reachable=true
                                    return target=#1 @6
                                      value
                                        float value="1.5" @6
                                  subsequent reachable=true
                                    float value="2.5" @6
                            local_variable_read variable=#3 type=Float @7
                    method_definition #5 name=g kind=def forwarding=false return_variable=#8 @9
                      positional_parameters
                        parameter variable=#6 @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=Object
                            variable_definition #6 name=c type=Bool
                            variable_definition #7 name=y type=Int32
                            variable_definition #8 type=Int32
                          body
                            if @10
                              predicate
                                local_variable_read variable=#6 type=Bool @10
                              statements reachable=true
                                write @10
                                  target
                                    local_variable_target variable=#7 @10
                                  value
                                    integer value=1 @10
                              subsequent reachable=true
                                return target=#5 @10
                                  value
                                    integer value=2 @10
                            local_variable_read variable=#7 type=Int32 @11
                    call name=f safe_navigation=false forwarding=false attribute_write=false callee=#1 @13
                      arguments
                        argument parameter=#2 @13
                          value
                            true @13
                    call name=g safe_navigation=false forwarding=false attribute_write=false callee=#5 @14
                      arguments
                        argument parameter=#6 @14
                          value
                            true @14
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with && and || whose left sides are never falsy, always nil, a boolean, and an assignment on the right" do
      let(:source) { <<~RUBY }
        t = true
        a = (1 && 2.5)
        b = (nil || 1)
        c = (t && nil)
        1 && (x = 1)
        y = x
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Float
                    variable_definition #3 name=b type=Int32
                    variable_definition #4 name=c type=Bool?
                    variable_definition #5 name=x type=Int32?
                    variable_definition #6 name=y type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        and @2
                          left
                            integer value=1 @2
                          right reachable=true
                            float value="2.5" @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        or @3
                          left
                            nil @3
                          right reachable=true
                            integer value=1 @3
                    write @4
                      target
                        local_variable_target variable=#4 @4
                      value
                        and @4
                          left
                            local_variable_read variable=#1 type=Bool @4
                          right reachable=true
                            nil @4
                    and @5
                      left
                        integer value=1 @5
                      right reachable=true
                        write @5
                          target
                            local_variable_target variable=#5 @5
                          value
                            integer value=1 @5
                    write @6
                      target
                        local_variable_target variable=#6 @6
                      value
                        local_variable_read variable=#5 type=Int32? @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a case that matches its value with === and a case without a value" do
      let(:source) { <<~RUBY }
        class Integer
          def ===(other) = true
        end
        r = case 1 when 2, 3 then 1.5 end
        t = true
        s = case when t then 1 else 2_147_483_648 end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Float?
                    variable_definition #2 name=t type=Bool
                    variable_definition #3 name=s type=Int64
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #4 name==== kind=def forwarding=false return_variable=#6 @2
                              positional_parameters
                                parameter variable=#5 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #5 name=other type=Int32
                                    variable_definition #6 type=Bool
                                  body
                                    true @2
                    write @4
                      target
                        local_variable_target variable=#1 @4
                      value
                        case @4
                          predicate
                            integer value=1 @4
                          conditions
                            when @4
                              conditions
                                call name==== safe_navigation=false forwarding=false attribute_write=false callee=#4 @4
                                  receiver
                                    integer value=2 @4
                                  arguments
                                    argument parameter=#5 @4
                                      value
                                        case_subject @4
                                call name==== safe_navigation=false forwarding=false attribute_write=false callee=#4 @4
                                  receiver
                                    integer value=3 @4
                                  arguments
                                    argument parameter=#5 @4
                                      value
                                        case_subject @4
                              statements
                                float value="1.5" @4
                    write @5
                      target
                        local_variable_target variable=#2 @5
                      value
                        true @5
                    write @6
                      target
                        local_variable_target variable=#3 @6
                      value
                        case @6
                          conditions
                            when @6
                              conditions
                                local_variable_read variable=#2 type=Bool @6
                              statements
                                integer value=1 @6
                          else_clause
                            integer value=2147483648 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with loops that end with break and a value, that skip with next, and that assign in their body" do
      let(:source) { <<~RUBY }
        t = true
        r = while t do break 1.5 end
        u = until t do next end
        while t do x = 1 end
        y = x
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=r type=Float?
                    variable_definition #3 name=u type=nil
                    variable_definition #4 name=x type=Int32?
                    variable_definition #5 name=y type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        while #6 begin_modifier=false @2
                          predicate
                            local_variable_read variable=#1 type=Bool @2
                          statements reachable=true
                            break target=#6 @2
                              value
                                float value="1.5" @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        until #7 begin_modifier=false @3
                          predicate
                            local_variable_read variable=#1 type=Bool @3
                          statements reachable=true
                            next target=#7 @3
                    while begin_modifier=false @4
                      predicate
                        local_variable_read variable=#1 type=Bool @4
                      statements reachable=true
                        write @4
                          target
                            local_variable_target variable=#4 @4
                          value
                            integer value=1 @4
                    write @5
                      target
                        local_variable_target variable=#5 @5
                      value
                        local_variable_read variable=#4 type=Int32? @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with logical assignments to an unassigned local variable and to a local variable that holds nil" do
      let(:source) { <<~RUBY }
        r = (a ||= 1)
        b = nil
        s = (b &&= 1.5)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=b type=Float?
                    variable_definition #4 name=s type=Float?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        or @1
                          left
                            local_variable_read variable=#2 type=nil @1
                          right reachable=true
                            write @1
                              target
                                local_variable_target variable=#2 @1
                              value
                                integer value=1 @1
                    write @2
                      target
                        local_variable_target variable=#3 @2
                      value
                        nil @2
                    write @3
                      target
                        local_variable_target variable=#4 @3
                      value
                        and @3
                          left
                            local_variable_read variable=#3 type=nil @3
                          right reachable=false
                            write @3
                              target
                                local_variable_target variable=#3 @3
                              value
                                float value="1.5" @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with local variables read after or-assignments to an unassigned variable and to one that may be nil" do
      let(:source) { <<~RUBY }
        t = true
        a ||= 1
        b = a
        c = (t ? 2 : nil)
        c ||= 3
        d = c
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=b type=Int32?
                    variable_definition #4 name=c type=Int32?
                    variable_definition #5 name=d type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    or @2
                      left
                        local_variable_read variable=#2 type=nil @2
                      right reachable=true
                        write @2
                          target
                            local_variable_target variable=#2 @2
                          value
                            integer value=1 @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        local_variable_read variable=#2 type=Int32? @3
                    write @4
                      target
                        local_variable_target variable=#4 @4
                      value
                        if @4
                          predicate
                            local_variable_read variable=#1 type=Bool @4
                          statements reachable=true
                            integer value=2 @4
                          subsequent reachable=true
                            nil @4
                    or @5
                      left
                        local_variable_read variable=#4 type=Int32? @5
                      right reachable=true
                        write @5
                          target
                            local_variable_target variable=#4 @5
                          value
                            integer value=3 @5
                    write @6
                      target
                        local_variable_target variable=#5 @6
                      value
                        local_variable_read variable=#4 type=Int32? @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a parameter read after its default assigns nil to it and then gives an integer" do
      let(:source) { <<~RUBY }
        #{prelude}def m(v = (v = nil; 1))
          w = v
        end
        m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    method_definition #1 name=m kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#2 @5
                          value
                            write @5
                              target
                                local_variable_target variable=#2 @5
                              value
                                nil @5
                            integer value=1 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #2 name=v type=Int32?
                            variable_definition #3 name=w type=Int32
                            variable_definition #4 type=Int32
                          body
                            write @6
                              target
                                local_variable_target variable=#3 @6
                              value
                                local_variable_read variable=#2 type=Int32 @6
                    call name=m safe_navigation=false forwarding=false attribute_write=false callee=#1 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a logical assignment to an index of a receiver that may be nil" do
      let(:source) { <<~RUBY }
        class Integer
          def [](i) = i
          def []=(i, v)
            v
          end
        end
        t = true
        a = (t ? 1 : nil)
        s = (a[0] ||= 4)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=s type=Int32
                    variable_definition #4 type=Int32?
                    variable_definition #5 type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #6 name=[] kind=def forwarding=false return_variable=#8 @2
                              positional_parameters
                                parameter variable=#7 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #7 name=i type=Int32
                                    variable_definition #8 type=Int32
                                  body
                                    local_variable_read variable=#7 type=Int32 @2
                            method_definition #9 name=[]= kind=def forwarding=false return_variable=#12 @3
                              positional_parameters
                                parameter variable=#10 @3
                                parameter variable=#11 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #10 name=i type=Int32
                                    variable_definition #11 name=v type=Int32
                                    variable_definition #12 type=Int32
                                  body
                                    local_variable_read variable=#11 type=Int32 @4
                    write @7
                      target
                        local_variable_target variable=#1 @7
                      value
                        true @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        if @8
                          predicate
                            local_variable_read variable=#1 type=Bool @8
                          statements reachable=true
                            integer value=1 @8
                          subsequent reachable=true
                            nil @8
                    write @9
                      target
                        local_variable_target variable=#3 @9
                      value
                        statements @9
                          body
                            write @9
                              target
                                local_variable_target variable=#4 @9
                              value
                                local_variable_read variable=#2 type=Int32? @9
                            write @9
                              target
                                local_variable_target variable=#5 @9
                              value
                                integer value=0 @9
                            or @9
                              left
                                call name=[] safe_navigation=false forwarding=false attribute_write=false callee=#6 @9
                                  receiver
                                    local_variable_read variable=#4 type=Int32? @9
                                  arguments
                                    argument parameter=#7 @9
                                      value
                                        local_variable_read variable=#5 type=Int32 @9
                              right reachable=false
                                call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#9 @9
                                  receiver
                                    local_variable_read variable=#4 type=Int32? @9
                                  arguments
                                    argument parameter=#10 @9
                                      value
                                        local_variable_read variable=#5 type=Int32 @9
                                    argument parameter=#11 @9
                                      value
                                        integer value=4 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with logical assignments to an attribute and to an index whose values are used" do
      let(:source) { <<~RUBY }
        class Integer
          def x = nil
          def x=(v)
            v
          end
          def [](i) = 1
          def []=(i, v)
            v
          end
        end
        r = (2.x ||= 1.5)
        s = (2.x &&= 1.5)
        t = (2[0] ||= 2_147_483_648)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Float
                    variable_definition #2 name=s type=Float?
                    variable_definition #3 name=t type=Int64
                    variable_definition #4 type=Int32
                    variable_definition #5 type=Int32
                    variable_definition #6 type=Int32
                    variable_definition #7 type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #8 name=x kind=def forwarding=false return_variable=#9 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #9 type=nil
                                  body
                                    nil @2
                            method_definition #10 name=x= kind=def forwarding=false return_variable=#12 @3
                              positional_parameters
                                parameter variable=#11 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #11 name=v type=Float
                                    variable_definition #12 type=Float
                                  body
                                    local_variable_read variable=#11 type=Float @4
                            method_definition #13 name=[] kind=def forwarding=false return_variable=#15 @6
                              positional_parameters
                                parameter variable=#14 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #14 name=i type=Int32
                                    variable_definition #15 type=Int32
                                  body
                                    integer value=1 @6
                            method_definition #16 name=[]= kind=def forwarding=false return_variable=#19 @7
                              positional_parameters
                                parameter variable=#17 @7
                                parameter variable=#18 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #17 name=i type=Int32
                                    variable_definition #18 name=v type=Int64
                                    variable_definition #19 type=Int64
                                  body
                                    local_variable_read variable=#18 type=Int64 @8
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        statements @11
                          body
                            write @11
                              target
                                local_variable_target variable=#4 @11
                              value
                                integer value=2 @11
                            or @11
                              left
                                call name=x safe_navigation=false forwarding=false attribute_write=false callee=#8 @11
                                  receiver
                                    local_variable_read variable=#4 type=Int32 @11
                              right reachable=true
                                call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#10 @11
                                  receiver
                                    local_variable_read variable=#4 type=Int32 @11
                                  arguments
                                    argument parameter=#11 @11
                                      value
                                        float value="1.5" @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        statements @12
                          body
                            write @12
                              target
                                local_variable_target variable=#5 @12
                              value
                                integer value=2 @12
                            and @12
                              left
                                call name=x safe_navigation=false forwarding=false attribute_write=false callee=#8 @12
                                  receiver
                                    local_variable_read variable=#5 type=Int32 @12
                              right reachable=false
                                call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#10 @12
                                  receiver
                                    local_variable_read variable=#5 type=Int32 @12
                                  arguments
                                    argument parameter=#11 @12
                                      value
                                        float value="1.5" @12
                    write @13
                      target
                        local_variable_target variable=#3 @13
                      value
                        statements @13
                          body
                            write @13
                              target
                                local_variable_target variable=#6 @13
                              value
                                integer value=2 @13
                            write @13
                              target
                                local_variable_target variable=#7 @13
                              value
                                integer value=0 @13
                            or @13
                              left
                                call name=[] safe_navigation=false forwarding=false attribute_write=false callee=#13 @13
                                  receiver
                                    local_variable_read variable=#6 type=Int32 @13
                                  arguments
                                    argument parameter=#14 @13
                                      value
                                        local_variable_read variable=#7 type=Int32 @13
                              right reachable=false
                                call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#16 @13
                                  receiver
                                    local_variable_read variable=#6 type=Int32 @13
                                  arguments
                                    argument parameter=#17 @13
                                      value
                                        local_variable_read variable=#7 type=Int32 @13
                                    argument parameter=#18 @13
                                      value
                                        integer value=2147483648 @13
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls on a receiver that may be nil of a method NilClass defines and of a method it does not" do
      let(:source) { <<~RUBY }
        class NilClass
          def m = nil
        end
        class Integer
          def m = 1
          def n = 2.5
        end
        t = true
        a = (t ? 1 : nil)
        r = a.m
        s = a.n
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=r type=Int32?
                    variable_definition #4 name=s type=Float
                  body
                    class @1
                      constant_path
                        constant_read name=NilClass qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:NilClass>
                          body
                            method_definition #5 name=m kind=def forwarding=false return_variable=#6 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=nil
                                    variable_definition #6 type=nil
                                  body
                                    nil @2
                    class @4
                      constant_path
                        constant_read name=Integer qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #7 name=m kind=def forwarding=false return_variable=#8 @5
                              body
                                scope @5
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #8 type=Int32
                                  body
                                    integer value=1 @5
                            method_definition #9 name=n kind=def forwarding=false return_variable=#10 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #10 type=Float
                                  body
                                    float value="2.5" @6
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        true @8
                    write @9
                      target
                        local_variable_target variable=#2 @9
                      value
                        if @9
                          predicate
                            local_variable_read variable=#1 type=Bool @9
                          statements reachable=true
                            integer value=1 @9
                          subsequent reachable=true
                            nil @9
                    write @10
                      target
                        local_variable_target variable=#3 @10
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#7 nil_callee=#5 @10
                          receiver
                            local_variable_read variable=#2 type=Int32? @10
                    write @11
                      target
                        local_variable_target variable=#4 @11
                      value
                        call name=n safe_navigation=false forwarding=false attribute_write=false callee=#9 @11
                          receiver
                            local_variable_read variable=#2 type=Int32? @11
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with safe navigation calls on a receiver that may be nil, on an integer and on nil" do
      let(:source) { <<~RUBY }
        class Integer
          def m(v) = v
        end
        t = true
        a = (t ? 1 : nil)
        r = a&.m(x = 2.5)
        y = x
        s = 1&.m(1.5)
        u = nil&.m(1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=r type=Float?
                    variable_definition #4 name=x type=Float?
                    variable_definition #5 name=y type=Float?
                    variable_definition #6 name=s type=Float
                    variable_definition #7 name=u type=nil
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #8 name=m kind=def forwarding=false return_variable=#10 @2
                              positional_parameters
                                parameter variable=#9 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #9 name=v type=Float
                                    variable_definition #10 type=Float
                                  body
                                    local_variable_read variable=#9 type=Float @2
                    write @4
                      target
                        local_variable_target variable=#1 @4
                      value
                        true @4
                    write @5
                      target
                        local_variable_target variable=#2 @5
                      value
                        if @5
                          predicate
                            local_variable_read variable=#1 type=Bool @5
                          statements reachable=true
                            integer value=1 @5
                          subsequent reachable=true
                            nil @5
                    write @6
                      target
                        local_variable_target variable=#3 @6
                      value
                        call name=m safe_navigation=true forwarding=false attribute_write=false callee=#8 @6
                          receiver
                            local_variable_read variable=#2 type=Int32? @6
                          arguments reachable=true
                            argument parameter=#9 @6
                              value
                                write @6
                                  target
                                    local_variable_target variable=#4 @6
                                  value
                                    float value="2.5" @6
                    write @7
                      target
                        local_variable_target variable=#5 @7
                      value
                        local_variable_read variable=#4 type=Float? @7
                    write @8
                      target
                        local_variable_target variable=#6 @8
                      value
                        call name=m safe_navigation=true forwarding=false attribute_write=false callee=#8 @8
                          receiver
                            integer value=1 @8
                          arguments reachable=true
                            argument parameter=#9 @8
                              value
                                float value="1.5" @8
                    write @9
                      target
                        local_variable_target variable=#7 @9
                      value
                        call name=m safe_navigation=true forwarding=false attribute_write=false @9
                          receiver
                            nil @9
                          arguments reachable=false
                            argument @9
                              value
                                integer value=1 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with safe navigation assignments to an attribute of a receiver that may be nil and of nil" do
      let(:source) { <<~RUBY }
        class Integer
          def x = 1
          def x=(v)
            v
          end
          def +(o) = o
        end
        t = true
        a = (t ? 1 : nil)
        r = (a&.x = 2)
        w = (a&.x += 1)
        s = (a&.x ||= 3)
        u = (nil&.x = (y = 4))
        z = y
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=r type=Int32?
                    variable_definition #4 name=w type=Int32?
                    variable_definition #5 name=s type=Int32?
                    variable_definition #6 name=u type=nil
                    variable_definition #7 name=y type=Int32?
                    variable_definition #8 name=z type=Int32?
                    variable_definition #9 type=Int32?
                    variable_definition #10 type=Int32?
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #11 name=x kind=def forwarding=false return_variable=#12 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #12 type=Int32
                                  body
                                    integer value=1 @2
                            method_definition #13 name=x= kind=def forwarding=false return_variable=#15 @3
                              positional_parameters
                                parameter variable=#14 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #14 name=v type=Int32
                                    variable_definition #15 type=Int32
                                  body
                                    local_variable_read variable=#14 type=Int32 @4
                            method_definition #16 name=+ kind=def forwarding=false return_variable=#18 @6
                              positional_parameters
                                parameter variable=#17 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #17 name=o type=Int32
                                    variable_definition #18 type=Int32
                                  body
                                    local_variable_read variable=#17 type=Int32 @6
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        true @8
                    write @9
                      target
                        local_variable_target variable=#2 @9
                      value
                        if @9
                          predicate
                            local_variable_read variable=#1 type=Bool @9
                          statements reachable=true
                            integer value=1 @9
                          subsequent reachable=true
                            nil @9
                    write @10
                      target
                        local_variable_target variable=#3 @10
                      value
                        call name=x= safe_navigation=true forwarding=false attribute_write=true callee=#13 @10
                          receiver
                            local_variable_read variable=#2 type=Int32? @10
                          arguments reachable=true
                            argument parameter=#14 @10
                              value
                                integer value=2 @10
                    write @11
                      target
                        local_variable_target variable=#4 @11
                      value
                        statements @11
                          body
                            write @11
                              target
                                local_variable_target variable=#9 @11
                              value
                                local_variable_read variable=#2 type=Int32? @11
                            call name=x= safe_navigation=true forwarding=false attribute_write=true callee=#13 @11
                              receiver
                                local_variable_read variable=#9 type=Int32? @11
                              arguments reachable=true
                                argument parameter=#14 @11
                                  value
                                    call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#16 @11
                                      receiver
                                        call name=x safe_navigation=false forwarding=false attribute_write=false callee=#11 @11
                                          receiver
                                            local_variable_read variable=#9 type=Int32? @11
                                      arguments
                                        argument parameter=#17 @11
                                          value
                                            integer value=1 @11
                    write @12
                      target
                        local_variable_target variable=#5 @12
                      value
                        statements @12
                          body
                            write @12
                              target
                                local_variable_target variable=#10 @12
                              value
                                local_variable_read variable=#2 type=Int32? @12
                            or @12
                              left
                                call name=x safe_navigation=true forwarding=false attribute_write=false callee=#11 @12
                                  receiver
                                    local_variable_read variable=#10 type=Int32? @12
                              right reachable=true
                                call name=x= safe_navigation=true forwarding=false attribute_write=true callee=#13 @12
                                  receiver
                                    local_variable_read variable=#10 type=Int32? @12
                                  arguments reachable=true
                                    argument parameter=#14 @12
                                      value
                                        integer value=3 @12
                    write @13
                      target
                        local_variable_target variable=#6 @13
                      value
                        call name=x= safe_navigation=true forwarding=false attribute_write=true @13
                          receiver
                            nil @13
                          arguments reachable=false
                            argument @13
                              value
                                write @13
                                  target
                                    local_variable_target variable=#7 @13
                                  value
                                    integer value=4 @13
                    write @14
                      target
                        local_variable_target variable=#8 @14
                      value
                        local_variable_read variable=#7 type=Int32? @14
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a method with an integer and with integers of two widths that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}def f(v) = v
        t = true
        a = (t ? 1 : nil)
        b = (t ? 2_147_483_648 : nil)
        f(1)
        f(a)
        f(b)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=b type=Int64?
                  body
        #{prelude_classes}
                    method_definition #4 name=f kind=def forwarding=false return_variable=#6 @5
                      positional_parameters
                        parameter variable=#5 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 name=v type=Int64?
                            variable_definition #6 type=Int64?
                          body
                            local_variable_read variable=#5 type=Int64? @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        true @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        if @7
                          predicate
                            local_variable_read variable=#1 type=Bool @7
                          statements reachable=true
                            integer value=1 @7
                          subsequent reachable=true
                            nil @7
                    write @8
                      target
                        local_variable_target variable=#3 @8
                      value
                        if @8
                          predicate
                            local_variable_read variable=#1 type=Bool @8
                          statements reachable=true
                            integer value=2147483648 @8
                          subsequent reachable=true
                            nil @8
                    call name=f safe_navigation=false forwarding=false attribute_write=false callee=#4 @9
                      arguments
                        argument parameter=#5 @9
                          value
                            integer value=1 @9
                    call name=f safe_navigation=false forwarding=false attribute_write=false callee=#4 @10
                      arguments
                        argument parameter=#5 @10
                          value
                            local_variable_read variable=#2 type=Int32? @10
                    call name=f safe_navigation=false forwarding=false attribute_write=false callee=#4 @11
                      arguments
                        argument parameter=#5 @11
                          value
                            local_variable_read variable=#3 type=Int64? @11
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a method in a loop with a local variable that holds nil and then an integer" do
      let(:source) { <<~RUBY }
        #{prelude}def f(v) = v
        x = nil
        t = true
        while t
          f(x)
          x = 1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Int32?
                    variable_definition #2 name=t type=Bool
                  body
        #{prelude_classes}
                    method_definition #3 name=f kind=def forwarding=false return_variable=#5 @5
                      positional_parameters
                        parameter variable=#4 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 name=v type=Int32?
                            variable_definition #5 type=Int32?
                          body
                            local_variable_read variable=#4 type=Int32? @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        nil @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        true @7
                    while begin_modifier=false @8
                      predicate
                        local_variable_read variable=#2 type=Bool @8
                      statements reachable=true
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#3 @9
                          arguments
                            argument parameter=#4 @9
                              value
                                local_variable_read variable=#1 type=Int32? @9
                        write @10
                          target
                            local_variable_target variable=#1 @10
                          value
                            integer value=1 @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of native methods with an argument that may be nil, one with a row for nil and one without" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :add, function: :add_nil, returns: nil, parameters: { other: nil }
          Primitive.native_def :sub, function: :sub_int, returns: Int, parameters: { other: Int }
        end
        t = true
        a = (t ? 1 : nil)
        r = 2.add(a)
        s = 2.sub(a)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=r type=Int32?
                    variable_definition #4 name=s type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #5 name=add kind=native_def function=add_int forwarding=false return_variable=#7 @2
                              positional_parameters
                                parameter variable=#6 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #6 name=other type=Int32
                                    variable_definition #7 type=Int32
                            method_definition #8 name=add kind=native_def function=add_nil forwarding=false return_variable=#10 @3
                              positional_parameters
                                parameter variable=#9 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #9 name=other type=nil
                                    variable_definition #10 type=nil
                            method_definition #11 name=sub kind=native_def function=sub_int forwarding=false return_variable=#13 @4
                              positional_parameters
                                parameter variable=#12 @4
                              body
                                scope @4
                                  variables
                                    variable_definition name=self
                                    variable_definition #12 name=other type=Int32
                                    variable_definition #13 type=Int32
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        true @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        if @7
                          predicate
                            local_variable_read variable=#1 type=Bool @7
                          statements reachable=true
                            integer value=1 @7
                          subsequent reachable=true
                            nil @7
                    write @8
                      target
                        local_variable_target variable=#3 @8
                      value
                        call name=add safe_navigation=false forwarding=false attribute_write=false callee=#5 @8
                          receiver
                            integer value=2 @8
                          arguments
                            argument parameter=#6 @8
                              value
                                local_variable_read variable=#2 type=Int32? @8
                          nil_argument_paths
                            nil_argument_path nil_arguments=[0] callee=#8 @8
                    write @9
                      target
                        local_variable_target variable=#4 @9
                      value
                        call name=sub safe_navigation=false forwarding=false attribute_write=false callee=#11 @9
                          receiver
                            integer value=2 @9
                          arguments
                            argument parameter=#12 @9
                              value
                                local_variable_read variable=#2 type=Int32? @9
                          nil_argument_paths
                            nil_argument_path nil_arguments=[0] @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call of a native method with two arguments that may be nil and a row for nil in the first" do
      let(:source) { <<~RUBY }
        class Integer
          Primitive.native_def :pair, function: :pair_int, returns: Int, parameters: { x: Int, y: Int }
          Primitive.native_def :pair, function: :pair_nil, returns: Int, parameters: { x: nil, y: Int }
        end
        t = true
        a = (t ? 1 : nil)
        r = 2.pair(a, a)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=r type=Int32
                  body
                    class @1
                      constant_path
                        constant_read name=Integer qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #4 name=pair kind=native_def function=pair_int forwarding=false return_variable=#7 @2
                              positional_parameters
                                parameter variable=#5 @2
                                parameter variable=#6 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=x type=Int32
                                    variable_definition #6 name=y type=Int32
                                    variable_definition #7 type=Int32
                            method_definition #8 name=pair kind=native_def function=pair_nil forwarding=false return_variable=#11 @3
                              positional_parameters
                                parameter variable=#9 @3
                                parameter variable=#10 @3
                              body
                                scope @3
                                  variables
                                    variable_definition name=self
                                    variable_definition #9 name=x type=nil
                                    variable_definition #10 name=y type=Int32
                                    variable_definition #11 type=Int32
                    write @5
                      target
                        local_variable_target variable=#1 @5
                      value
                        true @5
                    write @6
                      target
                        local_variable_target variable=#2 @6
                      value
                        if @6
                          predicate
                            local_variable_read variable=#1 type=Bool @6
                          statements reachable=true
                            integer value=1 @6
                          subsequent reachable=true
                            nil @6
                    write @7
                      target
                        local_variable_target variable=#3 @7
                      value
                        call name=pair safe_navigation=false forwarding=false attribute_write=false callee=#4 @7
                          receiver
                            integer value=2 @7
                          arguments
                            argument parameter=#5 @7
                              value
                                local_variable_read variable=#2 type=Int32? @7
                            argument parameter=#6 @7
                              value
                                local_variable_read variable=#2 type=Int32? @7
                          nil_argument_paths
                            nil_argument_path nil_arguments=[0] callee=#8 @7
                            nil_argument_path nil_arguments=[1] @7
                            nil_argument_path nil_arguments=[0, 1] @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with local variables read after an assignment of an integer, of nil and in a modifier if" do
      let(:source) { <<~RUBY }
        t = true
        x = 1
        y = x
        x = nil
        z = x
        u = 1 if t
        v = u
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=x type=Int32?
                    variable_definition #3 name=y type=Int32
                    variable_definition #4 name=z type=nil
                    variable_definition #5 name=u type=Int32?
                    variable_definition #6 name=v type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        integer value=1 @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        local_variable_read variable=#2 type=Int32 @3
                    write @4
                      target
                        local_variable_target variable=#2 @4
                      value
                        nil @4
                    write @5
                      target
                        local_variable_target variable=#4 @5
                      value
                        local_variable_read variable=#2 type=nil @5
                    if @6
                      predicate
                        local_variable_read variable=#1 type=Bool @6
                      statements reachable=true
                        write @6
                          target
                            local_variable_target variable=#5 @6
                          value
                            integer value=1 @6
                    write @7
                      target
                        local_variable_target variable=#6 @7
                      value
                        local_variable_read variable=#5 type=Int32? @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a local variable assigned in the condition of a when and read in its body and after the case" do
      let(:source) { <<~RUBY }
        t = true
        case t
        when (x = 1) then y = x
        end
        z = x
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=x type=Int32
                    variable_definition #3 name=y type=Int32
                    variable_definition #4 name=z type=Int32
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    case @2
                      predicate
                        local_variable_read variable=#1 type=Bool @2
                      conditions
                        when @3
                          conditions
                            call name==== safe_navigation=false forwarding=false attribute_write=false @3
                              receiver
                                statements @3
                                  body
                                    write @3
                                      target
                                        local_variable_target variable=#2 @3
                                      value
                                        integer value=1 @3
                              arguments
                                argument @3
                                  value
                                    case_subject @3
                          statements
                            write @3
                              target
                                local_variable_target variable=#3 @3
                              value
                                local_variable_read variable=#2 type=Int32 @3
                    write @5
                      target
                        local_variable_target variable=#4 @5
                      value
                        local_variable_read variable=#2 type=Int32 @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with local variables read in and after loops that assign, break and skip with next" do
      let(:source) { <<~RUBY }
        t = true
        x = nil
        while t
          y = x
          x = 1
        end
        z = x
        p = nil
        while t
          p = 1
          break
        end
        q = p
        r = 1
        while t
          r = nil
          next
        end
        s = r
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=x type=Int32?
                    variable_definition #3 name=y type=Int32?
                    variable_definition #4 name=z type=Int32?
                    variable_definition #5 name=p type=Int32?
                    variable_definition #6 name=q type=Int32?
                    variable_definition #7 name=r type=Int32?
                    variable_definition #8 name=s type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        nil @2
                    while begin_modifier=false @3
                      predicate
                        local_variable_read variable=#1 type=Bool @3
                      statements reachable=true
                        write @4
                          target
                            local_variable_target variable=#3 @4
                          value
                            local_variable_read variable=#2 type=Int32? @4
                        write @5
                          target
                            local_variable_target variable=#2 @5
                          value
                            integer value=1 @5
                    write @7
                      target
                        local_variable_target variable=#4 @7
                      value
                        local_variable_read variable=#2 type=Int32? @7
                    write @8
                      target
                        local_variable_target variable=#5 @8
                      value
                        nil @8
                    while #9 begin_modifier=false @9
                      predicate
                        local_variable_read variable=#1 type=Bool @9
                      statements reachable=true
                        write @10
                          target
                            local_variable_target variable=#5 @10
                          value
                            integer value=1 @10
                        break target=#9 @11
                    write @13
                      target
                        local_variable_target variable=#6 @13
                      value
                        local_variable_read variable=#5 type=Int32? @13
                    write @14
                      target
                        local_variable_target variable=#7 @14
                      value
                        integer value=1 @14
                    while #10 begin_modifier=false @15
                      predicate
                        local_variable_read variable=#1 type=Bool @15
                      statements reachable=true
                        write @16
                          target
                            local_variable_target variable=#7 @16
                          value
                            nil @16
                        next target=#10 @17
                    write @19
                      target
                        local_variable_target variable=#8 @19
                      value
                        local_variable_read variable=#7 type=Int32? @19
      TEXT

      it { is_expected.to eq(expected_text) }
    end
    context "with local variables read after && and || whose right sides assign nil and then break" do
      let(:source) { <<~RUBY }
        t = true
        x = 1
        while t
          t && (x = nil; break)
          y = x
          t || (x = nil; break)
          z = x
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=x type=Int32?
                    variable_definition #3 name=y type=Int32
                    variable_definition #4 name=z type=Int32
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        integer value=1 @2
                    while #5 begin_modifier=false @3
                      predicate
                        local_variable_read variable=#1 type=Bool @3
                      statements reachable=true
                        and @4
                          left
                            local_variable_read variable=#1 type=Bool @4
                          right reachable=true
                            write @4
                              target
                                local_variable_target variable=#2 @4
                              value
                                nil @4
                            break target=#5 @4
                        write @5
                          target
                            local_variable_target variable=#3 @5
                          value
                            local_variable_read variable=#2 type=Int32 @5
                        or @6
                          left
                            local_variable_read variable=#1 type=Bool @6
                          right reachable=true
                            write @6
                              target
                                local_variable_target variable=#2 @6
                              value
                                nil @6
                            break target=#5 @6
                        write @7
                          target
                            local_variable_target variable=#4 @7
                          value
                            local_variable_read variable=#2 type=Int32 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a local variable read after an && whose right side returns and then assigns nil" do
      let(:source) { <<~RUBY }
        #{prelude}def m(t)
          x = 1
          t && (return 0; x = nil)
          y = x
        end
        m(true)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    method_definition #1 name=m kind=def forwarding=false return_variable=#5 @5
                      positional_parameters
                        parameter variable=#2 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #2 name=t type=Bool
                            variable_definition #3 name=x type=Int32?
                            variable_definition #4 name=y type=Int32
                            variable_definition #5 type=Int32
                          body
                            write @6
                              target
                                local_variable_target variable=#3 @6
                              value
                                integer value=1 @6
                            and @7
                              left
                                local_variable_read variable=#2 type=Bool @7
                              right reachable=true
                                return target=#1 @7
                                  value
                                    integer value=0 @7
                                write @7
                                  target
                                    local_variable_target variable=#3 @7
                                  value
                                    nil @7
                            write @8
                              target
                                local_variable_target variable=#4 @8
                              value
                                local_variable_read variable=#3 type=Int32 @8
                    call name=m safe_navigation=false forwarding=false attribute_write=false callee=#1 @10
                      arguments
                        argument parameter=#2 @10
                          value
                            true @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a local variable read after an if whose condition assigns nil and whose branches both return" do
      let(:source) { <<~RUBY }
        #{prelude}def n(t)
          x = 1
          if (x = nil; t) then return 0 else return 1 end
          y = x
        end
        n(true)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    method_definition #1 name=n kind=def forwarding=false return_variable=#5 @5
                      positional_parameters
                        parameter variable=#2 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #2 name=t type=Bool
                            variable_definition #3 name=x type=Int32?
                            variable_definition #4 name=y type=Int32
                            variable_definition #5 type=Int32
                          body
                            write @6
                              target
                                local_variable_target variable=#3 @6
                              value
                                integer value=1 @6
                            if @7
                              predicate
                                write @7
                                  target
                                    local_variable_target variable=#3 @7
                                  value
                                    nil @7
                                local_variable_read variable=#2 type=Bool @7
                              statements reachable=true
                                return target=#1 @7
                                  value
                                    integer value=0 @7
                              subsequent reachable=true
                                return target=#1 @7
                                  value
                                    integer value=1 @7
                            write @8
                              target
                                local_variable_target variable=#4 @8
                              value
                                local_variable_read variable=#3 type=Int32 @8
                    call name=n safe_navigation=false forwarding=false attribute_write=false callee=#1 @10
                      arguments
                        argument parameter=#2 @10
                          value
                            true @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that returns nil after an if whose branches both return an integer" do
      let(:source) { <<~RUBY }
        #{prelude}def k(v)
          if v then return 1 else return 2 end
          return nil
        end
        s = k(3)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=s type=Int32?
                  body
        #{prelude_classes}
                    method_definition #2 name=k kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=v type=Int32
                            variable_definition #4 type=Int32?
                          body
                            if @6
                              predicate
                                local_variable_read variable=#3 type=Int32 @6
                              statements reachable=true
                                return target=#2 @6
                                  value
                                    integer value=1 @6
                              subsequent reachable=false
                                return target=#2 @6
                                  value
                                    integer value=2 @6
                            return target=#2 @7
                              value
                                nil @7
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#2 @9
                          arguments
                            argument parameter=#3 @9
                              value
                                integer value=3 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end
    context "with a local variable assigned a value that never ends and then read" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          y = (return 1; 2)
          z = y
        end
        r = m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32
                  body
        #{prelude_classes}
                    method_definition #2 name=m kind=def forwarding=false return_variable=#5 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=y type=nil
                            variable_definition #4 name=z type=nil
                            variable_definition #5 type=Int32
                          body
                            write @6
                              target
                                local_variable_target variable=#3 @6
                              value
                                return target=#2 @6
                                  value
                                    integer value=1 @6
                                integer value=2 @6
                            write @7
                              target
                                local_variable_target variable=#4 @7
                              value
                                local_variable_read variable=#3 type=nil @7
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#2 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call that passes an argument that never ends" do
      let(:source) { <<~RUBY }
        #{prelude}def k(v) = v
        t = true
        while t
          k((break; 2))
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                  body
        #{prelude_classes}
                    method_definition #2 name=k kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=v type=nil
                            variable_definition #4 type=nil
                          body
                            local_variable_read variable=#3 type=nil @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        true @6
                    while #5 begin_modifier=false @7
                      predicate
                        local_variable_read variable=#1 type=Bool @7
                      statements reachable=true
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#2 @8
                          arguments
                            argument parameter=#3 @8
                              value
                                statements @8
                                  body
                                    break target=#5 @8
                                    integer value=2 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that returns a value that never ends" do
      let(:source) { <<~RUBY }
        #{prelude}def m = (return (return 1; 2))
        r = m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32?
                  body
        #{prelude_classes}
                    method_definition #2 name=m kind=def forwarding=false return_variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 type=Int32?
                          body
                            return target=#2 @5
                              value
                                return target=#2 @5
                                  value
                                    integer value=1 @5
                                integer value=2 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#2 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a parameter whose default value never ends and that is read in the body" do
      let(:source) { <<~RUBY }
        #{prelude}def m(v = (return 1; 2)) = v
        r = m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32?
                  body
        #{prelude_classes}
                    method_definition #2 name=m kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#3 @5
                          value
                            return target=#2 @5
                              value
                                integer value=1 @5
                            integer value=2 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=v type=nil
                            variable_definition #4 type=Int32?
                          body
                            local_variable_read variable=#3 type=nil @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#2 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method whose body ends with an if whose branches both return an integer" do
      let(:source) { <<~RUBY }
        #{prelude}def m(t)
          if t then return 1 else return 2 end
        end
        r = m(true)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32
                  body
        #{prelude_classes}
                    method_definition #2 name=m kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 name=t type=Bool
                            variable_definition #4 type=Int32
                          body
                            if @6
                              predicate
                                local_variable_read variable=#3 type=Bool @6
                              statements reachable=true
                                return target=#2 @6
                                  value
                                    integer value=1 @6
                              subsequent reachable=true
                                return target=#2 @6
                                  value
                                    integer value=2 @6
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#2 @8
                          arguments
                            argument parameter=#3 @8
                              value
                                true @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with ifs and a while whose conditions are an integer and nil" do
      let(:source) { <<~RUBY }
        x = 1
        y = if x then 1 end
        if x then u = 1 end
        v = u
        z = nil
        w = if z then nil else 3 end
        p = nil
        while x
          p = 1
          break
        end
        q = p
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Int32
                    variable_definition #2 name=y type=Int32?
                    variable_definition #3 name=u type=Int32?
                    variable_definition #4 name=v type=Int32?
                    variable_definition #5 name=z type=nil
                    variable_definition #6 name=w type=Int32?
                    variable_definition #7 name=p type=Int32?
                    variable_definition #8 name=q type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        if @2
                          predicate
                            local_variable_read variable=#1 type=Int32 @2
                          statements reachable=true
                            integer value=1 @2
                    if @3
                      predicate
                        local_variable_read variable=#1 type=Int32 @3
                      statements reachable=true
                        write @3
                          target
                            local_variable_target variable=#3 @3
                          value
                            integer value=1 @3
                    write @4
                      target
                        local_variable_target variable=#4 @4
                      value
                        local_variable_read variable=#3 type=Int32? @4
                    write @5
                      target
                        local_variable_target variable=#5 @5
                      value
                        nil @5
                    write @6
                      target
                        local_variable_target variable=#6 @6
                      value
                        if @6
                          predicate
                            local_variable_read variable=#5 type=nil @6
                          statements reachable=false
                            nil @6
                          subsequent reachable=true
                            integer value=3 @6
                    write @7
                      target
                        local_variable_target variable=#7 @7
                      value
                        nil @7
                    while #9 begin_modifier=false @8
                      predicate
                        local_variable_read variable=#1 type=Int32 @8
                      statements reachable=true
                        write @9
                          target
                            local_variable_target variable=#7 @9
                          value
                            integer value=1 @9
                        break target=#9 @10
                    write @12
                      target
                        local_variable_target variable=#8 @12
                      value
                        local_variable_read variable=#7 type=Int32? @12
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with && whose left sides are nil and true" do
      let(:source) { <<~RUBY }
        x = nil
        y = x && 2.5
        h = true && false
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=nil
                    variable_definition #2 name=y type=Float?
                    variable_definition #3 name=h type=Bool
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        nil @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        and @2
                          left
                            local_variable_read variable=#1 type=nil @2
                          right reachable=false
                            float value="2.5" @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        and @3
                          left
                            true @3
                          right reachable=true
                            false @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a while whose body breaks in the else of an if whose condition is an integer" do
      let(:source) { <<~RUBY }
        t = true
        x = 1
        r = while t
          if x then t = false else break 2.5 end
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=x type=Int32
                    variable_definition #3 name=r type=Float?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    write @2
                      target
                        local_variable_target variable=#2 @2
                      value
                        integer value=1 @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        while #4 begin_modifier=false @3
                          predicate
                            local_variable_read variable=#1 type=Bool @3
                          statements reachable=true
                            if @4
                              predicate
                                local_variable_read variable=#2 type=Int32 @4
                              statements reachable=true
                                write @4
                                  target
                                    local_variable_target variable=#1 @4
                                  value
                                    false @4
                              subsequent reachable=false
                                break target=#4 @4
                                  value
                                    float value="2.5" @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a while whose condition is true and an if whose condition is false" do
      let(:source) { <<~RUBY }
        x = nil
        while true do x = 1; break end
        y = x
        if false then u = nil else u = 2 end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Int32?
                    variable_definition #2 name=y type=Int32?
                    variable_definition #3 name=u type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        nil @1
                    while #4 begin_modifier=false @2
                      predicate
                        true @2
                      statements reachable=true
                        write @2
                          target
                            local_variable_target variable=#1 @2
                          value
                            integer value=1 @2
                        break target=#4 @2
                    write @3
                      target
                        local_variable_target variable=#2 @3
                      value
                        local_variable_read variable=#1 type=Int32? @3
                    if @4
                      predicate
                        false @4
                      statements reachable=false
                        write @4
                          target
                            local_variable_target variable=#3 @4
                          value
                            nil @4
                      subsequent reachable=true
                        write @4
                          target
                            local_variable_target variable=#3 @4
                          value
                            integer value=2 @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a safe navigation call on nil whose argument assigns a local variable read after it" do
      let(:source) { <<~RUBY }
        n = nil
        n&.m(u = 1)
        v = u
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=n type=nil
                    variable_definition #2 name=u type=Int32?
                    variable_definition #3 name=v type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        nil @1
                    call name=m safe_navigation=true forwarding=false attribute_write=false @2
                      receiver
                        local_variable_read variable=#1 type=nil @2
                      arguments reachable=false
                        argument @2
                          value
                            write @2
                              target
                                local_variable_target variable=#2 @2
                              value
                                integer value=1 @2
                    write @3
                      target
                        local_variable_target variable=#3 @3
                      value
                        local_variable_read variable=#2 type=Int32? @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an if, a while and an && whose conditions are empty parentheses" do
      let(:source) { <<~RUBY }
        if () then b = 1 else c = 2 end
        while ()
          d = 1
        end
        x = (() && 2.5)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=b type=Int32
                    variable_definition #2 name=c type=Int32
                    variable_definition #3 name=d type=Int32
                    variable_definition #4 name=x type=Float?
                  body
                    if @1
                      statements reachable=false
                        write @1
                          target
                            local_variable_target variable=#1 @1
                          value
                            integer value=1 @1
                      subsequent reachable=true
                        write @1
                          target
                            local_variable_target variable=#2 @1
                          value
                            integer value=2 @1
                    while begin_modifier=false @2
                      statements reachable=false
                        write @3
                          target
                            local_variable_target variable=#3 @3
                          value
                            integer value=1 @3
                    write @5
                      target
                        local_variable_target variable=#4 @5
                      value
                        and @5
                          right reachable=false
                            float value="2.5" @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call on a constant that the parent of the class around the read defines" do
      let(:source) { <<~RUBY }
        #{prelude}class P
          class K
            def self.v = 1
          end
        end
        class Foo < P
          def self.m = K.v
        end
        r = Foo.m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=P qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:P>
                          body
                            class @6
                              constant_path
                                constant_read name=K qualified=false @6
                              body
                                scope @6
                                  variables
                                    variable_definition #2 name=self type=#<Class:P::K>
                                  body
                                    method_definition #3 name=v kind=def forwarding=false return_variable=#4 @7
                                      receiver
                                        local_variable_read variable=#2 @7
                                      body
                                        scope @7
                                          variables
                                            variable_definition name=self type=#<Class:P::K>
                                            variable_definition #4 type=Int32
                                          body
                                            integer value=1 @7
                    class @10
                      constant_path
                        constant_read name=Foo qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition #5 name=self type=#<Class:Foo>
                          body
                            method_definition #6 name=m kind=def forwarding=false return_variable=#7 @11
                              receiver
                                local_variable_read variable=#5 @11
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=#<Class:Foo>
                                    variable_definition #7 type=Int32
                                  body
                                    call name=v safe_navigation=false forwarding=false attribute_write=false callee=#3 @11
                                      receiver
                                        constant_read name=K qualified=false type=#<Class:P::K> owners=[:P] @11
                    write @13
                      target
                        local_variable_target variable=#1 @13
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#6 @13
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @13
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call on a constant that a module included in the module around the read defines" do
      let(:source) { <<~RUBY }
        #{prelude}module M
          class Q
            def self.w = 2
          end
        end
        module N
          include M
          def self.n = Q.w
        end
        s = N.n
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=s type=Int32
                  body
        #{prelude_classes}
                    module @5
                      constant_path
                        constant_read name=M qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:M>
                          body
                            class @6
                              constant_path
                                constant_read name=Q qualified=false @6
                              body
                                scope @6
                                  variables
                                    variable_definition #2 name=self type=#<Class:M::Q>
                                  body
                                    method_definition #3 name=w kind=def forwarding=false return_variable=#4 @7
                                      receiver
                                        local_variable_read variable=#2 @7
                                      body
                                        scope @7
                                          variables
                                            variable_definition name=self type=#<Class:M::Q>
                                            variable_definition #4 type=Int32
                                          body
                                            integer value=2 @7
                    module @10
                      constant_path
                        constant_read name=N qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition #5 name=self type=#<Class:N>
                          body
                            method_definition #6 name=n kind=def forwarding=false return_variable=#7 @12
                              receiver
                                local_variable_read variable=#5 @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:N>
                                    variable_definition #7 type=Int32
                                  body
                                    call name=w safe_navigation=false forwarding=false attribute_write=false callee=#3 @12
                                      receiver
                                        constant_read name=Q qualified=false type=#<Class:M::Q> owners=[:M] @12
                    write @14
                      target
                        local_variable_target variable=#1 @14
                      value
                        call name=n safe_navigation=false forwarding=false attribute_write=false callee=#6 @14
                          receiver
                            constant_read name=N qualified=false type=#<Class:N> owners=[:Object] @14
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with reads of a top-level constant from a module, through a class and with ::" do
      let(:source) { <<~RUBY }
        #{prelude}X2 = 3
        module R
          def self.r = X2
        end
        class Foo
        end
        t = R.r
        u = Foo::X2
        v = ::X2
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Int32
                    variable_definition #2 name=u
                    variable_definition #3 name=v type=Int32
                  body
        #{prelude_classes}
                    write @5
                      target
                        constant_target name=X2 qualified=false type=Int32 @5
                      value
                        integer value=3 @5
                    module @6
                      constant_path
                        constant_read name=R qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition #4 name=self type=#<Class:R>
                          body
                            method_definition #5 name=r kind=def forwarding=false return_variable=#6 @7
                              receiver
                                local_variable_read variable=#4 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:R>
                                    variable_definition #6 type=Int32
                                  body
                                    constant_read name=X2 qualified=false type=Int32 owners=[:Object] @7
                    class @9
                      constant_path
                        constant_read name=Foo qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:Foo>
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        call name=r safe_navigation=false forwarding=false attribute_write=false callee=#5 @11
                          receiver
                            constant_read name=R qualified=false type=#<Class:R> owners=[:Object] @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        constant_read name=X2 qualified=true owners=[] @12
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @12
                    write @13
                      target
                        local_variable_target variable=#3 @13
                      value
                        constant_read name=X2 qualified=true type=Int32 owners=[:Object] @13
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with reads of a constant before and after the class around them assigns it" do
      let(:source) { <<~RUBY }
        #{prelude}X = 1
        class Foo2
          a = X
          X = 2
          b = X
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    write @5
                      target
                        constant_target name=X qualified=false type=Int32 @5
                      value
                        integer value=1 @5
                    class @6
                      constant_path
                        constant_read name=Foo2 qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Foo2>
                            variable_definition #1 name=a type=Int32
                            variable_definition #2 name=b type=Int32
                          body
                            write @7
                              target
                                local_variable_target variable=#1 @7
                              value
                                constant_read name=X qualified=false type=Int32 owners=[:Foo2, :Object] @7
                            write @8
                              target
                                constant_target name=X qualified=false type=Int32 @8
                              value
                                integer value=2 @8
                            write @9
                              target
                                local_variable_target variable=#2 @9
                              value
                                constant_read name=X qualified=false type=Int32 owners=[:Foo2, :Object] @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to constants through a class, with :: and in a singleton class body" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
        end
        Foo::Y = 1.5
        z = Foo::Y
        ::Z = 1
        w = Z
        class Foo
          class << self
            C = 1
            def c = C
          end
        end
        k = Foo.c
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=z type=Float
                    variable_definition #2 name=w type=Int32
                    variable_definition #3 name=k type=Int32
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Foo qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Foo>
                    write @7
                      target
                        constant_target name=Y qualified=true type=Float @7
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @7
                      value
                        float value="1.5" @7
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        constant_read name=Y qualified=true type=Float owners=[:Foo] @8
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @8
                    write @9
                      target
                        constant_target name=Z qualified=true type=Int32 @9
                      value
                        integer value=1 @9
                    write @10
                      target
                        local_variable_target variable=#2 @10
                      value
                        constant_read name=Z qualified=false type=Int32 owners=[:Object] @10
                    class @11
                      constant_path
                        constant_read name=Foo qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition #4 name=self type=#<Class:Foo>
                          body
                            singleton_class @12
                              expression
                                local_variable_read variable=#4 @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:#<Class:Foo>>
                                  body
                                    write @13
                                      target
                                        constant_target name=C qualified=false type=Int32 @13
                                      value
                                        integer value=1 @13
                                    method_definition #5 name=c kind=def forwarding=false return_variable=#6 @14
                                      body
                                        scope @14
                                          variables
                                            variable_definition name=self type=#<Class:Foo>
                                            variable_definition #6 type=Int32
                                          body
                                            constant_read name=C qualified=false type=Int32 owners=[:"#<Class:Foo>"] @14
                    write @17
                      target
                        local_variable_target variable=#3 @17
                      value
                        call name=c safe_navigation=false forwarding=false attribute_write=false callee=#5 @17
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an or-assignment, an and-assignment and an operator assignment to constants of a class" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add, returns: Int, parameters: { self: Int, other: Int }
        end
        class Q2
          W ||= 5
          V = 1
          V &&= 2
          U = 1
          U += 3
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #1 name=+ kind=native_def function=add forwarding=false return_variable=#3 @6
                              positional_parameters
                                parameter variable=#2 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #2 name=other type=Int32
                                    variable_definition #3 type=Int32
                    class @8
                      constant_path
                        constant_read name=Q2 qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Q2>
                          body
                            or_write @9
                              target
                                constant_target name=W qualified=false type=Int32 owners=[:Q2] @9
                              value reachable=true
                                integer value=5 @9
                            write @10
                              target
                                constant_target name=V qualified=false type=Int32 @10
                              value
                                integer value=1 @10
                            and_write @11
                              target
                                constant_target name=V qualified=false type=Int32 owners=[:Q2] @11
                              value reachable=true
                                integer value=2 @11
                            write @12
                              target
                                constant_target name=U qualified=false type=Int32 @12
                              value
                                integer value=1 @12
                            write @13
                              target
                                constant_target name=U qualified=false type=Int32 @13
                              value
                                call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#1 @13
                                  receiver
                                    constant_read name=U qualified=false type=Int32 owners=[:Q2] @13
                                  arguments
                                    argument parameter=#2 @13
                                      value
                                        integer value=3 @13
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with instance variables of classes, of a singleton class body and of the top level" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          @count = 0
          def self.set(v) = (@a = v)
          def self.get = @a
          def self.count = @count
          def self.b = @b
          class << self
            @x = 1.5
          end
        end
        class Bar < Foo
        end
        @top = 1
        Foo.set(1)
        Bar.set(2.5)
        x = Foo.get
        y = Bar.get
        n = Foo.count
        m = Bar.count
        z = Foo.b
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Int32?
                    variable_definition #2 name=y type=Float?
                    variable_definition #3 name=n type=Int32?
                    variable_definition #4 name=m type=nil
                    variable_definition #5 name=z type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Foo qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #6 name=self type=#<Class:Foo>
                          body
                            write @6
                              target
                                instance_variable_target name=@count type=Int32? @6
                              value
                                integer value=0 @6
                            method_definition #7 name=set kind=def forwarding=false return_variable=#9 @7
                              receiver
                                local_variable_read variable=#6 @7
                              positional_parameters
                                parameter variable=#8 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:Foo>
                                    variable_definition #8 name=v type=Int32
                                    variable_definition #9 type=Int32
                                  body
                                    write @7
                                      target
                                        instance_variable_target name=@a type=Int32? @7
                                      value
                                        local_variable_read variable=#8 type=Int32 @7
                            method_definition #10 name=set kind=def forwarding=false return_variable=#12 @7
                              receiver
                                local_variable_read variable=#6 @7
                              positional_parameters
                                parameter variable=#11 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:Bar>
                                    variable_definition #11 name=v type=Float
                                    variable_definition #12 type=Float
                                  body
                                    write @7
                                      target
                                        instance_variable_target name=@a type=Float? @7
                                      value
                                        local_variable_read variable=#11 type=Float @7
                            method_definition #13 name=get kind=def forwarding=false return_variable=#14 @8
                              receiver
                                local_variable_read variable=#6 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=#<Class:Foo>
                                    variable_definition #14 type=Int32?
                                  body
                                    instance_variable_read name=@a type=Int32? @8
                            method_definition #15 name=get kind=def forwarding=false return_variable=#16 @8
                              receiver
                                local_variable_read variable=#6 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=#<Class:Bar>
                                    variable_definition #16 type=Float?
                                  body
                                    instance_variable_read name=@a type=Float? @8
                            method_definition #17 name=count kind=def forwarding=false return_variable=#18 @9
                              receiver
                                local_variable_read variable=#6 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:Foo>
                                    variable_definition #18 type=Int32?
                                  body
                                    instance_variable_read name=@count type=Int32? @9
                            method_definition #19 name=count kind=def forwarding=false return_variable=#20 @9
                              receiver
                                local_variable_read variable=#6 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:Bar>
                                    variable_definition #20 type=nil
                                  body
                                    instance_variable_read name=@count type=nil @9
                            method_definition #21 name=b kind=def forwarding=false return_variable=#22 @10
                              receiver
                                local_variable_read variable=#6 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=#<Class:Foo>
                                    variable_definition #22 type=nil
                                  body
                                    instance_variable_read name=@b type=nil @10
                            singleton_class @11
                              expression
                                local_variable_read variable=#6 @11
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=#<Class:#<Class:Foo>>
                                  body
                                    write @12
                                      target
                                        instance_variable_target name=@x type=Float? @12
                                      value
                                        float value="1.5" @12
                    class @15
                      constant_path
                        constant_read name=Bar qualified=false @15
                      body
                        scope @15
                          variables
                            variable_definition name=self type=#<Class:Bar>
                    write @17
                      target
                        instance_variable_target name=@top type=Int32? @17
                      value
                        integer value=1 @17
                    call name=set safe_navigation=false forwarding=false attribute_write=false callee=#7 @18
                      receiver
                        constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @18
                      arguments
                        argument parameter=#8 @18
                          value
                            integer value=1 @18
                    call name=set safe_navigation=false forwarding=false attribute_write=false callee=#10 @19
                      receiver
                        constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @19
                      arguments
                        argument parameter=#11 @19
                          value
                            float value="2.5" @19
                    write @20
                      target
                        local_variable_target variable=#1 @20
                      value
                        call name=get safe_navigation=false forwarding=false attribute_write=false callee=#13 @20
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @20
                    write @21
                      target
                        local_variable_target variable=#2 @21
                      value
                        call name=get safe_navigation=false forwarding=false attribute_write=false callee=#15 @21
                          receiver
                            constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @21
                    write @22
                      target
                        local_variable_target variable=#3 @22
                      value
                        call name=count safe_navigation=false forwarding=false attribute_write=false callee=#17 @22
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @22
                    write @23
                      target
                        local_variable_target variable=#4 @23
                      value
                        call name=count safe_navigation=false forwarding=false attribute_write=false callee=#19 @23
                          receiver
                            constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @23
                    write @24
                      target
                        local_variable_target variable=#5 @24
                      value
                        call name=b safe_navigation=false forwarding=false attribute_write=false callee=#21 @24
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @24
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with global variables that the top level and a method assign and read" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def +(o) = o
        end
        def read_g = $g
        $g = 1
        w = read_g
        $h = 2
        $h += 1
        $k ||= 1.5
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=w type=Int32?
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #2 name=+ kind=def forwarding=false return_variable=#4 @6
                              positional_parameters
                                parameter variable=#3 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #3 name=o type=Int32
                                    variable_definition #4 type=Int32
                                  body
                                    local_variable_read variable=#3 type=Int32 @6
                    method_definition #5 name=read_g kind=def forwarding=false return_variable=#6 @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=Object
                            variable_definition #6 type=Int32?
                          body
                            global_variable_read name=$g type=Int32? @8
                    write @9
                      target
                        global_variable_target name=$g type=Int32? @9
                      value
                        integer value=1 @9
                    write @10
                      target
                        local_variable_target variable=#1 @10
                      value
                        call name=read_g safe_navigation=false forwarding=false attribute_write=false callee=#5 @10
                    write @11
                      target
                        global_variable_target name=$h type=Int32? @11
                      value
                        integer value=2 @11
                    write @12
                      target
                        global_variable_target name=$h type=Int32? @12
                      value
                        call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#2 @12
                          receiver
                            global_variable_read name=$h type=Int32? @12
                          arguments
                            argument parameter=#3 @12
                              value
                                integer value=1 @12
                    or @13
                      left
                        global_variable_read name=$k type=Float? @13
                      right reachable=true
                        write @13
                          target
                            global_variable_target name=$k type=Float? @13
                          value
                            float value="1.5" @13
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a class variable of a class that a child class assigns and reads" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          @@a = 1
          def self.a = @@a
        end
        class Bar < Foo
          def self.set(v) = (@@a = v)
          def self.b = @@a
          def self.own = (@@b = 2)
        end
        Bar.set(3)
        v = Foo.a
        w = Bar.b
        Bar.own
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=v type=Int32
                    variable_definition #2 name=w type=Int32
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Foo qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #3 name=self type=#<Class:Foo>
                          body
                            write @6
                              target
                                class_variable_target name=@@a type=Int32 owners=[:Foo] @6
                              value
                                integer value=1 @6
                            method_definition #4 name=a kind=def forwarding=false return_variable=#5 @7
                              receiver
                                local_variable_read variable=#3 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:Foo>
                                    variable_definition #5 type=Int32
                                  body
                                    class_variable_read name=@@a type=Int32 owners=[:Foo] @7
                    class @9
                      constant_path
                        constant_read name=Bar qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition #6 name=self type=#<Class:Bar>
                          body
                            method_definition #7 name=set kind=def forwarding=false return_variable=#9 @10
                              receiver
                                local_variable_read variable=#6 @10
                              positional_parameters
                                parameter variable=#8 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=#<Class:Bar>
                                    variable_definition #8 name=v type=Int32
                                    variable_definition #9 type=Int32
                                  body
                                    write @10
                                      target
                                        class_variable_target name=@@a type=Int32 owners=[:Bar, :Foo] @10
                                      value
                                        local_variable_read variable=#8 type=Int32 @10
                            method_definition #10 name=b kind=def forwarding=false return_variable=#11 @11
                              receiver
                                local_variable_read variable=#6 @11
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=#<Class:Bar>
                                    variable_definition #11 type=Int32
                                  body
                                    class_variable_read name=@@a type=Int32 owners=[:Bar, :Foo] @11
                            method_definition #12 name=own kind=def forwarding=false return_variable=#13 @12
                              receiver
                                local_variable_read variable=#6 @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:Bar>
                                    variable_definition #13 type=Int32
                                  body
                                    write @12
                                      target
                                        class_variable_target name=@@b type=Int32 owners=[:Bar] @12
                                      value
                                        integer value=2 @12
                    call name=set safe_navigation=false forwarding=false attribute_write=false callee=#7 @14
                      receiver
                        constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @14
                      arguments
                        argument parameter=#8 @14
                          value
                            integer value=3 @14
                    write @15
                      target
                        local_variable_target variable=#1 @15
                      value
                        call name=a safe_navigation=false forwarding=false attribute_write=false callee=#4 @15
                          receiver
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @15
                    write @16
                      target
                        local_variable_target variable=#2 @16
                      value
                        call name=b safe_navigation=false forwarding=false attribute_write=false callee=#10 @16
                          receiver
                            constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @16
                    call name=own safe_navigation=false forwarding=false attribute_write=false callee=#12 @17
                      receiver
                        constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with class variables that no class around them assigns, of a nested class and of the top level" do
      let(:source) { <<~RUBY }
        #{prelude}class E
          def self.r = @@u
        end
        class J
          @@j = 1
          class K
            def self.k = @@j
          end
        end
        @@t = 1
        u = E.r
        k = J::K.k
        t = @@t
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=u
                    variable_definition #2 name=k
                    variable_definition #3 name=t
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=E qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #4 name=self type=#<Class:E>
                          body
                            method_definition #5 name=r kind=def forwarding=false return_variable=#6 @6
                              receiver
                                local_variable_read variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:E>
                                    variable_definition #6
                                  body
                                    class_variable_read name=@@u owners=[] @6
                    class @8
                      constant_path
                        constant_read name=J qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:J>
                          body
                            write @9
                              target
                                class_variable_target name=@@j type=Int32 owners=[:J] @9
                              value
                                integer value=1 @9
                            class @10
                              constant_path
                                constant_read name=K qualified=false @10
                              body
                                scope @10
                                  variables
                                    variable_definition #7 name=self type=#<Class:J::K>
                                  body
                                    method_definition #8 name=k kind=def forwarding=false return_variable=#9 @11
                                      receiver
                                        local_variable_read variable=#7 @11
                                      body
                                        scope @11
                                          variables
                                            variable_definition name=self type=#<Class:J::K>
                                            variable_definition #9
                                          body
                                            class_variable_read name=@@j owners=[] @11
                    write @14
                      target
                        class_variable_target name=@@t owners=[] @14
                      value
                        integer value=1 @14
                    write @15
                      target
                        local_variable_target variable=#1 @15
                      value
                        call name=r safe_navigation=false forwarding=false attribute_write=false callee=#5 @15
                          receiver
                            constant_read name=E qualified=false type=#<Class:E> owners=[:Object] @15
                    write @16
                      target
                        local_variable_target variable=#2 @16
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#8 @16
                          receiver
                            constant_read name=K qualified=true type=#<Class:J::K> owners=[:J] @16
                              receiver
                                constant_read name=J qualified=false type=#<Class:J> owners=[:Object] @16
                    write @17
                      target
                        local_variable_target variable=#3 @17
                      value
                        class_variable_read name=@@t owners=[] @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with or-assignments and and-assignments to class variables of a class and of its child class" do
      let(:source) { <<~RUBY }
        #{prelude}class F
          @@x ||= 1
          def self.inc = (@@x &&= 2)
          def self.y = (@@y &&= 3)
        end
        class G < F
          @@x ||= 4
          @@g ||= 5
          def self.fill = (@@x ||= 6)
        end
        F.inc
        F.y
        G.fill
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=F qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #1 name=self type=#<Class:F>
                          body
                            or_write @6
                              target
                                class_variable_target name=@@x type=Int32 owners=[:F] @6
                              value reachable=true
                                integer value=1 @6
                            method_definition #2 name=inc kind=def forwarding=false return_variable=#3 @7
                              receiver
                                local_variable_read variable=#1 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:F>
                                    variable_definition #3 type=Int32
                                  body
                                    and_write @7
                                      target
                                        class_variable_target name=@@x type=Int32 owners=[:F] @7
                                      value reachable=true
                                        integer value=2 @7
                            method_definition #4 name=y kind=def forwarding=false return_variable=#5 @8
                              receiver
                                local_variable_read variable=#1 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=#<Class:F>
                                    variable_definition #5 type=Int32
                                  body
                                    and_write @8
                                      target
                                        class_variable_target name=@@y owners=[] @8
                                      value reachable=true
                                        integer value=3 @8
                    class @10
                      constant_path
                        constant_read name=G qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition #6 name=self type=#<Class:G>
                          body
                            or_write @11
                              target
                                class_variable_target name=@@x type=Int32 owners=[:G, :F] @11
                              value reachable=true
                                integer value=4 @11
                            or_write @12
                              target
                                class_variable_target name=@@g type=Int32 owners=[:G] @12
                              value reachable=true
                                integer value=5 @12
                            method_definition #7 name=fill kind=def forwarding=false return_variable=#8 @13
                              receiver
                                local_variable_read variable=#6 @13
                              body
                                scope @13
                                  variables
                                    variable_definition name=self type=#<Class:G>
                                    variable_definition #8 type=Int32
                                  body
                                    or_write @13
                                      target
                                        class_variable_target name=@@x type=Int32 owners=[:G, :F] @13
                                      value reachable=true
                                        integer value=6 @13
                    call name=inc safe_navigation=false forwarding=false attribute_write=false callee=#2 @15
                      receiver
                        constant_read name=F qualified=false type=#<Class:F> owners=[:Object] @15
                    call name=y safe_navigation=false forwarding=false attribute_write=false callee=#4 @16
                      receiver
                        constant_read name=F qualified=false type=#<Class:F> owners=[:Object] @16
                    call name=fill safe_navigation=false forwarding=false attribute_write=false callee=#7 @17
                      receiver
                        constant_read name=G qualified=false type=#<Class:G> owners=[:Object] @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with methods that yield to blocks returning different types" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
          def times
            i = 0
            while i < self
              yield i
              i += 1
            end
            self
          end
          def apply = yield(self)
        end
        a = 3.times { |i| i * 2 }
        b = 2.apply { |x| x * 1.5 }
        c = 4.apply { |x| x + 1 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                    variable_definition #2 name=b type=Float
                    variable_definition #3 name=c type=Int32
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #4 name=< kind=native_def function=lt_int forwarding=false return_variable=#6 @6
                              positional_parameters
                                parameter variable=#5 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=other type=Int32
                                    variable_definition #6 type=Bool
                            method_definition #7 name=+ kind=native_def function=add_int forwarding=false return_variable=#9 @7
                              positional_parameters
                                parameter variable=#8 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self
                                    variable_definition #8 name=other type=Int32
                                    variable_definition #9 type=Int32
                            method_definition #10 name=* kind=native_def function=mul_int forwarding=false return_variable=#12 @8
                              positional_parameters
                                parameter variable=#11 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self
                                    variable_definition #11 name=other type=Int32
                                    variable_definition #12 type=Int32
                            method_definition #13 name=* kind=native_def function=mul_float forwarding=false return_variable=#15 @9
                              positional_parameters
                                parameter variable=#14 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self
                                    variable_definition #14 name=other type=Float
                                    variable_definition #15 type=Float
                            method_definition #16 name=times kind=def forwarding=false return_variable=#19 @10
                              block_parameter
                                parameter variable=#20
                              body
                                scope @10
                                  variables
                                    variable_definition #17 name=self type=Int32
                                    variable_definition #18 name=i type=Int32
                                    variable_definition #19 type=Int32
                                    variable_definition #20 type=Proc[(Int32) -> Int32]
                                  body
                                    write @11
                                      target
                                        local_variable_target variable=#18 @11
                                      value
                                        integer value=0 @11
                                    while begin_modifier=false @12
                                      predicate
                                        call name=< safe_navigation=false forwarding=false attribute_write=false callee=#4 @12
                                          receiver
                                            local_variable_read variable=#18 type=Int32 @12
                                          arguments
                                            argument parameter=#5 @12
                                              value
                                                local_variable_read variable=#17 type=Int32 @12
                                      statements reachable=true
                                        yield block_parameter=#20 callees=[#29] @13
                                          arguments
                                            argument @13
                                              value
                                                local_variable_read variable=#18 type=Int32 @13
                                        write @14
                                          target
                                            local_variable_target variable=#18 @14
                                          value
                                            call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#7 @14
                                              receiver
                                                local_variable_read variable=#18 type=Int32 @14
                                              arguments
                                                argument parameter=#8 @14
                                                  value
                                                    integer value=1 @14
                                    local_variable_read variable=#17 type=Int32 @16
                            method_definition #21 name=apply kind=def forwarding=false return_variable=#23 @18
                              block_parameter
                                parameter variable=#24
                              body
                                scope @18
                                  variables
                                    variable_definition #22 name=self type=Int32
                                    variable_definition #23 type=Float
                                    variable_definition #24 type=Proc[(Int32) -> Float]
                                  body
                                    yield block_parameter=#24 callees=[#32] @18
                                      arguments
                                        argument @18
                                          value
                                            local_variable_read variable=#22 type=Int32 @18
                            method_definition #25 name=apply kind=def forwarding=false return_variable=#27 @18
                              block_parameter
                                parameter variable=#28
                              body
                                scope @18
                                  variables
                                    variable_definition #26 name=self type=Int32
                                    variable_definition #27 type=Int32
                                    variable_definition #28 type=Proc[(Int32) -> Int32]
                                  body
                                    yield block_parameter=#28 callees=[#35] @18
                                      arguments
                                        argument @18
                                          value
                                            local_variable_read variable=#26 type=Int32 @18
                    write @20
                      target
                        local_variable_target variable=#1 @20
                      value
                        call name=times safe_navigation=false forwarding=false attribute_write=false callee=#16 @20
                          receiver
                            integer value=3 @20
                          block
                            block #29 trailing_comma=false return_variable=#31 @20
                              positional_parameters
                                parameter variable=#30 @20
                              body
                                scope @20
                                  variables
                                    variable_definition #30 name=i type=Int32
                                    variable_definition #31 type=Int32
                                  body
                                    call name=* safe_navigation=false forwarding=false attribute_write=false callee=#10 @20
                                      receiver
                                        local_variable_read variable=#30 type=Int32 @20
                                      arguments
                                        argument parameter=#11 @20
                                          value
                                            integer value=2 @20
                    write @21
                      target
                        local_variable_target variable=#2 @21
                      value
                        call name=apply safe_navigation=false forwarding=false attribute_write=false callee=#21 @21
                          receiver
                            integer value=2 @21
                          block
                            block #32 trailing_comma=false return_variable=#34 @21
                              positional_parameters
                                parameter variable=#33 @21
                              body
                                scope @21
                                  variables
                                    variable_definition #33 name=x type=Int32
                                    variable_definition #34 type=Float
                                  body
                                    call name=* safe_navigation=false forwarding=false attribute_write=false callee=#13 @21
                                      receiver
                                        local_variable_read variable=#33 type=Int32 @21
                                      arguments
                                        argument parameter=#14 @21
                                          value
                                            float value="1.5" @21
                    write @22
                      target
                        local_variable_target variable=#3 @22
                      value
                        call name=apply safe_navigation=false forwarding=false attribute_write=false callee=#25 @22
                          receiver
                            integer value=4 @22
                          block
                            block #35 trailing_comma=false return_variable=#37 @22
                              positional_parameters
                                parameter variable=#36 @22
                              body
                                scope @22
                                  variables
                                    variable_definition #36 name=x type=Int32
                                    variable_definition #37 type=Int32
                                  body
                                    call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#7 @22
                                      receiver
                                        local_variable_read variable=#36 type=Int32 @22
                                      arguments
                                        argument parameter=#8 @22
                                          value
                                            integer value=1 @22
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that yields without a block" do
      let(:source) { <<~RUBY }
        #{prelude}def z = yield
        def call_z = z
        r = call_z
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=nil
                  body
        #{prelude_classes}
                    method_definition #2 name=z kind=def forwarding=false return_variable=#3 @5
                      block_parameter
                        parameter variable=#4
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #3 type=never
                            variable_definition #4 type=nil
                          body
                            yield block_parameter=#4 callees=[] @5
                    method_definition #5 name=call_z kind=def forwarding=false return_variable=#6 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #6 type=never
                          body
                            call name=z safe_navigation=false forwarding=false attribute_write=false callee=#2 @6
                    write @7
                      target
                        local_variable_target variable=#1 @7
                      value
                        call name=call_z safe_navigation=false forwarding=false attribute_write=false callee=#5 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with blocks that take fewer and more parameters than the yields pass" do
      let(:source) { <<~RUBY }
        #{prelude}def m = (yield(1, 2); yield(3))
        r = m { |a, b, c = 2.5| b }
        s = m { |a| a }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32?
                    variable_definition #2 name=s type=Int32
                  body
        #{prelude_classes}
                    method_definition #3 name=m kind=def forwarding=false return_variable=#4 @5
                      block_parameter
                        parameter variable=#5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 type=Int32?
                            variable_definition #5 type=Proc[(Int32, Int32?, Float) -> Int32?]
                          body
                            yield block_parameter=#5 callees=[#9] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                                argument @5
                                  value
                                    integer value=2 @5
                            yield block_parameter=#5 callees=[#9] @5
                              arguments
                                argument @5
                                  value
                                    integer value=3 @5
                    method_definition #6 name=m kind=def forwarding=false return_variable=#7 @5
                      block_parameter
                        parameter variable=#8
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #7 type=Int32
                            variable_definition #8 type=Proc[(Int32) -> Int32]
                          body
                            yield block_parameter=#8 callees=[#14] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                                argument @5
                                  value
                                    integer value=2 @5
                            yield block_parameter=#8 callees=[#14] @5
                              arguments
                                argument @5
                                  value
                                    integer value=3 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#3 @6
                          block
                            block #9 trailing_comma=false return_variable=#13 @6
                              positional_parameters
                                parameter variable=#10 @6
                                parameter variable=#11 @6
                                parameter variable=#12 @6
                                  value
                                    float value="2.5" @6
                              body
                                scope @6
                                  variables
                                    variable_definition #10 name=a type=Int32
                                    variable_definition #11 name=b type=Int32?
                                    variable_definition #12 name=c type=Float
                                    variable_definition #13 type=Int32?
                                  body
                                    local_variable_read variable=#11 type=Int32? @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#6 @7
                          block
                            block #14 trailing_comma=false return_variable=#16 @7
                              positional_parameters
                                parameter variable=#15 @7
                              body
                                scope @7
                                  variables
                                    variable_definition #15 name=a type=Int32
                                    variable_definition #16 type=Int32
                                  body
                                    local_variable_read variable=#15 type=Int32 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a block that reads and assigns a local variable outside it" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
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
        x = nil
        3.times { |i| y = x; x = i }
        w = x
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Int32?
                    variable_definition #2 name=w type=Int32?
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #3 name=< kind=native_def function=lt_int forwarding=false return_variable=#5 @6
                              positional_parameters
                                parameter variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #4 name=other type=Int32
                                    variable_definition #5 type=Bool
                            method_definition name=== kind=native_def function=eq_int forwarding=false return_variable=#7 @7
                              positional_parameters
                                parameter variable=#6 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self
                                    variable_definition #6 name=other type=Int32
                                    variable_definition #7 type=Bool
                            method_definition #8 name=+ kind=native_def function=add_int forwarding=false return_variable=#10 @8
                              positional_parameters
                                parameter variable=#9 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self
                                    variable_definition #9 name=other type=Int32
                                    variable_definition #10 type=Int32
                            method_definition #11 name=times kind=def forwarding=false return_variable=#14 @9
                              block_parameter
                                parameter variable=#15
                              body
                                scope @9
                                  variables
                                    variable_definition #12 name=self type=Int32
                                    variable_definition #13 name=i type=Int32
                                    variable_definition #14 type=Int32
                                    variable_definition #15 type=Proc[(Int32) -> Int32]
                                  body
                                    write @10
                                      target
                                        local_variable_target variable=#13 @10
                                      value
                                        integer value=0 @10
                                    while begin_modifier=false @11
                                      predicate
                                        call name=< safe_navigation=false forwarding=false attribute_write=false callee=#3 @11
                                          receiver
                                            local_variable_read variable=#13 type=Int32 @11
                                          arguments
                                            argument parameter=#4 @11
                                              value
                                                local_variable_read variable=#12 type=Int32 @11
                                      statements reachable=true
                                        yield block_parameter=#15 callees=[#16] @12
                                          arguments
                                            argument @12
                                              value
                                                local_variable_read variable=#13 type=Int32 @12
                                        write @13
                                          target
                                            local_variable_target variable=#13 @13
                                          value
                                            call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#8 @13
                                              receiver
                                                local_variable_read variable=#13 type=Int32 @13
                                              arguments
                                                argument parameter=#9 @13
                                                  value
                                                    integer value=1 @13
                                    local_variable_read variable=#12 type=Int32 @15
                    write @18
                      target
                        local_variable_target variable=#1 @18
                      value
                        nil @18
                    call name=times safe_navigation=false forwarding=false attribute_write=false callee=#11 @19
                      receiver
                        integer value=3 @19
                      block
                        block #16 trailing_comma=false return_variable=#19 @19
                          positional_parameters
                            parameter variable=#17 @19
                          body
                            scope @19
                              variables
                                variable_definition #17 name=i type=Int32
                                variable_definition #18 name=y type=Int32?
                                variable_definition #19 type=Int32
                              body
                                write @19
                                  target
                                    local_variable_target variable=#18 @19
                                  value
                                    local_variable_read variable=#1 type=Int32? @19
                                write @19
                                  target
                                    local_variable_target variable=#1 @19
                                  value
                                    local_variable_read variable=#17 type=Int32 @19
                    write @20
                      target
                        local_variable_target variable=#2 @20
                      value
                        local_variable_read variable=#1 type=Int32? @20
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a block whose local variable is assigned before and after it is read" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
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
        3.times { |i| d = 1 if i == 0; e = d; d = 3_000_000_000 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #1 name=< kind=native_def function=lt_int forwarding=false return_variable=#3 @6
                              positional_parameters
                                parameter variable=#2 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #2 name=other type=Int32
                                    variable_definition #3 type=Bool
                            method_definition #4 name=== kind=native_def function=eq_int forwarding=false return_variable=#6 @7
                              positional_parameters
                                parameter variable=#5 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=other type=Int32
                                    variable_definition #6 type=Bool
                            method_definition #7 name=+ kind=native_def function=add_int forwarding=false return_variable=#9 @8
                              positional_parameters
                                parameter variable=#8 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self
                                    variable_definition #8 name=other type=Int32
                                    variable_definition #9 type=Int32
                            method_definition #10 name=times kind=def forwarding=false return_variable=#13 @9
                              block_parameter
                                parameter variable=#14
                              body
                                scope @9
                                  variables
                                    variable_definition #11 name=self type=Int32
                                    variable_definition #12 name=i type=Int32
                                    variable_definition #13 type=Int32
                                    variable_definition #14 type=Proc[(Int32) -> Int64]
                                  body
                                    write @10
                                      target
                                        local_variable_target variable=#12 @10
                                      value
                                        integer value=0 @10
                                    while begin_modifier=false @11
                                      predicate
                                        call name=< safe_navigation=false forwarding=false attribute_write=false callee=#1 @11
                                          receiver
                                            local_variable_read variable=#12 type=Int32 @11
                                          arguments
                                            argument parameter=#2 @11
                                              value
                                                local_variable_read variable=#11 type=Int32 @11
                                      statements reachable=true
                                        yield block_parameter=#14 callees=[#15] @12
                                          arguments
                                            argument @12
                                              value
                                                local_variable_read variable=#12 type=Int32 @12
                                        write @13
                                          target
                                            local_variable_target variable=#12 @13
                                          value
                                            call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#7 @13
                                              receiver
                                                local_variable_read variable=#12 type=Int32 @13
                                              arguments
                                                argument parameter=#8 @13
                                                  value
                                                    integer value=1 @13
                                    local_variable_read variable=#11 type=Int32 @15
                    call name=times safe_navigation=false forwarding=false attribute_write=false callee=#10 @18
                      receiver
                        integer value=3 @18
                      block
                        block #15 trailing_comma=false return_variable=#19 @18
                          positional_parameters
                            parameter variable=#16 @18
                          body
                            scope @18
                              variables
                                variable_definition #16 name=i type=Int32
                                variable_definition #17 name=d type=Int64?
                                variable_definition #18 name=e type=Int32?
                                variable_definition #19 type=Int64
                              body
                                if @18
                                  predicate
                                    call name=== safe_navigation=false forwarding=false attribute_write=false callee=#4 @18
                                      receiver
                                        local_variable_read variable=#16 type=Int32 @18
                                      arguments
                                        argument parameter=#5 @18
                                          value
                                            integer value=0 @18
                                  statements reachable=true
                                    write @18
                                      target
                                        local_variable_target variable=#17 @18
                                      value
                                        integer value=1 @18
                                write @18
                                  target
                                    local_variable_target variable=#18 @18
                                  value
                                    local_variable_read variable=#17 type=Int32? @18
                                write @18
                                  target
                                    local_variable_target variable=#17 @18
                                  value
                                    integer value=3000000000 @18
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with blocks that return, break and go to the next run" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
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
          def apply = yield(self)
        end
        def first = 5.times { |i| return nil if i == 2 }
        f = first
        v = 5.times { |i| break if i == 2 }
        u = 2.apply { |x| next if x == 2; 8 }
        s = nil
        3.times { |i| s = i; break }
        t = s
        n = nil
        3.times { |i| n = i; next }
        o = n
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=f type=Int32?
                    variable_definition #2 name=v type=Int32?
                    variable_definition #3 name=u type=Int32?
                    variable_definition #4 name=s type=Int32?
                    variable_definition #5 name=t type=Int32?
                    variable_definition #6 name=n type=Int32?
                    variable_definition #7 name=o type=Int32?
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #8 name=< kind=native_def function=lt_int forwarding=false return_variable=#10 @6
                              positional_parameters
                                parameter variable=#9 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #9 name=other type=Int32
                                    variable_definition #10 type=Bool
                            method_definition #11 name=== kind=native_def function=eq_int forwarding=false return_variable=#13 @7
                              positional_parameters
                                parameter variable=#12 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self
                                    variable_definition #12 name=other type=Int32
                                    variable_definition #13 type=Bool
                            method_definition #14 name=+ kind=native_def function=add_int forwarding=false return_variable=#16 @8
                              positional_parameters
                                parameter variable=#15 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self
                                    variable_definition #15 name=other type=Int32
                                    variable_definition #16 type=Int32
                            method_definition #17 name=times kind=def forwarding=false return_variable=#20 @9
                              block_parameter
                                parameter variable=#21
                              body
                                scope @9
                                  variables
                                    variable_definition #18 name=self type=Int32
                                    variable_definition #19 name=i type=Int32
                                    variable_definition #20 type=Int32
                                    variable_definition #21 type=Proc[(Int32) -> nil]
                                  body
                                    write @10
                                      target
                                        local_variable_target variable=#19 @10
                                      value
                                        integer value=0 @10
                                    while begin_modifier=false @11
                                      predicate
                                        call name=< safe_navigation=false forwarding=false attribute_write=false callee=#8 @11
                                          receiver
                                            local_variable_read variable=#19 type=Int32 @11
                                          arguments
                                            argument parameter=#9 @11
                                              value
                                                local_variable_read variable=#18 type=Int32 @11
                                      statements reachable=true
                                        yield block_parameter=#21 callees=[#33, #36, #45] @12
                                          arguments
                                            argument @12
                                              value
                                                local_variable_read variable=#19 type=Int32 @12
                                        write @13
                                          target
                                            local_variable_target variable=#19 @13
                                          value
                                            call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#14 @13
                                              receiver
                                                local_variable_read variable=#19 type=Int32 @13
                                              arguments
                                                argument parameter=#15 @13
                                                  value
                                                    integer value=1 @13
                                    local_variable_read variable=#18 type=Int32 @15
                            method_definition #22 name=times kind=def forwarding=false return_variable=#25 @9
                              block_parameter
                                parameter variable=#26
                              body
                                scope @9
                                  variables
                                    variable_definition #23 name=self type=Int32
                                    variable_definition #24 name=i type=Int32
                                    variable_definition #25 type=Int32
                                    variable_definition #26 type=Proc[(Int32) -> never]
                                  body
                                    write @10
                                      target
                                        local_variable_target variable=#24 @10
                                      value
                                        integer value=0 @10
                                    while begin_modifier=false @11
                                      predicate
                                        call name=< safe_navigation=false forwarding=false attribute_write=false callee=#8 @11
                                          receiver
                                            local_variable_read variable=#24 type=Int32 @11
                                          arguments
                                            argument parameter=#9 @11
                                              value
                                                local_variable_read variable=#23 type=Int32 @11
                                      statements reachable=true
                                        yield block_parameter=#26 callees=[#42] @12
                                          arguments
                                            argument @12
                                              value
                                                local_variable_read variable=#24 type=Int32 @12
                                        write @13
                                          target
                                            local_variable_target variable=#24 @13
                                          value
                                            call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#14 @13
                                              receiver
                                                local_variable_read variable=#24 type=Int32 @13
                                              arguments
                                                argument parameter=#15 @13
                                                  value
                                                    integer value=1 @13
                                    local_variable_read variable=#23 type=Int32 @15
                            method_definition #27 name=apply kind=def forwarding=false return_variable=#29 @17
                              block_parameter
                                parameter variable=#30
                              body
                                scope @17
                                  variables
                                    variable_definition #28 name=self type=Int32
                                    variable_definition #29 type=Int32?
                                    variable_definition #30 type=Proc[(Int32) -> Int32?]
                                  body
                                    yield block_parameter=#30 callees=[#39] @17
                                      arguments
                                        argument @17
                                          value
                                            local_variable_read variable=#28 type=Int32 @17
                    method_definition #31 name=first kind=def forwarding=false return_variable=#32 @19
                      body
                        scope @19
                          variables
                            variable_definition name=self type=Object
                            variable_definition #32 type=Int32?
                          body
                            call name=times safe_navigation=false forwarding=false attribute_write=false callee=#17 @19
                              receiver
                                integer value=5 @19
                              block
                                block #33 trailing_comma=false return_variable=#35 @19
                                  positional_parameters
                                    parameter variable=#34 @19
                                  body
                                    scope @19
                                      variables
                                        variable_definition #34 name=i type=Int32
                                        variable_definition #35 type=nil
                                      body
                                        if @19
                                          predicate
                                            call name=== safe_navigation=false forwarding=false attribute_write=false callee=#11 @19
                                              receiver
                                                local_variable_read variable=#34 type=Int32 @19
                                              arguments
                                                argument parameter=#12 @19
                                                  value
                                                    integer value=2 @19
                                          statements reachable=true
                                            return target=#31 @19
                                              value
                                                nil @19
                    write @20
                      target
                        local_variable_target variable=#1 @20
                      value
                        call name=first safe_navigation=false forwarding=false attribute_write=false callee=#31 @20
                    write @21
                      target
                        local_variable_target variable=#2 @21
                      value
                        call name=times safe_navigation=false forwarding=false attribute_write=false callee=#17 @21
                          receiver
                            integer value=5 @21
                          block
                            block #36 trailing_comma=false return_variable=#38 @21
                              positional_parameters
                                parameter variable=#37 @21
                              body
                                scope @21
                                  variables
                                    variable_definition #37 name=i type=Int32
                                    variable_definition #38 type=nil
                                  body
                                    if @21
                                      predicate
                                        call name=== safe_navigation=false forwarding=false attribute_write=false callee=#11 @21
                                          receiver
                                            local_variable_read variable=#37 type=Int32 @21
                                          arguments
                                            argument parameter=#12 @21
                                              value
                                                integer value=2 @21
                                      statements reachable=true
                                        break target=#36 @21
                    write @22
                      target
                        local_variable_target variable=#3 @22
                      value
                        call name=apply safe_navigation=false forwarding=false attribute_write=false callee=#27 @22
                          receiver
                            integer value=2 @22
                          block
                            block #39 trailing_comma=false return_variable=#41 @22
                              positional_parameters
                                parameter variable=#40 @22
                              body
                                scope @22
                                  variables
                                    variable_definition #40 name=x type=Int32
                                    variable_definition #41 type=Int32?
                                  body
                                    if @22
                                      predicate
                                        call name=== safe_navigation=false forwarding=false attribute_write=false callee=#11 @22
                                          receiver
                                            local_variable_read variable=#40 type=Int32 @22
                                          arguments
                                            argument parameter=#12 @22
                                              value
                                                integer value=2 @22
                                      statements reachable=true
                                        next target=#39 @22
                                    integer value=8 @22
                    write @23
                      target
                        local_variable_target variable=#4 @23
                      value
                        nil @23
                    call name=times safe_navigation=false forwarding=false attribute_write=false callee=#22 @24
                      receiver
                        integer value=3 @24
                      block
                        block #42 trailing_comma=false return_variable=#44 @24
                          positional_parameters
                            parameter variable=#43 @24
                          body
                            scope @24
                              variables
                                variable_definition #43 name=i type=Int32
                                variable_definition #44 type=never
                              body
                                write @24
                                  target
                                    local_variable_target variable=#4 @24
                                  value
                                    local_variable_read variable=#43 type=Int32 @24
                                break target=#42 @24
                    write @25
                      target
                        local_variable_target variable=#5 @25
                      value
                        local_variable_read variable=#4 type=Int32? @25
                    write @26
                      target
                        local_variable_target variable=#6 @26
                      value
                        nil @26
                    call name=times safe_navigation=false forwarding=false attribute_write=false callee=#17 @27
                      receiver
                        integer value=3 @27
                      block
                        block #45 trailing_comma=false return_variable=#47 @27
                          positional_parameters
                            parameter variable=#46 @27
                          body
                            scope @27
                              variables
                                variable_definition #46 name=i type=Int32
                                variable_definition #47 type=nil
                              body
                                write @27
                                  target
                                    local_variable_target variable=#6 @27
                                  value
                                    local_variable_read variable=#46 type=Int32 @27
                                next target=#45 @27
                    write @28
                      target
                        local_variable_target variable=#7 @28
                      value
                        local_variable_read variable=#6 type=Int32? @28
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that yields and a method that returns the block it receives" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          def apply = yield(self)
        end
        class Object
          def keep(&block) = block
        end
        a = 2.apply { |x| x + 1 }
        k = keep { 1.5 }
        n = keep
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                    variable_definition #2 name=k type=Proc[() -> Float]
                    variable_definition #3 name=n type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #4 name=+ kind=native_def function=add_int forwarding=false return_variable=#6 @6
                              positional_parameters
                                parameter variable=#5 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=other type=Int32
                                    variable_definition #6 type=Int32
                            method_definition #7 name=apply kind=def forwarding=false return_variable=#9 @7
                              block_parameter
                                parameter variable=#10
                              body
                                scope @7
                                  variables
                                    variable_definition #8 name=self type=Int32
                                    variable_definition #9 type=Int32
                                    variable_definition #10 type=Proc[(Int32) -> Int32]
                                  body
                                    yield block_parameter=#10 callees=[#17] @7
                                      arguments
                                        argument @7
                                          value
                                            local_variable_read variable=#8 type=Int32 @7
                    class @9
                      constant_path
                        constant_read name=Object qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #11 name=keep kind=def forwarding=false return_variable=#13 @10
                              block_parameter
                                parameter variable=#12 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=Object
                                    variable_definition #12 name=block type=Proc[() -> Float]
                                    variable_definition #13 type=Proc[() -> Float]
                                  body
                                    local_variable_read variable=#12 type=Proc[() -> Float] @10
                            method_definition #14 name=keep kind=def forwarding=false return_variable=#16 @10
                              block_parameter
                                parameter variable=#15 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=Object
                                    variable_definition #15 name=block type=nil
                                    variable_definition #16 type=nil
                                  body
                                    local_variable_read variable=#15 type=nil @10
                    write @12
                      target
                        local_variable_target variable=#1 @12
                      value
                        call name=apply safe_navigation=false forwarding=false attribute_write=false callee=#7 @12
                          receiver
                            integer value=2 @12
                          block
                            block #17 trailing_comma=false return_variable=#19 @12
                              positional_parameters
                                parameter variable=#18 @12
                              body
                                scope @12
                                  variables
                                    variable_definition #18 name=x type=Int32
                                    variable_definition #19 type=Int32
                                  body
                                    call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#4 @12
                                      receiver
                                        local_variable_read variable=#18 type=Int32 @12
                                      arguments
                                        argument parameter=#5 @12
                                          value
                                            integer value=1 @12
                    write @13
                      target
                        local_variable_target variable=#2 @13
                      value
                        call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#11 @13
                          block
                            block trailing_comma=false return_variable=#20 @13
                              body
                                scope @13
                                  variables
                                    variable_definition #20 type=Float
                                  body
                                    float value="1.5" @13
                    write @14
                      target
                        local_variable_target variable=#3 @14
                      value
                        call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#14 @14
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with blocks that return the same type and take different numbers of parameters" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        r = m { |a| 1 }
        s = m { |a, b| 2 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32
                    variable_definition #2 name=s type=Int32
                  body
        #{prelude_classes}
                    method_definition #3 name=m kind=def forwarding=false return_variable=#4 @5
                      block_parameter
                        parameter variable=#5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 type=Int32
                            variable_definition #5 type=Proc[(Int32) -> Int32]
                          body
                            yield block_parameter=#5 callees=[#9] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                    method_definition #6 name=m kind=def forwarding=false return_variable=#7 @5
                      block_parameter
                        parameter variable=#8
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #7 type=Int32
                            variable_definition #8 type=Proc[(Int32, nil) -> Int32]
                          body
                            yield block_parameter=#8 callees=[#12] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#3 @6
                          block
                            block #9 trailing_comma=false return_variable=#11 @6
                              positional_parameters
                                parameter variable=#10 @6
                              body
                                scope @6
                                  variables
                                    variable_definition #10 name=a type=Int32
                                    variable_definition #11 type=Int32
                                  body
                                    integer value=1 @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#6 @7
                          block
                            block #12 trailing_comma=false return_variable=#15 @7
                              positional_parameters
                                parameter variable=#13 @7
                                parameter variable=#14 @7
                              body
                                scope @7
                                  variables
                                    variable_definition #13 name=a type=Int32
                                    variable_definition #14 name=b type=nil
                                    variable_definition #15 type=Int32
                                  body
                                    integer value=2 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with blocks passed to a method without a block parameter and to a method that is not defined" do
      let(:source) { <<~RUBY }
        #{prelude}def m = 1
        r = m { |x| x }
        s = n { |y| y }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r type=Int32
                    variable_definition #2 name=s
                  body
        #{prelude_classes}
                    method_definition #3 name=m kind=def forwarding=false return_variable=#4 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 type=Int32
                          body
                            integer value=1 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#3 @6
                          block
                            block trailing_comma=false return_variable=#6 @6
                              positional_parameters
                                parameter variable=#5 @6
                              body
                                scope @6
                                  variables
                                    variable_definition #5 name=x
                                    variable_definition #6
                                  body
                                    local_variable_read variable=#5 @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        call name=n safe_navigation=false forwarding=false attribute_write=false @7
                          block
                            block trailing_comma=false return_variable=#8 @7
                              positional_parameters
                                parameter variable=#7 @7
                              body
                                scope @7
                                  variables
                                    variable_definition #7 name=y
                                    variable_definition #8
                                  body
                                    local_variable_read variable=#7 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with Procs that their calls pass arguments of different types" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
        end
        class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = keep { |x| x * 1.5 }
        t = f.call(2)
        g = keep { |x| x }
        g.call(1)
        h = g.call(nil)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=f type=Proc[(Int32) -> Float]
                    variable_definition #2 name=t type=Float
                    variable_definition #3 name=g type=Proc[(Int32?) -> Int32?]
                    variable_definition #4 name=h type=Int32?
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #5 name=* kind=native_def function=mul_float forwarding=false return_variable=#7 @6
                              positional_parameters
                                parameter variable=#6 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #6 name=other type=Float
                                    variable_definition #7 type=Float
                    class @8
                      constant_path
                        constant_read name=Object qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #8 name=keep kind=def forwarding=false return_variable=#10 @9
                              block_parameter
                                parameter variable=#9 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Object
                                    variable_definition #9 name=block type=Proc[(Int32) -> Float]
                                    variable_definition #10 type=Proc[(Int32) -> Float]
                                  body
                                    local_variable_read variable=#9 type=Proc[(Int32) -> Float] @9
                            method_definition #11 name=keep kind=def forwarding=false return_variable=#13 @9
                              block_parameter
                                parameter variable=#12 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Object
                                    variable_definition #12 name=block type=Proc[(Int32?) -> Int32?]
                                    variable_definition #13 type=Proc[(Int32?) -> Int32?]
                                  body
                                    local_variable_read variable=#12 type=Proc[(Int32?) -> Int32?] @9
                    class @11
                      constant_path
                        constant_read name=Proc qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #14 name=call kind=def forwarding=true return_variable=#15 @12
                              positional_parameters
                                parameter variable=#16
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Float]
                                    variable_definition #15 type=Float
                                    variable_definition #16 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#23] @12
                                      arguments
                                        argument @12
                                          value
                                            local_variable_read variable=#16 type=Int32 @12
                            method_definition #17 name=call kind=def forwarding=true return_variable=#18 @12
                              positional_parameters
                                parameter variable=#19
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=Proc[(Int32?) -> Int32?]
                                    variable_definition #18 type=Int32?
                                    variable_definition #19 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#26] @12
                                      arguments
                                        argument @12
                                          value
                                            local_variable_read variable=#19 type=Int32 @12
                            method_definition #20 name=call kind=def forwarding=true return_variable=#21 @12
                              positional_parameters
                                parameter variable=#22
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=Proc[(Int32?) -> Int32?]
                                    variable_definition #21 type=Int32?
                                    variable_definition #22 type=nil
                                  body
                                    proc_call forwarding=true callees=[#26] @12
                                      arguments
                                        argument @12
                                          value
                                            local_variable_read variable=#22 type=nil @12
                    write @14
                      target
                        local_variable_target variable=#1 @14
                      value
                        call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#8 @14
                          block
                            block #23 trailing_comma=false return_variable=#25 @14
                              positional_parameters
                                parameter variable=#24 @14
                              body
                                scope @14
                                  variables
                                    variable_definition #24 name=x type=Int32
                                    variable_definition #25 type=Float
                                  body
                                    call name=* safe_navigation=false forwarding=false attribute_write=false callee=#5 @14
                                      receiver
                                        local_variable_read variable=#24 type=Int32 @14
                                      arguments
                                        argument parameter=#6 @14
                                          value
                                            float value="1.5" @14
                    write @15
                      target
                        local_variable_target variable=#2 @15
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#14 @15
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32) -> Float] @15
                          arguments
                            argument parameter=#16 @15
                              value
                                integer value=2 @15
                    write @16
                      target
                        local_variable_target variable=#3 @16
                      value
                        call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#11 @16
                          block
                            block #26 trailing_comma=false return_variable=#28 @16
                              positional_parameters
                                parameter variable=#27 @16
                              body
                                scope @16
                                  variables
                                    variable_definition #27 name=x type=Int32?
                                    variable_definition #28 type=Int32?
                                  body
                                    local_variable_read variable=#27 type=Int32? @16
                    call name=call safe_navigation=false forwarding=false attribute_write=false callee=#17 @17
                      receiver
                        local_variable_read variable=#3 type=Proc[(Int32?) -> Int32?] @17
                      arguments
                        argument parameter=#19 @17
                          value
                            integer value=1 @17
                    write @18
                      target
                        local_variable_target variable=#4 @18
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#20 @18
                          receiver
                            local_variable_read variable=#3 type=Proc[(Int32?) -> Int32?] @18
                          arguments
                            argument parameter=#22 @18
                              value
                                nil @18
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that calls the Procs it receives" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
        end
        class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def run(f) = f.call(3)
        r1 = run(keep { |x| x + 1 })
        r2 = run(keep { |x| x * 1.5 })
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=r1 type=Int32
                    variable_definition #2 name=r2 type=Float
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #3 name=+ kind=native_def function=add_int forwarding=false return_variable=#5 @6
                              positional_parameters
                                parameter variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #4 name=other type=Int32
                                    variable_definition #5 type=Int32
                            method_definition #6 name=* kind=native_def function=mul_float forwarding=false return_variable=#8 @7
                              positional_parameters
                                parameter variable=#7 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self
                                    variable_definition #7 name=other type=Float
                                    variable_definition #8 type=Float
                    class @9
                      constant_path
                        constant_read name=Object qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #9 name=keep kind=def forwarding=false return_variable=#11 @10
                              block_parameter
                                parameter variable=#10 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=Object
                                    variable_definition #10 name=block type=Proc[(Int32) -> Int32]
                                    variable_definition #11 type=Proc[(Int32) -> Int32]
                                  body
                                    local_variable_read variable=#10 type=Proc[(Int32) -> Int32] @10
                            method_definition #12 name=keep kind=def forwarding=false return_variable=#14 @10
                              block_parameter
                                parameter variable=#13 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=Object
                                    variable_definition #13 name=block type=Proc[(Int32) -> Float]
                                    variable_definition #14 type=Proc[(Int32) -> Float]
                                  body
                                    local_variable_read variable=#13 type=Proc[(Int32) -> Float] @10
                    class @12
                      constant_path
                        constant_read name=Proc qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #15 name=call kind=def forwarding=true return_variable=#16 @13
                              positional_parameters
                                parameter variable=#17
                              body
                                scope @13
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Int32]
                                    variable_definition #16 type=Int32
                                    variable_definition #17 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#27] @13
                                      arguments
                                        argument @13
                                          value
                                            local_variable_read variable=#17 type=Int32 @13
                            method_definition #18 name=call kind=def forwarding=true return_variable=#19 @13
                              positional_parameters
                                parameter variable=#20
                              body
                                scope @13
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Float]
                                    variable_definition #19 type=Float
                                    variable_definition #20 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#30] @13
                                      arguments
                                        argument @13
                                          value
                                            local_variable_read variable=#20 type=Int32 @13
                    method_definition #21 name=run kind=def forwarding=false return_variable=#23 @15
                      positional_parameters
                        parameter variable=#22 @15
                      body
                        scope @15
                          variables
                            variable_definition name=self type=Object
                            variable_definition #22 name=f type=Proc[(Int32) -> Int32]
                            variable_definition #23 type=Int32
                          body
                            call name=call safe_navigation=false forwarding=false attribute_write=false callee=#15 @15
                              receiver
                                local_variable_read variable=#22 type=Proc[(Int32) -> Int32] @15
                              arguments
                                argument parameter=#17 @15
                                  value
                                    integer value=3 @15
                    method_definition #24 name=run kind=def forwarding=false return_variable=#26 @15
                      positional_parameters
                        parameter variable=#25 @15
                      body
                        scope @15
                          variables
                            variable_definition name=self type=Object
                            variable_definition #25 name=f type=Proc[(Int32) -> Float]
                            variable_definition #26 type=Float
                          body
                            call name=call safe_navigation=false forwarding=false attribute_write=false callee=#18 @15
                              receiver
                                local_variable_read variable=#25 type=Proc[(Int32) -> Float] @15
                              arguments
                                argument parameter=#20 @15
                                  value
                                    integer value=3 @15
                    write @16
                      target
                        local_variable_target variable=#1 @16
                      value
                        call name=run safe_navigation=false forwarding=false attribute_write=false callee=#21 @16
                          arguments
                            argument parameter=#22 @16
                              value
                                call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#9 @16
                                  block
                                    block #27 trailing_comma=false return_variable=#29 @16
                                      positional_parameters
                                        parameter variable=#28 @16
                                      body
                                        scope @16
                                          variables
                                            variable_definition #28 name=x type=Int32
                                            variable_definition #29 type=Int32
                                          body
                                            call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#3 @16
                                              receiver
                                                local_variable_read variable=#28 type=Int32 @16
                                              arguments
                                                argument parameter=#4 @16
                                                  value
                                                    integer value=1 @16
                    write @17
                      target
                        local_variable_target variable=#2 @17
                      value
                        call name=run safe_navigation=false forwarding=false attribute_write=false callee=#24 @17
                          arguments
                            argument parameter=#25 @17
                              value
                                call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#12 @17
                                  block
                                    block #30 trailing_comma=false return_variable=#32 @17
                                      positional_parameters
                                        parameter variable=#31 @17
                                      body
                                        scope @17
                                          variables
                                            variable_definition #31 name=x type=Int32
                                            variable_definition #32 type=Float
                                          body
                                            call name=* safe_navigation=false forwarding=false attribute_write=false callee=#6 @17
                                              receiver
                                                local_variable_read variable=#31 type=Int32 @17
                                              arguments
                                                argument parameter=#7 @17
                                                  value
                                                    float value="1.5" @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with two blocks of the same type that a method returns and calls pass different arguments" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        a = keep { |x| 0 }
        b = keep { |x| 0 }
        a.call(1)
        b.call(1.5)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Proc[(Int32) -> Int32]
                    variable_definition #2 name=b type=Proc[(Float) -> Int32]
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #3 name=keep kind=def forwarding=false return_variable=#5 @6
                              block_parameter
                                parameter variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Object
                                    variable_definition #4 name=block type=Proc[(Int32) -> Int32]
                                    variable_definition #5 type=Proc[(Int32) -> Int32]
                                  body
                                    local_variable_read variable=#4 type=Proc[(Int32) -> Int32] @6
                            method_definition #6 name=keep kind=def forwarding=false return_variable=#8 @6
                              block_parameter
                                parameter variable=#7 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Object
                                    variable_definition #7 name=block type=Proc[(Float) -> Int32]
                                    variable_definition #8 type=Proc[(Float) -> Int32]
                                  body
                                    local_variable_read variable=#7 type=Proc[(Float) -> Int32] @6
                    class @8
                      constant_path
                        constant_read name=Proc qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #9 name=call kind=def forwarding=true return_variable=#10 @9
                              positional_parameters
                                parameter variable=#11
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Int32]
                                    variable_definition #10 type=Int32
                                    variable_definition #11 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#15] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#11 type=Int32 @9
                            method_definition #12 name=call kind=def forwarding=true return_variable=#13 @9
                              positional_parameters
                                parameter variable=#14
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Float) -> Int32]
                                    variable_definition #13 type=Int32
                                    variable_definition #14 type=Float
                                  body
                                    proc_call forwarding=true callees=[#18] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#14 type=Float @9
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#3 @11
                          block
                            block #15 trailing_comma=false return_variable=#17 @11
                              positional_parameters
                                parameter variable=#16 @11
                              body
                                scope @11
                                  variables
                                    variable_definition #16 name=x type=Int32
                                    variable_definition #17 type=Int32
                                  body
                                    integer value=0 @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#6 @12
                          block
                            block #18 trailing_comma=false return_variable=#20 @12
                              positional_parameters
                                parameter variable=#19 @12
                              body
                                scope @12
                                  variables
                                    variable_definition #19 name=x type=Float
                                    variable_definition #20 type=Int32
                                  body
                                    integer value=0 @12
                    call name=call safe_navigation=false forwarding=false attribute_write=false callee=#9 @13
                      receiver
                        local_variable_read variable=#1 type=Proc[(Int32) -> Int32] @13
                      arguments
                        argument parameter=#11 @13
                          value
                            integer value=1 @13
                    call name=call safe_navigation=false forwarding=false attribute_write=false callee=#12 @14
                      receiver
                        local_variable_read variable=#2 type=Proc[(Float) -> Int32] @14
                      arguments
                        argument parameter=#14 @14
                          value
                            float value="1.5" @14
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with Procs that proc makes from blocks and a proc without a block" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        a = proc { |x| 0 }
        b = proc { |x| 0 }
        a.call(1)
        b.call(1.5)
        d = proc
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Proc[(Int32) -> Int32]
                    variable_definition #2 name=b type=Proc[(Float) -> Int32]
                    variable_definition #3 name=d type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #4 name=proc kind=builtin_def forwarding=false return_variable=#5 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 type=Proc
                    class @8
                      constant_path
                        constant_read name=Proc qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #6 name=call kind=def forwarding=true return_variable=#7 @9
                              positional_parameters
                                parameter variable=#8
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Int32]
                                    variable_definition #7 type=Int32
                                    variable_definition #8 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#12] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#8 type=Int32 @9
                            method_definition #9 name=call kind=def forwarding=true return_variable=#10 @9
                              positional_parameters
                                parameter variable=#11
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Float) -> Int32]
                                    variable_definition #10 type=Int32
                                    variable_definition #11 type=Float
                                  body
                                    proc_call forwarding=true callees=[#15] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#11 type=Float @9
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#4 @11
                          block
                            block #12 trailing_comma=false return_variable=#14 @11
                              positional_parameters
                                parameter variable=#13 @11
                              body
                                scope @11
                                  variables
                                    variable_definition #13 name=x type=Int32
                                    variable_definition #14 type=Int32
                                  body
                                    integer value=0 @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#4 @12
                          block
                            block #15 trailing_comma=false return_variable=#17 @12
                              positional_parameters
                                parameter variable=#16 @12
                              body
                                scope @12
                                  variables
                                    variable_definition #16 name=x type=Float
                                    variable_definition #17 type=Int32
                                  body
                                    integer value=0 @12
                    call name=call safe_navigation=false forwarding=false attribute_write=false callee=#6 @13
                      receiver
                        local_variable_read variable=#1 type=Proc[(Int32) -> Int32] @13
                      arguments
                        argument parameter=#8 @13
                          value
                            integer value=1 @13
                    call name=call safe_navigation=false forwarding=false attribute_write=false callee=#9 @14
                      receiver
                        local_variable_read variable=#2 type=Proc[(Float) -> Int32] @14
                      arguments
                        argument parameter=#11 @14
                          value
                            float value="1.5" @14
                    write @15
                      target
                        local_variable_target variable=#3 @15
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#4 @15
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls that pass a Proc, nil and a received block with &" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
        end
        def twice = (yield 1; yield 2)
        def each_twice(&block) = twice(&block)
        f = proc { |x| x * 1.5 }
        v = twice(&f)
        w = twice(&nil)
        e = each_twice { |x| x + 1 }
        c = proc(&f)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=f type=Proc[(Int32) -> Float]
                    variable_definition #2 name=v type=Float
                    variable_definition #3 name=w type=nil
                    variable_definition #4 name=e type=Int32
                    variable_definition #5 name=c type=Proc[(Int32) -> Float]
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #6 name=proc kind=builtin_def forwarding=false return_variable=#7 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #7 type=Proc
                    class @8
                      constant_path
                        constant_read name=Integer qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #8 name=+ kind=native_def function=add_int forwarding=false return_variable=#10 @9
                              positional_parameters
                                parameter variable=#9 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self
                                    variable_definition #9 name=other type=Int32
                                    variable_definition #10 type=Int32
                            method_definition #11 name=* kind=native_def function=mul_float forwarding=false return_variable=#13 @10
                              positional_parameters
                                parameter variable=#12 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self
                                    variable_definition #12 name=other type=Float
                                    variable_definition #13 type=Float
                    method_definition #14 name=twice kind=def forwarding=false return_variable=#15 @12
                      block_parameter
                        parameter variable=#16
                      body
                        scope @12
                          variables
                            variable_definition name=self type=Object
                            variable_definition #15 type=never
                            variable_definition #16 type=nil
                          body
                            yield block_parameter=#16 callees=[] @12
                              arguments
                                argument @12
                                  value
                                    integer value=1 @12
                            yield block_parameter=#16 callees=[] @12
                              arguments
                                argument @12
                                  value
                                    integer value=2 @12
                    method_definition #17 name=twice kind=def forwarding=false return_variable=#18 @12
                      block_parameter
                        parameter variable=#19
                      body
                        scope @12
                          variables
                            variable_definition name=self type=Object
                            variable_definition #18 type=Float
                            variable_definition #19 type=Proc[(Int32) -> Float]
                          body
                            yield block_parameter=#19 callees=[#26] @12
                              arguments
                                argument @12
                                  value
                                    integer value=1 @12
                            yield block_parameter=#19 callees=[#26] @12
                              arguments
                                argument @12
                                  value
                                    integer value=2 @12
                    method_definition #20 name=twice kind=def forwarding=false return_variable=#21 @12
                      block_parameter
                        parameter variable=#22
                      body
                        scope @12
                          variables
                            variable_definition name=self type=Object
                            variable_definition #21 type=Int32
                            variable_definition #22 type=Proc[(Int32) -> Int32]
                          body
                            yield block_parameter=#22 callees=[#29] @12
                              arguments
                                argument @12
                                  value
                                    integer value=1 @12
                            yield block_parameter=#22 callees=[#29] @12
                              arguments
                                argument @12
                                  value
                                    integer value=2 @12
                    method_definition #23 name=each_twice kind=def forwarding=false return_variable=#25 @13
                      block_parameter
                        parameter variable=#24 @13
                      body
                        scope @13
                          variables
                            variable_definition name=self type=Object
                            variable_definition #24 name=block type=Proc[(Int32) -> Int32]
                            variable_definition #25 type=Int32
                          body
                            call name=twice safe_navigation=false forwarding=false attribute_write=false callee=#20 @13
                              block
                                block_argument @13
                                  expression
                                    local_variable_read variable=#24 type=Proc[(Int32) -> Int32] @13
                    write @14
                      target
                        local_variable_target variable=#1 @14
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#6 @14
                          block
                            block #26 trailing_comma=false return_variable=#28 @14
                              positional_parameters
                                parameter variable=#27 @14
                              body
                                scope @14
                                  variables
                                    variable_definition #27 name=x type=Int32
                                    variable_definition #28 type=Float
                                  body
                                    call name=* safe_navigation=false forwarding=false attribute_write=false callee=#11 @14
                                      receiver
                                        local_variable_read variable=#27 type=Int32 @14
                                      arguments
                                        argument parameter=#12 @14
                                          value
                                            float value="1.5" @14
                    write @15
                      target
                        local_variable_target variable=#2 @15
                      value
                        call name=twice safe_navigation=false forwarding=false attribute_write=false callee=#17 @15
                          block
                            block_argument @15
                              expression
                                local_variable_read variable=#1 type=Proc[(Int32) -> Float] @15
                    write @16
                      target
                        local_variable_target variable=#3 @16
                      value
                        call name=twice safe_navigation=false forwarding=false attribute_write=false callee=#14 @16
                          block
                            block_argument @16
                              expression
                                nil @16
                    write @17
                      target
                        local_variable_target variable=#4 @17
                      value
                        call name=each_twice safe_navigation=false forwarding=false attribute_write=false callee=#23 @17
                          block
                            block #29 trailing_comma=false return_variable=#31 @17
                              positional_parameters
                                parameter variable=#30 @17
                              body
                                scope @17
                                  variables
                                    variable_definition #30 name=x type=Int32
                                    variable_definition #31 type=Int32
                                  body
                                    call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#8 @17
                                      receiver
                                        local_variable_read variable=#30 type=Int32 @17
                                      arguments
                                        argument parameter=#9 @17
                                          value
                                            integer value=1 @17
                    write @18
                      target
                        local_variable_target variable=#5 @18
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#6 @18
                          block
                            block_argument @18
                              expression
                                local_variable_read variable=#1 type=Proc[(Int32) -> Float] @18
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with Procs that read and assign local variables outside them after they are made" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        c = 1
        g = proc { c }
        c = nil
        h = g.call
        d = nil
        k = proc { d = 2.5 }
        d = nil
        k.call
        e = d
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Int32?
                    variable_definition #2 name=g type=Proc[() -> Int32?]
                    variable_definition #3 name=h type=Int32?
                    variable_definition #4 name=d type=Float?
                    variable_definition #5 name=k type=Proc[() -> Float]
                    variable_definition #6 name=e type=Float?
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #7 name=proc kind=builtin_def forwarding=false return_variable=#8 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #8 type=Proc
                    class @8
                      constant_path
                        constant_read name=Proc qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #9 name=call kind=def forwarding=true return_variable=#10 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[() -> Int32?]
                                    variable_definition #10 type=Int32?
                                  body
                                    proc_call forwarding=true callees=[#13] @9
                            method_definition #11 name=call kind=def forwarding=true return_variable=#12 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[() -> Float]
                                    variable_definition #12 type=Float
                                  body
                                    proc_call forwarding=true callees=[#15] @9
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        integer value=1 @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#7 @12
                          block
                            block #13 trailing_comma=false return_variable=#14 @12
                              body
                                scope @12
                                  variables
                                    variable_definition #14 type=Int32?
                                  body
                                    local_variable_read variable=#1 type=Int32? @12
                    write @13
                      target
                        local_variable_target variable=#1 @13
                      value
                        nil @13
                    write @14
                      target
                        local_variable_target variable=#3 @14
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#9 @14
                          receiver
                            local_variable_read variable=#2 type=Proc[() -> Int32?] @14
                    write @15
                      target
                        local_variable_target variable=#4 @15
                      value
                        nil @15
                    write @16
                      target
                        local_variable_target variable=#5 @16
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#7 @16
                          block
                            block #15 trailing_comma=false return_variable=#16 @16
                              body
                                scope @16
                                  variables
                                    variable_definition #16 type=Float
                                  body
                                    write @16
                                      target
                                        local_variable_target variable=#4 @16
                                      value
                                        float value="2.5" @16
                    write @17
                      target
                        local_variable_target variable=#4 @17
                      value
                        nil @17
                    call name=call safe_navigation=false forwarding=false attribute_write=false callee=#11 @18
                      receiver
                        local_variable_read variable=#5 type=Proc[() -> Float] @18
                    write @19
                      target
                        local_variable_target variable=#6 @19
                      value
                        local_variable_read variable=#4 type=Float? @19
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a block of proc that breaks" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        f = proc { break 1 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=f type=Proc[() -> never]
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #2 name=proc kind=builtin_def forwarding=false return_variable=#3 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #3 type=Proc
                    write @8
                      target
                        local_variable_target variable=#1 @8
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#2 @8
                          block
                            block #4 trailing_comma=false return_variable=#5 @8
                              body
                                scope @8
                                  variables
                                    variable_definition #5 type=never
                                  body
                                    break target=#4 @8
                                      value
                                        integer value=1 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with block_given? in a method called with and without a block" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        end
        def m = block_given?
        a = m { 1 }
        b = m
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Bool
                    variable_definition #2 name=b type=Bool
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #3 name=block_given? kind=builtin_def forwarding=false return_variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #4 type=Bool
                    method_definition #5 name=m kind=def forwarding=false return_variable=#6 @8
                      block_parameter
                        parameter variable=#7
                      body
                        scope @8
                          variables
                            variable_definition name=self type=Object
                            variable_definition #6 type=Bool
                            variable_definition #7 type=nil
                          body
                            call name=block_given? safe_navigation=false forwarding=false attribute_write=false callee=#3 @8
                    method_definition #8 name=m kind=def forwarding=false return_variable=#9 @8
                      block_parameter
                        parameter variable=#10
                      body
                        scope @8
                          variables
                            variable_definition name=self type=Object
                            variable_definition #9 type=Bool
                            variable_definition #10 type=Proc[() -> Int32]
                          body
                            call name=block_given? safe_navigation=false forwarding=false attribute_write=false callee=#3 @8
                    write @9
                      target
                        local_variable_target variable=#1 @9
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#8 @9
                          block
                            block trailing_comma=false return_variable=#11 @9
                              body
                                scope @9
                                  variables
                                    variable_definition #11 type=Int32
                                  body
                                    integer value=1 @9
                    write @10
                      target
                        local_variable_target variable=#2 @10
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#5 @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with lambdas that lambda and -> make and calls of lambda without a block literal" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
          Primitive.native_def :*, function: :mul_float, returns: Float, parameters: { other: Float }
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        l = lambda { |x| x + 1 }
        c = l.call(1)
        f = ->(y) { y * 1.5 }
        d = f.call(2)
        n = lambda
        g = lambda(&l)
        e = 1
        h = -> { e }
        e = nil
        i = h.call
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=l type=Proc[(Int32) -> Int32]
                    variable_definition #2 name=c type=Int32
                    variable_definition #3 name=f type=Proc[(Int32) -> Float]
                    variable_definition #4 name=d type=Float
                    variable_definition #5 name=n type=nil
                    variable_definition #6 name=g type=nil
                    variable_definition #7 name=e type=Int32?
                    variable_definition #8 name=h type=Proc[() -> Int32?]
                    variable_definition #9 name=i type=Int32?
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #10 name=+ kind=native_def function=add forwarding=false return_variable=#12 @6
                              positional_parameters
                                parameter variable=#11 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #11 name=other type=Int32
                                    variable_definition #12 type=Int32
                            method_definition #13 name=* kind=native_def function=mul_float forwarding=false return_variable=#15 @7
                              positional_parameters
                                parameter variable=#14 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self
                                    variable_definition #14 name=other type=Float
                                    variable_definition #15 type=Float
                    class @9
                      constant_path
                        constant_read name=Object qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #16 name=lambda kind=builtin_def forwarding=false return_variable=#17 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self
                                    variable_definition #17 type=Proc
                    class @12
                      constant_path
                        constant_read name=Proc qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #18 name=call kind=def forwarding=true return_variable=#19 @13
                              positional_parameters
                                parameter variable=#20
                              body
                                scope @13
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Int32]
                                    variable_definition #19 type=Int32
                                    variable_definition #20 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#26] @13
                                      arguments
                                        argument @13
                                          value
                                            local_variable_read variable=#20 type=Int32 @13
                            method_definition #21 name=call kind=def forwarding=true return_variable=#22 @13
                              positional_parameters
                                parameter variable=#23
                              body
                                scope @13
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Float]
                                    variable_definition #22 type=Float
                                    variable_definition #23 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#29] @13
                                      arguments
                                        argument @13
                                          value
                                            local_variable_read variable=#23 type=Int32 @13
                            method_definition #24 name=call kind=def forwarding=true return_variable=#25 @13
                              body
                                scope @13
                                  variables
                                    variable_definition name=self type=Proc[() -> Int32?]
                                    variable_definition #25 type=Int32?
                                  body
                                    proc_call forwarding=true callees=[#32] @13
                    write @15
                      target
                        local_variable_target variable=#1 @15
                      value
                        call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#16 @15
                          block
                            block #26 trailing_comma=false return_variable=#28 @15
                              positional_parameters
                                parameter variable=#27 @15
                              body
                                scope @15
                                  variables
                                    variable_definition #27 name=x type=Int32
                                    variable_definition #28 type=Int32
                                  body
                                    call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#10 @15
                                      receiver
                                        local_variable_read variable=#27 type=Int32 @15
                                      arguments
                                        argument parameter=#11 @15
                                          value
                                            integer value=1 @15
                    write @16
                      target
                        local_variable_target variable=#2 @16
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#18 @16
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32) -> Int32] @16
                          arguments
                            argument parameter=#20 @16
                              value
                                integer value=1 @16
                    write @17
                      target
                        local_variable_target variable=#3 @17
                      value
                        lambda #29 return_variable=#31 @17
                          positional_parameters
                            parameter variable=#30 @17
                          body
                            scope @17
                              variables
                                variable_definition #30 name=y type=Int32
                                variable_definition #31 type=Float
                              body
                                call name=* safe_navigation=false forwarding=false attribute_write=false callee=#13 @17
                                  receiver
                                    local_variable_read variable=#30 type=Int32 @17
                                  arguments
                                    argument parameter=#14 @17
                                      value
                                        float value="1.5" @17
                    write @18
                      target
                        local_variable_target variable=#4 @18
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#21 @18
                          receiver
                            local_variable_read variable=#3 type=Proc[(Int32) -> Float] @18
                          arguments
                            argument parameter=#23 @18
                              value
                                integer value=2 @18
                    write @19
                      target
                        local_variable_target variable=#5 @19
                      value
                        call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#16 @19
                    write @20
                      target
                        local_variable_target variable=#6 @20
                      value
                        call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#16 @20
                          block
                            block_argument @20
                              expression
                                local_variable_read variable=#1 type=Proc[(Int32) -> Int32] @20
                    write @21
                      target
                        local_variable_target variable=#7 @21
                      value
                        integer value=1 @21
                    write @22
                      target
                        local_variable_target variable=#8 @22
                      value
                        lambda #32 return_variable=#33 @22
                          body
                            scope @22
                              variables
                                variable_definition #33 type=Int32?
                              body
                                local_variable_read variable=#7 type=Int32? @22
                    write @23
                      target
                        local_variable_target variable=#7 @23
                      value
                        nil @23
                    write @24
                      target
                        local_variable_target variable=#9 @24
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#24 @24
                          receiver
                            local_variable_read variable=#8 type=Proc[() -> Int32?] @24
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with lambdas that calls and a yield pass a number of arguments they do not take" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def two = yield(1, 2)
        k = ->(a, b = 2) { a + b }
        p1 = k.call(1)
        p2 = k.call(1, 3)
        p3 = k.call(1.5, 2, 3)
        q = two(&->(a) { a })
        r = two { |a| a }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=k type=Proc[(Int32, Int32) -> Int32]
                    variable_definition #2 name=p1 type=Int32
                    variable_definition #3 name=p2 type=Int32
                    variable_definition #4 name=p3 type=nil
                    variable_definition #5 name=q type=nil
                    variable_definition #6 name=r type=Int32
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #7 name=+ kind=native_def function=add forwarding=false return_variable=#9 @6
                              positional_parameters
                                parameter variable=#8 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #8 name=other type=Int32
                                    variable_definition #9 type=Int32
                    class @8
                      constant_path
                        constant_read name=Proc qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #10 name=call kind=def forwarding=true return_variable=#11 @9
                              positional_parameters
                                parameter variable=#12
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, Int32) -> Int32]
                                    variable_definition #11 type=Int32
                                    variable_definition #12 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#28] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#12 type=Int32 @9
                            method_definition #13 name=call kind=def forwarding=true return_variable=#14 @9
                              positional_parameters
                                parameter variable=#15
                                parameter variable=#16
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, Int32) -> Int32]
                                    variable_definition #14 type=Int32
                                    variable_definition #15 type=Int32
                                    variable_definition #16 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#28] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#15 type=Int32 @9
                                        argument @9
                                          value
                                            local_variable_read variable=#16 type=Int32 @9
                            method_definition #17 name=call kind=def forwarding=true return_variable=#18 @9
                              positional_parameters
                                parameter variable=#19
                                parameter variable=#20
                                parameter variable=#21
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, Int32) -> Int32]
                                    variable_definition #18 type=never
                                    variable_definition #19 type=Float
                                    variable_definition #20 type=Int32
                                    variable_definition #21 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#28] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#19 type=Float @9
                                        argument @9
                                          value
                                            local_variable_read variable=#20 type=Int32 @9
                                        argument @9
                                          value
                                            local_variable_read variable=#21 type=Int32 @9
                    method_definition #22 name=two kind=def forwarding=false return_variable=#23 @11
                      block_parameter
                        parameter variable=#24
                      body
                        scope @11
                          variables
                            variable_definition name=self type=Object
                            variable_definition #23 type=never
                            variable_definition #24
                          body
                            yield block_parameter=#24 callees=[#32] @11
                              arguments
                                argument @11
                                  value
                                    integer value=1 @11
                                argument @11
                                  value
                                    integer value=2 @11
                    method_definition #25 name=two kind=def forwarding=false return_variable=#26 @11
                      block_parameter
                        parameter variable=#27
                      body
                        scope @11
                          variables
                            variable_definition name=self type=Object
                            variable_definition #26 type=Int32
                            variable_definition #27 type=Proc[(Int32) -> Int32]
                          body
                            yield block_parameter=#27 callees=[#35] @11
                              arguments
                                argument @11
                                  value
                                    integer value=1 @11
                                argument @11
                                  value
                                    integer value=2 @11
                    write @12
                      target
                        local_variable_target variable=#1 @12
                      value
                        lambda #28 return_variable=#31 @12
                          positional_parameters
                            parameter variable=#29 @12
                            parameter variable=#30 @12
                              value
                                integer value=2 @12
                          body
                            scope @12
                              variables
                                variable_definition #29 name=a type=Int32
                                variable_definition #30 name=b type=Int32
                                variable_definition #31 type=Int32
                              body
                                call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#7 @12
                                  receiver
                                    local_variable_read variable=#29 type=Int32 @12
                                  arguments
                                    argument parameter=#8 @12
                                      value
                                        local_variable_read variable=#30 type=Int32 @12
                    write @13
                      target
                        local_variable_target variable=#2 @13
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#10 @13
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32, Int32) -> Int32] @13
                          arguments
                            argument parameter=#12 @13
                              value
                                integer value=1 @13
                    write @14
                      target
                        local_variable_target variable=#3 @14
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#13 @14
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32, Int32) -> Int32] @14
                          arguments
                            argument parameter=#15 @14
                              value
                                integer value=1 @14
                            argument parameter=#16 @14
                              value
                                integer value=3 @14
                    write @15
                      target
                        local_variable_target variable=#4 @15
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#17 @15
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32, Int32) -> Int32] @15
                          arguments
                            argument parameter=#19 @15
                              value
                                float value="1.5" @15
                            argument parameter=#20 @15
                              value
                                integer value=2 @15
                            argument parameter=#21 @15
                              value
                                integer value=3 @15
                    write @16
                      target
                        local_variable_target variable=#5 @16
                      value
                        call name=two safe_navigation=false forwarding=false attribute_write=false callee=#22 @16
                          block
                            block_argument @16
                              expression
                                lambda #32 return_variable=#34 @16
                                  positional_parameters
                                    parameter variable=#33 @16
                                  body
                                    scope @16
                                      variables
                                        variable_definition #33 name=a
                                        variable_definition #34
                                      body
                                        local_variable_read variable=#33 @16
                    write @17
                      target
                        local_variable_target variable=#6 @17
                      value
                        call name=two safe_navigation=false forwarding=false attribute_write=false callee=#25 @17
                          block
                            block #35 trailing_comma=false return_variable=#37 @17
                              positional_parameters
                                parameter variable=#36 @17
                              body
                                scope @17
                                  variables
                                    variable_definition #36 name=a type=Int32
                                    variable_definition #37 type=Int32
                                  body
                                    local_variable_read variable=#36 type=Int32 @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with returns, breaks and nexts that end lambdas" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def once = yield
        def r1 = (l = lambda { return 1.5 }; l.call; 7)
        s = r1
        t = -> { break 2 }.call
        u = lambda { next 3 }.call
        w = -> { return 2.5 }.call
        v = lambda { once { return nil }; 1 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=s type=Int32
                    variable_definition #2 name=t type=Int32
                    variable_definition #3 name=u type=Int32
                    variable_definition #4 name=w type=Float
                    variable_definition #5 name=v type=Proc[() -> Int32?]
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #6 name=lambda kind=builtin_def forwarding=false return_variable=#7 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #7 type=Proc
                    class @8
                      constant_path
                        constant_read name=Proc qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #8 name=call kind=def forwarding=true return_variable=#9 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[() -> Float]
                                    variable_definition #9 type=Float
                                  body
                                    proc_call forwarding=true callees=[#22] @9
                            method_definition #10 name=call kind=def forwarding=true return_variable=#11 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[() -> Int32]
                                    variable_definition #11 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#24] @9
                            method_definition #12 name=call kind=def forwarding=true return_variable=#13 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[() -> Int32]
                                    variable_definition #13 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#26] @9
                            method_definition #14 name=call kind=def forwarding=true return_variable=#15 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[() -> Float]
                                    variable_definition #15 type=Float
                                  body
                                    proc_call forwarding=true callees=[#28] @9
                    method_definition #16 name=once kind=def forwarding=false return_variable=#17 @11
                      block_parameter
                        parameter variable=#18
                      body
                        scope @11
                          variables
                            variable_definition name=self type=Object
                            variable_definition #17 type=never
                            variable_definition #18 type=Proc[() -> never]
                          body
                            yield block_parameter=#18 callees=[#32] @11
                    method_definition #19 name=r1 kind=def forwarding=false return_variable=#21 @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=Object
                            variable_definition #20 name=l type=Proc[() -> Float]
                            variable_definition #21 type=Int32
                          body
                            write @12
                              target
                                local_variable_target variable=#20 @12
                              value
                                call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#6 @12
                                  block
                                    block #22 trailing_comma=false return_variable=#23 @12
                                      body
                                        scope @12
                                          variables
                                            variable_definition #23 type=Float
                                          body
                                            return target=#22 @12
                                              value
                                                float value="1.5" @12
                            call name=call safe_navigation=false forwarding=false attribute_write=false callee=#8 @12
                              receiver
                                local_variable_read variable=#20 type=Proc[() -> Float] @12
                            integer value=7 @12
                    write @13
                      target
                        local_variable_target variable=#1 @13
                      value
                        call name=r1 safe_navigation=false forwarding=false attribute_write=false callee=#19 @13
                    write @14
                      target
                        local_variable_target variable=#2 @14
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#10 @14
                          receiver
                            lambda #24 return_variable=#25 @14
                              body
                                scope @14
                                  variables
                                    variable_definition #25 type=Int32
                                  body
                                    break target=#24 @14
                                      value
                                        integer value=2 @14
                    write @15
                      target
                        local_variable_target variable=#3 @15
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#12 @15
                          receiver
                            call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#6 @15
                              block
                                block #26 trailing_comma=false return_variable=#27 @15
                                  body
                                    scope @15
                                      variables
                                        variable_definition #27 type=Int32
                                      body
                                        next target=#26 @15
                                          value
                                            integer value=3 @15
                    write @16
                      target
                        local_variable_target variable=#4 @16
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#14 @16
                          receiver
                            lambda #28 return_variable=#29 @16
                              body
                                scope @16
                                  variables
                                    variable_definition #29 type=Float
                                  body
                                    return target=#28 @16
                                      value
                                        float value="2.5" @16
                    write @17
                      target
                        local_variable_target variable=#5 @17
                      value
                        call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#6 @17
                          block
                            block #30 trailing_comma=false return_variable=#31 @17
                              body
                                scope @17
                                  variables
                                    variable_definition #31 type=Int32?
                                  body
                                    call name=once safe_navigation=false forwarding=false attribute_write=false callee=#16 @17
                                      block
                                        block #32 trailing_comma=false return_variable=#33 @17
                                          body
                                            scope @17
                                              variables
                                                variable_definition #33 type=never
                                              body
                                                return target=#30 @17
                                                  value
                                                    nil @17
                                    integer value=1 @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls that pass a number of positional arguments the method does not take" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a, b = 2) = a
        c = m(1)
        d = m(1.5, 2, 3)
        e = m
        f = m(1, 2, 3) { break 2 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Int32
                    variable_definition #2 name=d type=nil
                    variable_definition #3 name=e type=nil
                    variable_definition #4 name=f type=nil
                  body
        #{prelude_classes}
                    method_definition #5 name=m kind=def forwarding=false return_variable=#8 @5
                      positional_parameters
                        parameter variable=#6 @5
                        parameter variable=#7 @5
                          value
                            integer value=2 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #6 name=a type=Int32
                            variable_definition #7 name=b type=Int32
                            variable_definition #8 type=Int32
                          body
                            local_variable_read variable=#6 type=Int32 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#5 @6
                          arguments
                            argument parameter=#6 @6
                              value
                                integer value=1 @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#5 @7
                          arguments
                            argument @7
                              value
                                float value="1.5" @7
                            argument @7
                              value
                                integer value=2 @7
                            argument @7
                              value
                                integer value=3 @7
                    write @8
                      target
                        local_variable_target variable=#3 @8
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#5 @8
                    write @9
                      target
                        local_variable_target variable=#4 @9
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#5 @9
                          arguments
                            argument @9
                              value
                                integer value=1 @9
                            argument @9
                              value
                                integer value=2 @9
                            argument @9
                              value
                                integer value=3 @9
                          block
                            block #9 trailing_comma=false return_variable=#10 @9
                              body
                                scope @9
                                  variables
                                    variable_definition #10 type=never
                                  body
                                    break target=#9 @9
                                      value
                                        integer value=2 @9
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls that pass keyword arguments the method does not take and miss a required one" do
      let(:source) { <<~RUBY }
        #{prelude}def n(a, k:, j: 1) = a
        g = n(1, k: 2)
        h = n(1)
        i = n(1, k: 2, l: 3)
        def o(a) = a
        r = o(1, k: 1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=g type=Int32
                    variable_definition #2 name=h type=nil
                    variable_definition #3 name=i type=nil
                    variable_definition #4 name=r type=nil
                  body
        #{prelude_classes}
                    method_definition #5 name=n kind=def forwarding=false return_variable=#9 @5
                      positional_parameters
                        parameter variable=#6 @5
                      keyword_parameters
                        parameter variable=#7 @5
                        parameter variable=#8 @5
                          value
                            integer value=1 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #6 name=a type=Int32
                            variable_definition #7 name=k type=Int32
                            variable_definition #8 name=j type=Int32
                            variable_definition #9 type=Int32
                          body
                            local_variable_read variable=#6 type=Int32 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=n safe_navigation=false forwarding=false attribute_write=false callee=#5 @6
                          arguments
                            argument parameter=#6 @6
                              value
                                integer value=1 @6
                            argument name=k parameter=#7 @6
                              value
                                integer value=2 @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        call name=n safe_navigation=false forwarding=false attribute_write=false callee=#5 @7
                          arguments
                            argument @7
                              value
                                integer value=1 @7
                    write @8
                      target
                        local_variable_target variable=#3 @8
                      value
                        call name=n safe_navigation=false forwarding=false attribute_write=false callee=#5 @8
                          arguments
                            argument @8
                              value
                                integer value=1 @8
                            argument name=k @8
                              value
                                integer value=2 @8
                            argument name=l @8
                              value
                                integer value=3 @8
                    method_definition #10 name=o kind=def forwarding=false return_variable=#12 @9
                      positional_parameters
                        parameter variable=#11 @9
                      body
                        scope @9
                          variables
                            variable_definition name=self
                            variable_definition #11 name=a
                            variable_definition #12
                          body
                            local_variable_read variable=#11 @9
                    write @10
                      target
                        local_variable_target variable=#4 @10
                      value
                        call name=o safe_navigation=false forwarding=false attribute_write=false callee=#10 @10
                          arguments
                            argument @10
                              value
                                integer value=1 @10
                            argument name=k @10
                              value
                                integer value=1 @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a native_def and a builtin_def that pass arguments they do not take" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        end
        class Integer
          Primitive.native_def :+, function: :add, returns: Int, parameters: { other: Int }
        end
        q = 1.+(2, 3)
        r = 1.+
        s = 1.+(2, k: 3)
        t = block_given?(1)
        b = true
        n = (b ? 1 : nil)
        u = 1.+(n, 3)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=q type=nil
                    variable_definition #2 name=r type=nil
                    variable_definition #3 name=s type=nil
                    variable_definition #4 name=t type=nil
                    variable_definition #5 name=b type=Bool
                    variable_definition #6 name=n type=Int32?
                    variable_definition #7 name=u type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #8 name=block_given? kind=builtin_def forwarding=false return_variable=#9 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #9 type=Bool
                    class @8
                      constant_path
                        constant_read name=Integer qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #10 name=+ kind=native_def function=add forwarding=false return_variable=#12 @9
                              positional_parameters
                                parameter variable=#11 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self
                                    variable_definition #11 name=other type=Int32
                                    variable_definition #12 type=Int32
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#10 @11
                          receiver
                            integer value=1 @11
                          arguments
                            argument @11
                              value
                                integer value=2 @11
                            argument @11
                              value
                                integer value=3 @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#10 @12
                          receiver
                            integer value=1 @12
                    write @13
                      target
                        local_variable_target variable=#3 @13
                      value
                        call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#10 @13
                          receiver
                            integer value=1 @13
                          arguments
                            argument @13
                              value
                                integer value=2 @13
                            argument name=k @13
                              value
                                integer value=3 @13
                    write @14
                      target
                        local_variable_target variable=#4 @14
                      value
                        call name=block_given? safe_navigation=false forwarding=false attribute_write=false callee=#8 @14
                          arguments
                            argument @14
                              value
                                integer value=1 @14
                    write @15
                      target
                        local_variable_target variable=#5 @15
                      value
                        true @15
                    write @16
                      target
                        local_variable_target variable=#6 @16
                      value
                        if @16
                          predicate
                            local_variable_read variable=#5 type=Bool @16
                          statements reachable=true
                            integer value=1 @16
                          subsequent reachable=true
                            nil @16
                    write @17
                      target
                        local_variable_target variable=#7 @17
                      value
                        call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#10 @17
                          receiver
                            integer value=1 @17
                          arguments
                            argument @17
                              value
                                local_variable_read variable=#6 type=Int32? @17
                            argument @17
                              value
                                integer value=3 @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls of a method that forwards arguments with ... and a call that misses its parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def g(b = 0) = b
        def f(a, ...) = g(...)
        u = f(1, 2)
        v = f(1)
        w = f
      RUBY
      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=u type=Int32
                    variable_definition #2 name=v type=Int32
                    variable_definition #3 name=w type=nil
                  body
        #{prelude_classes}
                    method_definition #4 name=g kind=def forwarding=false return_variable=#6 @5
                      positional_parameters
                        parameter variable=#5 @5
                          value
                            integer value=0 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 name=b type=Int32
                            variable_definition #6 type=Int32
                          body
                            local_variable_read variable=#5 type=Int32 @5
                    method_definition #7 name=g kind=def forwarding=false return_variable=#9 @5
                      positional_parameters
                        parameter variable=#8 @5
                          value
                            integer value=0 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #8 name=b type=Int32
                            variable_definition #9 type=Int32
                          body
                            local_variable_read variable=#8 type=Int32 @5
                    method_definition #10 name=f kind=def forwarding=true return_variable=#12 @6
                      positional_parameters
                        parameter variable=#11 @6
                        parameter variable=#13
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #11 name=a type=Int32
                            variable_definition #12 type=Int32
                            variable_definition #13 type=Int32
                          body
                            call name=g safe_navigation=false forwarding=true attribute_write=false callee=#4 @6
                              arguments
                                argument parameter=#5 @6
                                  value
                                    local_variable_read variable=#13 type=Int32 @6
                    method_definition #14 name=f kind=def forwarding=true return_variable=#16 @6
                      positional_parameters
                        parameter variable=#15 @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=Object
                            variable_definition #15 name=a type=Int32
                            variable_definition #16 type=Int32
                          body
                            call name=g safe_navigation=false forwarding=true attribute_write=false callee=#7 @6
                    write @7
                      target
                        local_variable_target variable=#1 @7
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#10 @7
                          arguments
                            argument parameter=#11 @7
                              value
                                integer value=1 @7
                            argument parameter=#13 @7
                              value
                                integer value=2 @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#14 @8
                          arguments
                            argument parameter=#15 @8
                              value
                                integer value=1 @8
                    write @9
                      target
                        local_variable_target variable=#3 @9
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#10 @9
      TEXT
      it { is_expected.to eq(expected_text) }
    end
    context "with calls on a receiver that may be nil whose paths do not take the arguments" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def h(n) = 1
          def x=(p, q)
          end
        end
        class NilClass
          def h = 2.5
        end
        t = true
        x = (t ? 1 : nil)
        y = x.h(1)
        z = x.h
        a = x.h(1, 2)
        b = x&.h(1, 2)
        c = (1.x = 2)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=x type=Int32?
                    variable_definition #3 name=y type=Int32
                    variable_definition #4 name=z type=Float
                    variable_definition #5 name=a type=nil
                    variable_definition #6 name=b type=nil
                    variable_definition #7 name=c type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #8 name=h kind=def forwarding=false return_variable=#10 @6
                              positional_parameters
                                parameter variable=#9 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #9 name=n type=Int32
                                    variable_definition #10 type=Int32
                                  body
                                    integer value=1 @6
                            method_definition #11 name=x= kind=def forwarding=false return_variable=#14 @7
                              positional_parameters
                                parameter variable=#12 @7
                                parameter variable=#13 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self
                                    variable_definition #12 name=p
                                    variable_definition #13 name=q
                                    variable_definition #14
                    class @10
                      constant_path
                        constant_read name=NilClass qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:NilClass>
                          body
                            method_definition #15 name=h kind=def forwarding=false return_variable=#16 @11
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=nil
                                    variable_definition #16 type=Float
                                  body
                                    float value="2.5" @11
                    write @13
                      target
                        local_variable_target variable=#1 @13
                      value
                        true @13
                    write @14
                      target
                        local_variable_target variable=#2 @14
                      value
                        if @14
                          predicate
                            local_variable_read variable=#1 type=Bool @14
                          statements reachable=true
                            integer value=1 @14
                          subsequent reachable=true
                            nil @14
                    write @15
                      target
                        local_variable_target variable=#3 @15
                      value
                        call name=h safe_navigation=false forwarding=false attribute_write=false callee=#8 nil_callee=#15 @15
                          receiver
                            local_variable_read variable=#2 type=Int32? @15
                          arguments
                            argument parameter=#9 @15
                              value
                                integer value=1 @15
                    write @16
                      target
                        local_variable_target variable=#4 @16
                      value
                        call name=h safe_navigation=false forwarding=false attribute_write=false callee=#8 nil_callee=#15 @16
                          receiver
                            local_variable_read variable=#2 type=Int32? @16
                    write @17
                      target
                        local_variable_target variable=#5 @17
                      value
                        call name=h safe_navigation=false forwarding=false attribute_write=false callee=#8 nil_callee=#15 @17
                          receiver
                            local_variable_read variable=#2 type=Int32? @17
                          arguments
                            argument @17
                              value
                                integer value=1 @17
                            argument @17
                              value
                                integer value=2 @17
                    write @18
                      target
                        local_variable_target variable=#6 @18
                      value
                        call name=h safe_navigation=true forwarding=false attribute_write=false callee=#8 @18
                          receiver
                            local_variable_read variable=#2 type=Int32? @18
                          arguments reachable=true
                            argument @18
                              value
                                integer value=1 @18
                            argument @18
                              value
                                integer value=2 @18
                    write @19
                      target
                        local_variable_target variable=#7 @19
                      value
                        call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#11 @19
                          receiver
                            integer value=1 @19
                          arguments
                            argument @19
                              value
                                integer value=2 @19
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call that passes too many arguments to a method whose first tuple is left out at the end" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a) = a
        x = nil
        while true
          y = m(x)
          x = 1
        end
        z = m(1, 2)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Int32?
                    variable_definition #2 name=y type=Int32?
                    variable_definition #3 name=z type=nil
                  body
        #{prelude_classes}
                    method_definition #4 name=m kind=def forwarding=false return_variable=#6 @5
                      positional_parameters
                        parameter variable=#5 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 name=a type=Int32?
                            variable_definition #6 type=Int32?
                          body
                            local_variable_read variable=#5 type=Int32? @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        nil @6
                    while begin_modifier=false @7
                      predicate
                        true @7
                      statements reachable=true
                        write @8
                          target
                            local_variable_target variable=#2 @8
                          value
                            call name=m safe_navigation=false forwarding=false attribute_write=false callee=#4 @8
                              arguments
                                argument parameter=#5 @8
                                  value
                                    local_variable_read variable=#1 type=Int32? @8
                        write @9
                          target
                            local_variable_target variable=#1 @9
                          value
                            integer value=1 @9
                    write @11
                      target
                        local_variable_target variable=#3 @11
                      value
                        call name=m safe_navigation=false forwarding=false attribute_write=false callee=#4 @11
                          arguments
                            argument @11
                              value
                                integer value=1 @11
                            argument @11
                              value
                                integer value=2 @11
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with blocks that take keyword parameters from yields that pass and omit their keyword" do
      let(:source) { <<~RUBY }
        #{prelude}def y1 = yield(1, k: 2.5)
        a = y1 { |x, k:| k }
        def y2 = yield(1)
        b = y2 { |x, k: 2| k }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Float
                    variable_definition #2 name=b type=Int32
                  body
        #{prelude_classes}
                    method_definition #3 name=y1 kind=def forwarding=false return_variable=#4 @5
                      block_parameter
                        parameter variable=#5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 type=Float
                            variable_definition #5 type=Proc[(Int32, k: Float) -> Float]
                          body
                            yield block_parameter=#5 callees=[#6] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                                argument name=k @5
                                  value
                                    float value="2.5" @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=y1 safe_navigation=false forwarding=false attribute_write=false callee=#3 @6
                          block
                            block #6 trailing_comma=false return_variable=#9 @6
                              positional_parameters
                                parameter variable=#7 @6
                              keyword_parameters
                                parameter variable=#8 @6
                              body
                                scope @6
                                  variables
                                    variable_definition #7 name=x type=Int32
                                    variable_definition #8 name=k type=Float
                                    variable_definition #9 type=Float
                                  body
                                    local_variable_read variable=#8 type=Float @6
                    method_definition #10 name=y2 kind=def forwarding=false return_variable=#11 @7
                      block_parameter
                        parameter variable=#12
                      body
                        scope @7
                          variables
                            variable_definition name=self type=Object
                            variable_definition #11 type=Int32
                            variable_definition #12 type=Proc[(Int32, k: Int32) -> Int32]
                          body
                            yield block_parameter=#12 callees=[#13] @7
                              arguments
                                argument @7
                                  value
                                    integer value=1 @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        call name=y2 safe_navigation=false forwarding=false attribute_write=false callee=#10 @8
                          block
                            block #13 trailing_comma=false return_variable=#16 @8
                              positional_parameters
                                parameter variable=#14 @8
                              keyword_parameters
                                parameter variable=#15 @8
                                  value
                                    integer value=2 @8
                              body
                                scope @8
                                  variables
                                    variable_definition #14 name=x type=Int32
                                    variable_definition #15 name=k type=Int32
                                    variable_definition #16 type=Int32
                                  body
                                    local_variable_read variable=#15 type=Int32 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with blocks that yields pass no required keyword, an unknown keyword and a keyword they do not take" do
      let(:source) { <<~RUBY }
        #{prelude}def y3 = yield(1)
        c = y3 { |x, k:| x }
        def y4 = yield(1, j: 2)
        d = y4 { |x, k: 1| x }
        def y5 = yield(1, k: 2)
        e = y5 { |x| x }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=nil
                    variable_definition #2 name=d type=nil
                    variable_definition #3 name=e type=nil
                  body
        #{prelude_classes}
                    method_definition #4 name=y3 kind=def forwarding=false return_variable=#5 @5
                      block_parameter
                        parameter variable=#6
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 type=never
                            variable_definition #6
                          body
                            yield block_parameter=#6 callees=[#7] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=y3 safe_navigation=false forwarding=false attribute_write=false callee=#4 @6
                          block
                            block #7 trailing_comma=false return_variable=#10 @6
                              positional_parameters
                                parameter variable=#8 @6
                              keyword_parameters
                                parameter variable=#9 @6
                              body
                                scope @6
                                  variables
                                    variable_definition #8 name=x
                                    variable_definition #9 name=k
                                    variable_definition #10
                                  body
                                    local_variable_read variable=#8 @6
                    method_definition #11 name=y4 kind=def forwarding=false return_variable=#12 @7
                      block_parameter
                        parameter variable=#13
                      body
                        scope @7
                          variables
                            variable_definition name=self type=Object
                            variable_definition #12 type=never
                            variable_definition #13
                          body
                            yield block_parameter=#13 callees=[#14] @7
                              arguments
                                argument @7
                                  value
                                    integer value=1 @7
                                argument name=j @7
                                  value
                                    integer value=2 @7
                    write @8
                      target
                        local_variable_target variable=#2 @8
                      value
                        call name=y4 safe_navigation=false forwarding=false attribute_write=false callee=#11 @8
                          block
                            block #14 trailing_comma=false return_variable=#17 @8
                              positional_parameters
                                parameter variable=#15 @8
                              keyword_parameters
                                parameter variable=#16 @8
                                  value
                                    integer value=1 @8
                              body
                                scope @8
                                  variables
                                    variable_definition #15 name=x
                                    variable_definition #16 name=k
                                    variable_definition #17
                                  body
                                    local_variable_read variable=#15 @8
                    method_definition #18 name=y5 kind=def forwarding=false return_variable=#19 @9
                      block_parameter
                        parameter variable=#20
                      body
                        scope @9
                          variables
                            variable_definition name=self type=Object
                            variable_definition #19 type=never
                            variable_definition #20
                          body
                            yield block_parameter=#20 callees=[#21] @9
                              arguments
                                argument @9
                                  value
                                    integer value=1 @9
                                argument name=k @9
                                  value
                                    integer value=2 @9
                    write @10
                      target
                        local_variable_target variable=#3 @10
                      value
                        call name=y5 safe_navigation=false forwarding=false attribute_write=false callee=#18 @10
                          block
                            block #21 trailing_comma=false return_variable=#23 @10
                              positional_parameters
                                parameter variable=#22 @10
                              body
                                scope @10
                                  variables
                                    variable_definition #22 name=x
                                    variable_definition #23
                                  body
                                    local_variable_read variable=#22 @10
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a Proc whose calls pass nil to its keyword, omit it and pass an unknown keyword" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        pr = proc { |x, k: 1| k }
        f = pr.call(1, k: nil)
        g = pr.call(1)
        h = pr.call(1, j: 2)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=pr type=Proc[(Int32, k: Int32?) -> Int32?]
                    variable_definition #2 name=f type=Int32?
                    variable_definition #3 name=g type=Int32?
                    variable_definition #4 name=h type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #5 name=proc kind=builtin_def forwarding=false return_variable=#6 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #6 type=Proc
                    class @8
                      constant_path
                        constant_read name=Proc qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #7 name=call kind=def forwarding=true return_variable=#8 @9
                              positional_parameters
                                parameter variable=#9
                              keyword_parameters
                                parameter variable=#10
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, k: Int32?) -> Int32?]
                                    variable_definition #8 type=Int32?
                                    variable_definition #9 type=Int32
                                    variable_definition #10 name=k type=nil
                                  body
                                    proc_call forwarding=true callees=[#18] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#9 type=Int32 @9
                                        argument name=k @9
                                          value
                                            local_variable_read variable=#10 type=nil @9
                            method_definition #11 name=call kind=def forwarding=true return_variable=#12 @9
                              positional_parameters
                                parameter variable=#13
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, k: Int32?) -> Int32?]
                                    variable_definition #12 type=Int32?
                                    variable_definition #13 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#18] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#13 type=Int32 @9
                            method_definition #14 name=call kind=def forwarding=true return_variable=#15 @9
                              positional_parameters
                                parameter variable=#16
                              keyword_parameters
                                parameter variable=#17
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, k: Int32?) -> Int32?]
                                    variable_definition #15 type=never
                                    variable_definition #16 type=Int32
                                    variable_definition #17 name=j type=Int32
                                  body
                                    proc_call forwarding=true callees=[#18] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#16 type=Int32 @9
                                        argument name=j @9
                                          value
                                            local_variable_read variable=#17 type=Int32 @9
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#5 @11
                          block
                            block #18 trailing_comma=false return_variable=#21 @11
                              positional_parameters
                                parameter variable=#19 @11
                              keyword_parameters
                                parameter variable=#20 @11
                                  value
                                    integer value=1 @11
                              body
                                scope @11
                                  variables
                                    variable_definition #19 name=x type=Int32
                                    variable_definition #20 name=k type=Int32?
                                    variable_definition #21 type=Int32?
                                  body
                                    local_variable_read variable=#20 type=Int32? @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#7 @12
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32, k: Int32?) -> Int32?] @12
                          arguments
                            argument parameter=#9 @12
                              value
                                integer value=1 @12
                            argument name=k parameter=#10 @12
                              value
                                nil @12
                    write @13
                      target
                        local_variable_target variable=#3 @13
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#11 @13
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32, k: Int32?) -> Int32?] @13
                          arguments
                            argument parameter=#13 @13
                              value
                                integer value=1 @13
                    write @14
                      target
                        local_variable_target variable=#4 @14
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#14 @14
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32, k: Int32?) -> Int32?] @14
                          arguments
                            argument parameter=#16 @14
                              value
                                integer value=1 @14
                            argument name=j parameter=#17 @14
                              value
                                integer value=2 @14
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with lambdas whose calls pass, omit and do not take their keyword and positional arguments" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        l = ->(x, k:) { k }
        i = l.call(1, k: 2)
        j = l.call(1)
        m = lambda { |x, k: 1| k }
        n = m.call(1)
        o = m.call(1, 2)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=l type=Proc[(Int32, k: Int32) -> Int32]
                    variable_definition #2 name=i type=Int32
                    variable_definition #3 name=j type=nil
                    variable_definition #4 name=m type=Proc[(Int32, k: Int32) -> Int32]
                    variable_definition #5 name=n type=Int32
                    variable_definition #6 name=o type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #7 name=lambda kind=builtin_def forwarding=false return_variable=#8 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #8 type=Proc
                    class @8
                      constant_path
                        constant_read name=Proc qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #9 name=call kind=def forwarding=true return_variable=#10 @9
                              positional_parameters
                                parameter variable=#11
                              keyword_parameters
                                parameter variable=#12
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, k: Int32) -> Int32]
                                    variable_definition #10 type=Int32
                                    variable_definition #11 type=Int32
                                    variable_definition #12 name=k type=Int32
                                  body
                                    proc_call forwarding=true callees=[#23] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#11 type=Int32 @9
                                        argument name=k @9
                                          value
                                            local_variable_read variable=#12 type=Int32 @9
                            method_definition #13 name=call kind=def forwarding=true return_variable=#14 @9
                              positional_parameters
                                parameter variable=#15
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, k: Int32) -> Int32]
                                    variable_definition #14 type=never
                                    variable_definition #15 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#23] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#15 type=Int32 @9
                            method_definition #16 name=call kind=def forwarding=true return_variable=#17 @9
                              positional_parameters
                                parameter variable=#18
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, k: Int32) -> Int32]
                                    variable_definition #17 type=Int32
                                    variable_definition #18 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#27] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#18 type=Int32 @9
                            method_definition #19 name=call kind=def forwarding=true return_variable=#20 @9
                              positional_parameters
                                parameter variable=#21
                                parameter variable=#22
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(Int32, k: Int32) -> Int32]
                                    variable_definition #20 type=never
                                    variable_definition #21 type=Int32
                                    variable_definition #22 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#27] @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#21 type=Int32 @9
                                        argument @9
                                          value
                                            local_variable_read variable=#22 type=Int32 @9
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        lambda #23 return_variable=#26 @11
                          positional_parameters
                            parameter variable=#24 @11
                          keyword_parameters
                            parameter variable=#25 @11
                          body
                            scope @11
                              variables
                                variable_definition #24 name=x type=Int32
                                variable_definition #25 name=k type=Int32
                                variable_definition #26 type=Int32
                              body
                                local_variable_read variable=#25 type=Int32 @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#9 @12
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32, k: Int32) -> Int32] @12
                          arguments
                            argument parameter=#11 @12
                              value
                                integer value=1 @12
                            argument name=k parameter=#12 @12
                              value
                                integer value=2 @12
                    write @13
                      target
                        local_variable_target variable=#3 @13
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#13 @13
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32, k: Int32) -> Int32] @13
                          arguments
                            argument parameter=#15 @13
                              value
                                integer value=1 @13
                    write @14
                      target
                        local_variable_target variable=#4 @14
                      value
                        call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#7 @14
                          block
                            block #27 trailing_comma=false return_variable=#30 @14
                              positional_parameters
                                parameter variable=#28 @14
                              keyword_parameters
                                parameter variable=#29 @14
                                  value
                                    integer value=1 @14
                              body
                                scope @14
                                  variables
                                    variable_definition #28 name=x type=Int32
                                    variable_definition #29 name=k type=Int32
                                    variable_definition #30 type=Int32
                                  body
                                    local_variable_read variable=#29 type=Int32 @14
                    write @15
                      target
                        local_variable_target variable=#5 @15
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#16 @15
                          receiver
                            local_variable_read variable=#4 type=Proc[(Int32, k: Int32) -> Int32] @15
                          arguments
                            argument parameter=#18 @15
                              value
                                integer value=1 @15
                    write @16
                      target
                        local_variable_target variable=#6 @16
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#19 @16
                          receiver
                            local_variable_read variable=#4 type=Proc[(Int32, k: Int32) -> Int32] @16
                          arguments
                            argument parameter=#21 @16
                              value
                                integer value=1 @16
                            argument parameter=#22 @16
                              value
                                integer value=2 @16
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that yields a keyword to blocks that take it, take no keyword and take another keyword" do
      let(:source) { <<~RUBY }
        #{prelude}def y6 = yield(1, k: 2)
        q = y6 { |x, k: 1| k }
        r = y6 { |x| 1 }
        s = y6 { |x, j: 1| 1 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=q type=Int32
                    variable_definition #2 name=r type=nil
                    variable_definition #3 name=s type=nil
                  body
        #{prelude_classes}
                    method_definition #4 name=y6 kind=def forwarding=false return_variable=#5 @5
                      block_parameter
                        parameter variable=#6
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 type=Int32
                            variable_definition #6 type=Proc[(Int32, k: Int32) -> Int32]
                          body
                            yield block_parameter=#6 callees=[#13] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                                argument name=k @5
                                  value
                                    integer value=2 @5
                    method_definition #7 name=y6 kind=def forwarding=false return_variable=#8 @5
                      block_parameter
                        parameter variable=#9
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #8 type=never
                            variable_definition #9
                          body
                            yield block_parameter=#9 callees=[#20] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                                argument name=k @5
                                  value
                                    integer value=2 @5
                    method_definition #10 name=y6 kind=def forwarding=false return_variable=#11 @5
                      block_parameter
                        parameter variable=#12
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #11 type=never
                            variable_definition #12
                          body
                            yield block_parameter=#12 callees=[#17] @5
                              arguments
                                argument @5
                                  value
                                    integer value=1 @5
                                argument name=k @5
                                  value
                                    integer value=2 @5
                    write @6
                      target
                        local_variable_target variable=#1 @6
                      value
                        call name=y6 safe_navigation=false forwarding=false attribute_write=false callee=#4 @6
                          block
                            block #13 trailing_comma=false return_variable=#16 @6
                              positional_parameters
                                parameter variable=#14 @6
                              keyword_parameters
                                parameter variable=#15 @6
                                  value
                                    integer value=1 @6
                              body
                                scope @6
                                  variables
                                    variable_definition #14 name=x type=Int32
                                    variable_definition #15 name=k type=Int32
                                    variable_definition #16 type=Int32
                                  body
                                    local_variable_read variable=#15 type=Int32 @6
                    write @7
                      target
                        local_variable_target variable=#2 @7
                      value
                        call name=y6 safe_navigation=false forwarding=false attribute_write=false callee=#10 @7
                          block
                            block #17 trailing_comma=false return_variable=#19 @7
                              positional_parameters
                                parameter variable=#18 @7
                              body
                                scope @7
                                  variables
                                    variable_definition #18 name=x
                                    variable_definition #19 type=Int32
                                  body
                                    integer value=1 @7
                    write @8
                      target
                        local_variable_target variable=#3 @8
                      value
                        call name=y6 safe_navigation=false forwarding=false attribute_write=false callee=#7 @8
                          block
                            block #20 trailing_comma=false return_variable=#23 @8
                              positional_parameters
                                parameter variable=#21 @8
                              keyword_parameters
                                parameter variable=#22 @8
                                  value
                                    integer value=1 @8
                              body
                                scope @8
                                  variables
                                    variable_definition #21 name=x
                                    variable_definition #22 name=j
                                    variable_definition #23 type=Int32
                                  body
                                    integer value=1 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that yields to blocks returning Procs that take keyword parameters of different names" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def y7 = yield
        t = y7 { proc { |k: 1| k } }
        u = y7 { proc { |j: 1| j } }
        t.call
        u.call
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Proc[(k: Int32) -> Int32]
                    variable_definition #2 name=u type=Proc[(j: Int32) -> Int32]
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Object qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #3 name=proc kind=builtin_def forwarding=false return_variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #4 type=Proc
                    class @8
                      constant_path
                        constant_read name=Proc qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #5 name=call kind=def forwarding=true return_variable=#6 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(k: Int32) -> Int32]
                                    variable_definition #6 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#17] @9
                            method_definition #7 name=call kind=def forwarding=true return_variable=#8 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=Proc[(j: Int32) -> Int32]
                                    variable_definition #8 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#22] @9
                    method_definition #9 name=y7 kind=def forwarding=false return_variable=#10 @11
                      block_parameter
                        parameter variable=#11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=Object
                            variable_definition #10 type=Proc[(k: Int32) -> Int32]
                            variable_definition #11 type=Proc[() -> Proc[(k: Int32) -> Int32]]
                          body
                            yield block_parameter=#11 callees=[#15] @11
                    method_definition #12 name=y7 kind=def forwarding=false return_variable=#13 @11
                      block_parameter
                        parameter variable=#14
                      body
                        scope @11
                          variables
                            variable_definition name=self type=Object
                            variable_definition #13 type=Proc[(j: Int32) -> Int32]
                            variable_definition #14 type=Proc[() -> Proc[(j: Int32) -> Int32]]
                          body
                            yield block_parameter=#14 callees=[#20] @11
                    write @12
                      target
                        local_variable_target variable=#1 @12
                      value
                        call name=y7 safe_navigation=false forwarding=false attribute_write=false callee=#9 @12
                          block
                            block #15 trailing_comma=false return_variable=#16 @12
                              body
                                scope @12
                                  variables
                                    variable_definition #16 type=Proc[(k: Int32) -> Int32]
                                  body
                                    call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#3 @12
                                      block
                                        block #17 trailing_comma=false return_variable=#19 @12
                                          keyword_parameters
                                            parameter variable=#18 @12
                                              value
                                                integer value=1 @12
                                          body
                                            scope @12
                                              variables
                                                variable_definition #18 name=k type=Int32
                                                variable_definition #19 type=Int32
                                              body
                                                local_variable_read variable=#18 type=Int32 @12
                    write @13
                      target
                        local_variable_target variable=#2 @13
                      value
                        call name=y7 safe_navigation=false forwarding=false attribute_write=false callee=#12 @13
                          block
                            block #20 trailing_comma=false return_variable=#21 @13
                              body
                                scope @13
                                  variables
                                    variable_definition #21 type=Proc[(j: Int32) -> Int32]
                                  body
                                    call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#3 @13
                                      block
                                        block #22 trailing_comma=false return_variable=#24 @13
                                          keyword_parameters
                                            parameter variable=#23 @13
                                              value
                                                integer value=1 @13
                                          body
                                            scope @13
                                              variables
                                                variable_definition #23 name=j type=Int32
                                                variable_definition #24 type=Int32
                                              body
                                                local_variable_read variable=#23 type=Int32 @13
                    call name=call safe_navigation=false forwarding=false attribute_write=false callee=#5 @14
                      receiver
                        local_variable_read variable=#1 type=Proc[(k: Int32) -> Int32] @14
                    call name=call safe_navigation=false forwarding=false attribute_write=false callee=#7 @15
                      receiver
                        local_variable_read variable=#2 type=Proc[(j: Int32) -> Int32] @15
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with Class#new that creates an object through Primitive.new_instance" do
      let(:class_new_prelude) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Class
          def new(...)
            Primitive.new_instance(...)
          end
        end
      RUBY

      context "with instance variables of an object that its methods and an included module assign and read" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}module M
            def setv = (@v = 1.5)
            def getv = @v
          end
          class Foo
            include M
            def initialize
              @c = 0
            end
            def inc = (@c += 1)
            def fill = (@d ||= 2)
          end
          class Integer
            def +(o) = o
          end
          f = Foo.new
          r = f.inc
          s = f.fill
          f.setv
          u = f.getv
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=f type=Foo
                      variable_definition #2 name=r type=Int32
                      variable_definition #3 name=s type=Int32
                      variable_definition #4 name=u type=Float?
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition name=initialize kind=def forwarding=false return_variable=#5 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self
                                      variable_definition #5
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #6 name=new kind=def forwarding=true return_variable=#7 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #7 type=Foo
                                    body
                                      new_instance forwarding=true callee=#12 @8
                      module @11
                        constant_path
                          constant_read name=M qualified=false @11
                        body
                          scope @11
                            variables
                              variable_definition name=self type=#<Class:M>
                            body
                              method_definition #8 name=setv kind=def forwarding=false return_variable=#9 @12
                                body
                                  scope @12
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #9 type=Float
                                    body
                                      write @12
                                        target
                                          instance_variable_target name=@v type=Float? @12
                                        value
                                          float value="1.5" @12
                              method_definition #10 name=getv kind=def forwarding=false return_variable=#11 @13
                                body
                                  scope @13
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #11 type=Float?
                                    body
                                      instance_variable_read name=@v type=Float? @13
                      class @15
                        constant_path
                          constant_read name=Foo qualified=false @15
                        body
                          scope @15
                            variables
                              variable_definition name=self type=#<Class:Foo>
                            body
                              method_definition #12 name=initialize kind=def forwarding=false return_variable=#13 @17
                                body
                                  scope @17
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #13 type=Int32
                                    body
                                      write @18
                                        target
                                          instance_variable_target name=@c type=Int32? @18
                                        value
                                          integer value=0 @18
                              method_definition #14 name=inc kind=def forwarding=false return_variable=#15 @20
                                body
                                  scope @20
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #15 type=Int32
                                    body
                                      write @20
                                        target
                                          instance_variable_target name=@c type=Int32? @20
                                        value
                                          call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#18 @20
                                            receiver
                                              instance_variable_read name=@c type=Int32? @20
                                            arguments
                                              argument parameter=#19 @20
                                                value
                                                  integer value=1 @20
                              method_definition #16 name=fill kind=def forwarding=false return_variable=#17 @21
                                body
                                  scope @21
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #17 type=Int32
                                    body
                                      or @21
                                        left
                                          instance_variable_read name=@d type=Int32? @21
                                        right reachable=true
                                          write @21
                                            target
                                              instance_variable_target name=@d type=Int32? @21
                                            value
                                              integer value=2 @21
                      class @23
                        constant_path
                          constant_read name=Integer qualified=false @23
                        body
                          scope @23
                            variables
                              variable_definition name=self type=#<Class:Integer>
                            body
                              method_definition #18 name=+ kind=def forwarding=false return_variable=#20 @24
                                positional_parameters
                                  parameter variable=#19 @24
                                body
                                  scope @24
                                    variables
                                      variable_definition name=self type=Int32
                                      variable_definition #19 name=o type=Int32
                                      variable_definition #20 type=Int32
                                    body
                                      local_variable_read variable=#19 type=Int32 @24
                      write @26
                        target
                          local_variable_target variable=#1 @26
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#6 @26
                            receiver
                              constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @26
                      write @27
                        target
                          local_variable_target variable=#2 @27
                        value
                          call name=inc safe_navigation=false forwarding=false attribute_write=false callee=#14 @27
                            receiver
                              local_variable_read variable=#1 type=Foo @27
                      write @28
                        target
                          local_variable_target variable=#3 @28
                        value
                          call name=fill safe_navigation=false forwarding=false attribute_write=false callee=#16 @28
                            receiver
                              local_variable_read variable=#1 type=Foo @28
                      call name=setv safe_navigation=false forwarding=false attribute_write=false callee=#8 @29
                        receiver
                          local_variable_read variable=#1 type=Foo @29
                      write @30
                        target
                          local_variable_target variable=#4 @30
                        value
                          call name=getv safe_navigation=false forwarding=false attribute_write=false callee=#10 @30
                            receiver
                              local_variable_read variable=#1 type=Foo @30
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with attribute declarations of a class and of a module it includes" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}module M
            attr_reader :v
            def setv = (@v = 1)
          end
          class Foo
            include M
            attr_accessor :x
            attr_reader :y
          end
          f = Foo.new
          f.x = 1
          r = f.x
          s = f.y
          f.setv
          u = f.v
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=f type=Foo
                      variable_definition #2 name=r type=Int32?
                      variable_definition #3 name=s type=nil
                      variable_definition #4 name=u type=Int32?
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition #5 name=initialize kind=def forwarding=false return_variable=#6 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #6 type=nil
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #7 name=new kind=def forwarding=true return_variable=#8 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #8 type=Foo
                                    body
                                      new_instance forwarding=true callee=#5 @8
                      module @11
                        constant_path
                          constant_read name=M qualified=false @11
                        body
                          scope @11
                            variables
                              variable_definition name=self type=#<Class:M>
                            body
                              method_definition #9 name=v kind=attr_reader forwarding=false return_variable=#10 @12
                                body
                                  scope @12
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #10 type=Int32?
                                    body
                                      instance_variable_read name=@v type=Int32? @12
                              method_definition #11 name=setv kind=def forwarding=false return_variable=#12 @13
                                body
                                  scope @13
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #12 type=Int32
                                    body
                                      write @13
                                        target
                                          instance_variable_target name=@v type=Int32? @13
                                        value
                                          integer value=1 @13
                      class @15
                        constant_path
                          constant_read name=Foo qualified=false @15
                        body
                          scope @15
                            variables
                              variable_definition name=self type=#<Class:Foo>
                            body
                              method_definition #13 name=x kind=attr_reader forwarding=false return_variable=#14 @17
                                body
                                  scope @17
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #14 type=Int32?
                                    body
                                      instance_variable_read name=@x type=Int32? @17
                              method_definition #15 name=x= kind=attr_writer forwarding=false return_variable=#17 @17
                                positional_parameters
                                  parameter variable=#16 @17
                                body
                                  scope @17
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #16 type=Int32
                                      variable_definition #17 type=Int32
                                    body
                                      write @17
                                        target
                                          instance_variable_target name=@x type=Int32? @17
                                        value
                                          local_variable_read variable=#16 type=Int32 @17
                              method_definition #18 name=y kind=attr_reader forwarding=false return_variable=#19 @18
                                body
                                  scope @18
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #19 type=nil
                                    body
                                      instance_variable_read name=@y type=nil @18
                      write @20
                        target
                          local_variable_target variable=#1 @20
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#7 @20
                            receiver
                              constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @20
                      call name=x= safe_navigation=false forwarding=false attribute_write=true callee=#15 @21
                        receiver
                          local_variable_read variable=#1 type=Foo @21
                        arguments
                          argument parameter=#16 @21
                            value
                              integer value=1 @21
                      write @22
                        target
                          local_variable_target variable=#2 @22
                        value
                          call name=x safe_navigation=false forwarding=false attribute_write=false callee=#13 @22
                            receiver
                              local_variable_read variable=#1 type=Foo @22
                      write @23
                        target
                          local_variable_target variable=#3 @23
                        value
                          call name=y safe_navigation=false forwarding=false attribute_write=false callee=#18 @23
                            receiver
                              local_variable_read variable=#1 type=Foo @23
                      call name=setv safe_navigation=false forwarding=false attribute_write=false callee=#11 @24
                        receiver
                          local_variable_read variable=#1 type=Foo @24
                      write @25
                        target
                          local_variable_target variable=#4 @25
                        value
                          call name=v safe_navigation=false forwarding=false attribute_write=false callee=#9 @25
                            receiver
                              local_variable_read variable=#1 type=Foo @25
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with a class variable that a class body, its methods and its singleton class body assign and read" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Integer
            def +(o) = o
          end
          class Foo
            @@a = 1
            def self.a = @@a
            def get = @@a
            def self.inc = (@@a += 1)
            class << self
              @@s = 1.5
              def s = @@s
            end
          end
          x = Foo.a
          y = Foo.new.get
          Foo.inc
          z = Foo.s
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=x type=Int32
                      variable_definition #2 name=y type=Int32
                      variable_definition #3 name=z type=Float
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition #4 name=initialize kind=def forwarding=false return_variable=#5 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #5 type=nil
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #6 name=new kind=def forwarding=true return_variable=#7 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #7 type=Foo
                                    body
                                      new_instance forwarding=true callee=#4 @8
                      class @11
                        constant_path
                          constant_read name=Integer qualified=false @11
                        body
                          scope @11
                            variables
                              variable_definition name=self type=#<Class:Integer>
                            body
                              method_definition #8 name=+ kind=def forwarding=false return_variable=#10 @12
                                positional_parameters
                                  parameter variable=#9 @12
                                body
                                  scope @12
                                    variables
                                      variable_definition name=self type=Int32
                                      variable_definition #9 name=o type=Int32
                                      variable_definition #10 type=Int32
                                    body
                                      local_variable_read variable=#9 type=Int32 @12
                      class @14
                        constant_path
                          constant_read name=Foo qualified=false @14
                        body
                          scope @14
                            variables
                              variable_definition #11 name=self type=#<Class:Foo>
                            body
                              write @15
                                target
                                  class_variable_target name=@@a type=Int32 owners=[:Foo] @15
                                value
                                  integer value=1 @15
                              method_definition #12 name=a kind=def forwarding=false return_variable=#13 @16
                                receiver
                                  local_variable_read variable=#11 @16
                                body
                                  scope @16
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #13 type=Int32
                                    body
                                      class_variable_read name=@@a type=Int32 owners=[:Foo] @16
                              method_definition #14 name=get kind=def forwarding=false return_variable=#15 @17
                                body
                                  scope @17
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #15 type=Int32
                                    body
                                      class_variable_read name=@@a type=Int32 owners=[:Foo] @17
                              method_definition #16 name=inc kind=def forwarding=false return_variable=#17 @18
                                receiver
                                  local_variable_read variable=#11 @18
                                body
                                  scope @18
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #17 type=Int32
                                    body
                                      write @18
                                        target
                                          class_variable_target name=@@a type=Int32 owners=[:Foo] @18
                                        value
                                          call name=+ safe_navigation=false forwarding=false attribute_write=false callee=#8 @18
                                            receiver
                                              class_variable_read name=@@a type=Int32 owners=[:Foo] @18
                                            arguments
                                              argument parameter=#9 @18
                                                value
                                                  integer value=1 @18
                              singleton_class @19
                                expression
                                  local_variable_read variable=#11 @19
                                body
                                  scope @19
                                    variables
                                      variable_definition name=self type=#<Class:#<Class:Foo>>
                                    body
                                      write @20
                                        target
                                          class_variable_target name=@@s type=Float owners=[:Foo] @20
                                        value
                                          float value="1.5" @20
                                      method_definition #18 name=s kind=def forwarding=false return_variable=#19 @21
                                        body
                                          scope @21
                                            variables
                                              variable_definition name=self type=#<Class:Foo>
                                              variable_definition #19 type=Float
                                            body
                                              class_variable_read name=@@s type=Float owners=[:Foo] @21
                      write @24
                        target
                          local_variable_target variable=#1 @24
                        value
                          call name=a safe_navigation=false forwarding=false attribute_write=false callee=#12 @24
                            receiver
                              constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @24
                      write @25
                        target
                          local_variable_target variable=#2 @25
                        value
                          call name=get safe_navigation=false forwarding=false attribute_write=false callee=#14 @25
                            receiver
                              call name=new safe_navigation=false forwarding=false attribute_write=false callee=#6 @25
                                receiver
                                  constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @25
                      call name=inc safe_navigation=false forwarding=false attribute_write=false callee=#16 @26
                        receiver
                          constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @26
                      write @27
                        target
                          local_variable_target variable=#3 @27
                        value
                          call name=s safe_navigation=false forwarding=false attribute_write=false callee=#18 @27
                            receiver
                              constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @27
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with a class variable of a module that the classes including it assign and read" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}module M
            def mset(v) = (@@m = v)
            def mget = @@m
          end
          class C
            include M
          end
          class D
            include M
          end
          C.new.mset(1)
          D.new.mset(2)
          v = D.new.mget
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=v type=Int32
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition #2 name=initialize kind=def forwarding=false return_variable=#3 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self type=C
                                      variable_definition #3 type=nil
                              method_definition #4 name=initialize kind=def forwarding=false return_variable=#5 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self type=D
                                      variable_definition #5 type=nil
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #6 name=new kind=def forwarding=true return_variable=#7 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:C>
                                      variable_definition #7 type=C
                                    body
                                      new_instance forwarding=true callee=#2 @8
                              method_definition #8 name=new kind=def forwarding=true return_variable=#9 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:D>
                                      variable_definition #9 type=D
                                    body
                                      new_instance forwarding=true callee=#4 @8
                      module @11
                        constant_path
                          constant_read name=M qualified=false @11
                        body
                          scope @11
                            variables
                              variable_definition name=self type=#<Class:M>
                            body
                              method_definition #10 name=mset kind=def forwarding=false return_variable=#12 @12
                                positional_parameters
                                  parameter variable=#11 @12
                                body
                                  scope @12
                                    variables
                                      variable_definition name=self type=C
                                      variable_definition #11 name=v type=Int32
                                      variable_definition #12 type=Int32
                                    body
                                      write @12
                                        target
                                          class_variable_target name=@@m type=Int32 owners=[:M] @12
                                        value
                                          local_variable_read variable=#11 type=Int32 @12
                              method_definition #13 name=mset kind=def forwarding=false return_variable=#15 @12
                                positional_parameters
                                  parameter variable=#14 @12
                                body
                                  scope @12
                                    variables
                                      variable_definition name=self type=D
                                      variable_definition #14 name=v type=Int32
                                      variable_definition #15 type=Int32
                                    body
                                      write @12
                                        target
                                          class_variable_target name=@@m type=Int32 owners=[:M] @12
                                        value
                                          local_variable_read variable=#14 type=Int32 @12
                              method_definition #16 name=mget kind=def forwarding=false return_variable=#17 @13
                                body
                                  scope @13
                                    variables
                                      variable_definition name=self type=D
                                      variable_definition #17 type=Int32
                                    body
                                      class_variable_read name=@@m type=Int32 owners=[:M] @13
                      class @15
                        constant_path
                          constant_read name=C qualified=false @15
                        body
                          scope @15
                            variables
                              variable_definition name=self type=#<Class:C>
                      class @18
                        constant_path
                          constant_read name=D qualified=false @18
                        body
                          scope @18
                            variables
                              variable_definition name=self type=#<Class:D>
                      call name=mset safe_navigation=false forwarding=false attribute_write=false callee=#10 @21
                        receiver
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#6 @21
                            receiver
                              constant_read name=C qualified=false type=#<Class:C> owners=[:Object] @21
                        arguments
                          argument parameter=#11 @21
                            value
                              integer value=1 @21
                      call name=mset safe_navigation=false forwarding=false attribute_write=false callee=#13 @22
                        receiver
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#8 @22
                            receiver
                              constant_read name=D qualified=false type=#<Class:D> owners=[:Object] @22
                        arguments
                          argument parameter=#14 @22
                            value
                              integer value=2 @22
                      write @23
                        target
                          local_variable_target variable=#1 @23
                        value
                          call name=mget safe_navigation=false forwarding=false attribute_write=false callee=#16 @23
                            receiver
                              call name=new safe_navigation=false forwarding=false attribute_write=false callee=#8 @23
                                receiver
                                  constant_read name=D qualified=false type=#<Class:D> owners=[:Object] @23
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with a class whose initialize receives a positional and a keyword argument" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(a, b:)
            end
          end
          f = Foo.new(1, b: 2.5)
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=f type=Foo
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition name=initialize kind=def forwarding=false return_variable=#2 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self
                                      variable_definition #2
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #3 name=new kind=def forwarding=true return_variable=#4 @7
                                positional_parameters
                                  parameter variable=#5
                                keyword_parameters
                                  parameter variable=#6
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #4 type=Foo
                                      variable_definition #5 type=Int32
                                      variable_definition #6 name=b type=Float
                                    body
                                      new_instance forwarding=true callee=#7 @8
                                        arguments
                                          argument parameter=#8 @8
                                            value
                                              local_variable_read variable=#5 type=Int32 @8
                                          argument name=b parameter=#9 @8
                                            value
                                              local_variable_read variable=#6 type=Float @8
                      class @11
                        constant_path
                          constant_read name=Foo qualified=false @11
                        body
                          scope @11
                            variables
                              variable_definition name=self type=#<Class:Foo>
                            body
                              method_definition #7 name=initialize kind=def forwarding=false return_variable=#10 @12
                                positional_parameters
                                  parameter variable=#8 @12
                                keyword_parameters
                                  parameter variable=#9 @12
                                body
                                  scope @12
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #8 name=a type=Int32
                                      variable_definition #9 name=b type=Float
                                      variable_definition #10 type=nil
                      write @15
                        target
                          local_variable_target variable=#1 @15
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#3 @15
                            receiver
                              constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @15
                            arguments
                              argument parameter=#5 @15
                                value
                                  integer value=1 @15
                              argument name=b parameter=#6 @15
                                value
                                  float value="2.5" @15
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with a class that does not define initialize" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Bar
          end
          b = Bar.new
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=b type=Bar
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition #2 name=initialize kind=def forwarding=false return_variable=#3 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self type=Bar
                                      variable_definition #3 type=nil
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #4 name=new kind=def forwarding=true return_variable=#5 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Bar>
                                      variable_definition #5 type=Bar
                                    body
                                      new_instance forwarding=true callee=#2 @8
                      class @11
                        constant_path
                          constant_read name=Bar qualified=false @11
                        body
                          scope @11
                            variables
                              variable_definition name=self type=#<Class:Bar>
                      write @13
                        target
                          local_variable_target variable=#1 @13
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#4 @13
                            receiver
                              constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @13
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with two classes that create their objects" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(a, b:)
            end
          end
          class Bar
          end
          f = Foo.new(1, b: 2.5)
          b = Bar.new
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=f type=Foo
                      variable_definition #2 name=b type=Bar
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition #3 name=initialize kind=def forwarding=false return_variable=#4 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self type=Bar
                                      variable_definition #4 type=nil
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #5 name=new kind=def forwarding=true return_variable=#6 @7
                                positional_parameters
                                  parameter variable=#7
                                keyword_parameters
                                  parameter variable=#8
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #6 type=Foo
                                      variable_definition #7 type=Int32
                                      variable_definition #8 name=b type=Float
                                    body
                                      new_instance forwarding=true callee=#11 @8
                                        arguments
                                          argument parameter=#12 @8
                                            value
                                              local_variable_read variable=#7 type=Int32 @8
                                          argument name=b parameter=#13 @8
                                            value
                                              local_variable_read variable=#8 type=Float @8
                              method_definition #9 name=new kind=def forwarding=true return_variable=#10 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Bar>
                                      variable_definition #10 type=Bar
                                    body
                                      new_instance forwarding=true callee=#3 @8
                      class @11
                        constant_path
                          constant_read name=Foo qualified=false @11
                        body
                          scope @11
                            variables
                              variable_definition name=self type=#<Class:Foo>
                            body
                              method_definition #11 name=initialize kind=def forwarding=false return_variable=#14 @12
                                positional_parameters
                                  parameter variable=#12 @12
                                keyword_parameters
                                  parameter variable=#13 @12
                                body
                                  scope @12
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #12 name=a type=Int32
                                      variable_definition #13 name=b type=Float
                                      variable_definition #14 type=nil
                      class @15
                        constant_path
                          constant_read name=Bar qualified=false @15
                        body
                          scope @15
                            variables
                              variable_definition name=self type=#<Class:Bar>
                      write @17
                        target
                          local_variable_target variable=#1 @17
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#5 @17
                            receiver
                              constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @17
                            arguments
                              argument parameter=#7 @17
                                value
                                  integer value=1 @17
                              argument name=b parameter=#8 @17
                                value
                                  float value="2.5" @17
                      write @18
                        target
                          local_variable_target variable=#2 @18
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#9 @18
                            receiver
                              constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @18
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with Object.new" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}o = Object.new
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=o type=Object
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition #2 name=initialize kind=def forwarding=false return_variable=#3 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self type=Object
                                      variable_definition #3 type=nil
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #4 name=new kind=def forwarding=true return_variable=#5 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Object>
                                      variable_definition #5 type=Object
                                    body
                                      new_instance forwarding=true callee=#2 @8
                      write @11
                        target
                          local_variable_target variable=#1 @11
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#4 @11
                            receiver
                              constant_read name=Object qualified=false type=#<Class:Object> owners=[:Object] @11
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with classes whose initialize does not take the arguments of new" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(a) = nil
          end
          f = Foo.new
          g = Foo.new(1)
          class Bar
          end
          h = Bar.new(1)
        RUBY

        let(:expected_text) { <<~TEXT }
          #{program_header}
                      variable_definition #1 name=f type=nil
                      variable_definition #2 name=g type=Foo
                      variable_definition #3 name=h type=nil
                    body
                      class @1
                        constant_path
                          constant_read name=BasicObject qualified=false @1
                        body
                          scope @1
                            variables
                              variable_definition name=self type=#<Class:BasicObject>
                            body
                              method_definition #4 name=initialize kind=def forwarding=false return_variable=#5 @2
                                body
                                  scope @2
                                    variables
                                      variable_definition name=self
                                      variable_definition #5
                      class @4
                        constant_path
                          constant_read name=Object qualified=false @4
                        body
                          scope @4
                            variables
                              variable_definition name=self type=#<Class:Object>
                      class @6
                        constant_path
                          constant_read name=Class qualified=false @6
                        body
                          scope @6
                            variables
                              variable_definition name=self type=#<Class:Class>
                            body
                              method_definition #6 name=new kind=def forwarding=true return_variable=#7 @7
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #7 type=never
                                    body
                                      new_instance forwarding=true callee=#14 @8
                              method_definition #8 name=new kind=def forwarding=true return_variable=#9 @7
                                positional_parameters
                                  parameter variable=#10
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Foo>
                                      variable_definition #9 type=Foo
                                      variable_definition #10 type=Int32
                                    body
                                      new_instance forwarding=true callee=#14 @8
                                        arguments
                                          argument parameter=#15 @8
                                            value
                                              local_variable_read variable=#10 type=Int32 @8
                              method_definition #11 name=new kind=def forwarding=true return_variable=#12 @7
                                positional_parameters
                                  parameter variable=#13
                                body
                                  scope @7
                                    variables
                                      variable_definition name=self type=#<Class:Bar>
                                      variable_definition #12 type=never
                                      variable_definition #13 type=Int32
                                    body
                                      new_instance forwarding=true callee=#4 @8
                                        arguments
                                          argument @8
                                            value
                                              local_variable_read variable=#13 type=Int32 @8
                      class @11
                        constant_path
                          constant_read name=Foo qualified=false @11
                        body
                          scope @11
                            variables
                              variable_definition name=self type=#<Class:Foo>
                            body
                              method_definition #14 name=initialize kind=def forwarding=false return_variable=#16 @12
                                positional_parameters
                                  parameter variable=#15 @12
                                body
                                  scope @12
                                    variables
                                      variable_definition name=self type=Foo
                                      variable_definition #15 name=a type=Int32
                                      variable_definition #16 type=nil
                                    body
                                      nil @12
                      write @14
                        target
                          local_variable_target variable=#1 @14
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#6 @14
                            receiver
                              constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @14
                      write @15
                        target
                          local_variable_target variable=#2 @15
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#8 @15
                            receiver
                              constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @15
                            arguments
                              argument parameter=#10 @15
                                value
                                  integer value=1 @15
                      class @16
                        constant_path
                          constant_read name=Bar qualified=false @16
                        body
                          scope @16
                            variables
                              variable_definition name=self type=#<Class:Bar>
                      write @18
                        target
                          local_variable_target variable=#3 @18
                        value
                          call name=new safe_navigation=false forwarding=false attribute_write=false callee=#11 @18
                            receiver
                              constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @18
                            arguments
                              argument parameter=#13 @18
                                value
                                  integer value=1 @18
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with the pointer size of the target" do
      let(:source) { "a = Primitive.pointer_size\n" }

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        primitive_call name=pointer_size @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super without arguments, with arguments and with a module, from classes three deep" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.k(a, b = 1) = b
          def self.t = h
          def self.h = 1
          def self.j = 1
        end
        class B < A
          def self.k(a, b = 2.5) = super
          def self.h = 2.5
          def self.t = super
        end
        class C < B
          def self.k(a) = super(a)
        end
        module M
          def j = super()
        end
        class D < A
          extend M
        end
        x = B.k(1)
        y = C.k(1)
        z = D.j
        w = B.t
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=Float
                    variable_definition #2 name=y type=Float
                    variable_definition #3 name=z type=Int32
                    variable_definition #4 name=w type=Float
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=A qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #5 name=self type=#<Class:A>
                          body
                            method_definition #6 name=k kind=def forwarding=false return_variable=#9 @6
                              receiver
                                local_variable_read variable=#5 @6
                              positional_parameters
                                parameter variable=#7 @6
                                parameter variable=#8 @6
                                  value
                                    integer value=1 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #7 name=a type=Int32
                                    variable_definition #8 name=b type=Float
                                    variable_definition #9 type=Float
                                  body
                                    local_variable_read variable=#8 type=Float @6
                            method_definition #10 name=k kind=def forwarding=false return_variable=#13 @6
                              receiver
                                local_variable_read variable=#5 @6
                              positional_parameters
                                parameter variable=#11 @6
                                parameter variable=#12 @6
                                  value
                                    integer value=1 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #11 name=a type=Int32
                                    variable_definition #12 name=b type=Float
                                    variable_definition #13 type=Float
                                  body
                                    local_variable_read variable=#12 type=Float @6
                            method_definition #14 name=t kind=def forwarding=false return_variable=#15 @7
                              receiver
                                local_variable_read variable=#5 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #15 type=Float
                                  body
                                    call name=h safe_navigation=false forwarding=false attribute_write=false callee=#30 @7
                            method_definition name=h kind=def forwarding=false return_variable=#16 @8
                              receiver
                                local_variable_read variable=#5 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self
                                    variable_definition #16
                                  body
                                    integer value=1 @8
                            method_definition #17 name=j kind=def forwarding=false return_variable=#18 @9
                              receiver
                                local_variable_read variable=#5 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:D>
                                    variable_definition #18 type=Int32
                                  body
                                    integer value=1 @9
                    class @11
                      constant_path
                        constant_read name=B qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition #19 name=self type=#<Class:B>
                          body
                            method_definition #20 name=k kind=def forwarding=false return_variable=#23 @12
                              receiver
                                local_variable_read variable=#19 @12
                              positional_parameters
                                parameter variable=#21 @12
                                parameter variable=#22 @12
                                  value
                                    float value="2.5" @12
                              block_parameter
                                parameter variable=#24
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #21 name=a type=Int32
                                    variable_definition #22 name=b type=Float
                                    variable_definition #23 type=Float
                                    variable_definition #24 type=nil
                                  body
                                    super forwarding=false callee=#6 @12
                                      arguments
                                        argument parameter=#7 @12
                                          value
                                            local_variable_read variable=#21 type=Int32 @12
                                        argument parameter=#8 @12
                                          value
                                            local_variable_read variable=#22 type=Float @12
                            method_definition #25 name=k kind=def forwarding=false return_variable=#28 @12
                              receiver
                                local_variable_read variable=#19 @12
                              positional_parameters
                                parameter variable=#26 @12
                                parameter variable=#27 @12
                                  value
                                    float value="2.5" @12
                              block_parameter
                                parameter variable=#29
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #26 name=a type=Int32
                                    variable_definition #27 name=b type=Float
                                    variable_definition #28 type=Float
                                    variable_definition #29 type=nil
                                  body
                                    super forwarding=false callee=#10 @12
                                      arguments
                                        argument parameter=#11 @12
                                          value
                                            local_variable_read variable=#26 type=Int32 @12
                                        argument parameter=#12 @12
                                          value
                                            local_variable_read variable=#27 type=Float @12
                            method_definition #30 name=h kind=def forwarding=false return_variable=#31 @13
                              receiver
                                local_variable_read variable=#19 @13
                              body
                                scope @13
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #31 type=Float
                                  body
                                    float value="2.5" @13
                            method_definition #32 name=t kind=def forwarding=false return_variable=#33 @14
                              receiver
                                local_variable_read variable=#19 @14
                              block_parameter
                                parameter variable=#34
                              body
                                scope @14
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #33 type=Float
                                    variable_definition #34 type=nil
                                  body
                                    super forwarding=false callee=#14 @14
                    class @16
                      constant_path
                        constant_read name=C qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition #35 name=self type=#<Class:C>
                          body
                            method_definition #36 name=k kind=def forwarding=false return_variable=#38 @17
                              receiver
                                local_variable_read variable=#35 @17
                              positional_parameters
                                parameter variable=#37 @17
                              block_parameter
                                parameter variable=#39
                              body
                                scope @17
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #37 name=a type=Int32
                                    variable_definition #38 type=Float
                                    variable_definition #39 type=nil
                                  body
                                    super forwarding=false callee=#25 @17
                                      arguments
                                        argument parameter=#26 @17
                                          value
                                            local_variable_read variable=#37 type=Int32 @17
                    module @19
                      constant_path
                        constant_read name=M qualified=false @19
                      body
                        scope @19
                          variables
                            variable_definition name=self type=#<Class:M>
                          body
                            method_definition #40 name=j kind=def forwarding=false return_variable=#41 @20
                              block_parameter
                                parameter variable=#42
                              body
                                scope @20
                                  variables
                                    variable_definition name=self type=#<Class:D>
                                    variable_definition #41 type=Int32
                                    variable_definition #42 type=nil
                                  body
                                    super forwarding=false callee=#17 @20
                    class @22
                      constant_path
                        constant_read name=D qualified=false @22
                      body
                        scope @22
                          variables
                            variable_definition name=self type=#<Class:D>
                    write @25
                      target
                        local_variable_target variable=#1 @25
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#20 @25
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @25
                          arguments
                            argument parameter=#21 @25
                              value
                                integer value=1 @25
                    write @26
                      target
                        local_variable_target variable=#2 @26
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#36 @26
                          receiver
                            constant_read name=C qualified=false type=#<Class:C> owners=[:Object] @26
                          arguments
                            argument parameter=#37 @26
                              value
                                integer value=1 @26
                    write @27
                      target
                        local_variable_target variable=#3 @27
                      value
                        call name=j safe_navigation=false forwarding=false attribute_write=false callee=#40 @27
                          receiver
                            constant_read name=D qualified=false type=#<Class:D> owners=[:Object] @27
                    write @28
                      target
                        local_variable_target variable=#4 @28
                      value
                        call name=t safe_navigation=false forwarding=false attribute_write=false callee=#32 @28
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @28
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super without arguments and with arguments whose method does not take their number" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.k(a, b = 1) = b
        end
        class B < A
          def self.k(a, b, c) = super
        end
        class E < A
          def self.k = super(1, 2, 3)
        end
        u = B.k(1, 2, 3)
        v = E.k
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=u type=nil
                    variable_definition #2 name=v type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=A qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #3 name=self type=#<Class:A>
                          body
                            method_definition #4 name=k kind=def forwarding=false return_variable=#7 @6
                              receiver
                                local_variable_read variable=#3 @6
                              positional_parameters
                                parameter variable=#5 @6
                                parameter variable=#6 @6
                                  value
                                    integer value=1 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #5 name=a
                                    variable_definition #6 name=b
                                    variable_definition #7
                                  body
                                    local_variable_read variable=#6 @6
                    class @8
                      constant_path
                        constant_read name=B qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition #8 name=self type=#<Class:B>
                          body
                            method_definition #9 name=k kind=def forwarding=false return_variable=#13 @9
                              receiver
                                local_variable_read variable=#8 @9
                              positional_parameters
                                parameter variable=#10 @9
                                parameter variable=#11 @9
                                parameter variable=#12 @9
                              block_parameter
                                parameter variable=#14
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #10 name=a type=Int32
                                    variable_definition #11 name=b type=Int32
                                    variable_definition #12 name=c type=Int32
                                    variable_definition #13 type=never
                                    variable_definition #14 type=nil
                                  body
                                    super forwarding=false callee=#4 @9
                                      arguments
                                        argument @9
                                          value
                                            local_variable_read variable=#10 type=Int32 @9
                                        argument @9
                                          value
                                            local_variable_read variable=#11 type=Int32 @9
                                        argument @9
                                          value
                                            local_variable_read variable=#12 type=Int32 @9
                    class @11
                      constant_path
                        constant_read name=E qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition #15 name=self type=#<Class:E>
                          body
                            method_definition #16 name=k kind=def forwarding=false return_variable=#17 @12
                              receiver
                                local_variable_read variable=#15 @12
                              block_parameter
                                parameter variable=#18
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:E>
                                    variable_definition #17 type=never
                                    variable_definition #18 type=nil
                                  body
                                    super forwarding=false callee=#4 @12
                                      arguments
                                        argument @12
                                          value
                                            integer value=1 @12
                                        argument @12
                                          value
                                            integer value=2 @12
                                        argument @12
                                          value
                                            integer value=3 @12
                    write @14
                      target
                        local_variable_target variable=#1 @14
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#9 @14
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @14
                          arguments
                            argument parameter=#10 @14
                              value
                                integer value=1 @14
                            argument parameter=#11 @14
                              value
                                integer value=2 @14
                            argument parameter=#12 @14
                              value
                                integer value=3 @14
                    write @15
                      target
                        local_variable_target variable=#2 @15
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#16 @15
                          receiver
                            constant_read name=E qualified=false type=#<Class:E> owners=[:Object] @15
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super outside a method and super whose ancestors define no method or remove it with undef_method" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.j = 1
        end
        class E
          def self.q = super
        end
        class F < A
          class << self
            undef_method :j
          end
        end
        class G < F
          def self.j = super
        end
        q = E.q
        r = G.j
        s = super(1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=q
                    variable_definition #2 name=r
                    variable_definition #3 name=s
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=A qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #4 name=self type=#<Class:A>
                          body
                            method_definition name=j kind=def forwarding=false return_variable=#5 @6
                              receiver
                                local_variable_read variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #5
                                  body
                                    integer value=1 @6
                    class @8
                      constant_path
                        constant_read name=E qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition #6 name=self type=#<Class:E>
                          body
                            method_definition #7 name=q kind=def forwarding=false return_variable=#8 @9
                              receiver
                                local_variable_read variable=#6 @9
                              block_parameter
                                parameter variable=#9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:E>
                                    variable_definition #8
                                    variable_definition #9 type=nil
                                  body
                                    super forwarding=false @9
                    class @11
                      constant_path
                        constant_read name=F qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition #10 name=self type=#<Class:F>
                          body
                            singleton_class @12
                              expression
                                local_variable_read variable=#10 @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:#<Class:F>>
                                  body
                                    method_definition name=j kind=undef_method forwarding=false @13
                    class @16
                      constant_path
                        constant_read name=G qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition #11 name=self type=#<Class:G>
                          body
                            method_definition #12 name=j kind=def forwarding=false return_variable=#13 @17
                              receiver
                                local_variable_read variable=#11 @17
                              block_parameter
                                parameter variable=#14
                              body
                                scope @17
                                  variables
                                    variable_definition name=self type=#<Class:G>
                                    variable_definition #13
                                    variable_definition #14 type=nil
                                  body
                                    super forwarding=false @17
                    write @19
                      target
                        local_variable_target variable=#1 @19
                      value
                        call name=q safe_navigation=false forwarding=false attribute_write=false callee=#7 @19
                          receiver
                            constant_read name=E qualified=false type=#<Class:E> owners=[:Object] @19
                    write @20
                      target
                        local_variable_target variable=#2 @20
                      value
                        call name=j safe_navigation=false forwarding=false attribute_write=false callee=#12 @20
                          receiver
                            constant_read name=G qualified=false type=#<Class:G> owners=[:Object] @20
                    write @21
                      target
                        local_variable_target variable=#3 @21
                      value
                        super forwarding=false @21
                          arguments
                            argument @21
                              value
                                integer value=1 @21
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super without arguments and super with ... in methods that forward their arguments with ..." do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.f(a, k: 1) = k
        end
        class B < A
          def self.f(...) = super
        end
        class C < A
          def self.f(...) = super(...)
        end
        f = B.f(1, k: 2.5)
        g = C.f(1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=f type=Float
                    variable_definition #2 name=g type=Int32
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=A qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #3 name=self type=#<Class:A>
                          body
                            method_definition #4 name=f kind=def forwarding=false return_variable=#7 @6
                              receiver
                                local_variable_read variable=#3 @6
                              positional_parameters
                                parameter variable=#5 @6
                              keyword_parameters
                                parameter variable=#6 @6
                                  value
                                    integer value=1 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #5 name=a type=Int32
                                    variable_definition #6 name=k type=Float
                                    variable_definition #7 type=Float
                                  body
                                    local_variable_read variable=#6 type=Float @6
                            method_definition #8 name=f kind=def forwarding=false return_variable=#11 @6
                              receiver
                                local_variable_read variable=#3 @6
                              positional_parameters
                                parameter variable=#9 @6
                              keyword_parameters
                                parameter variable=#10 @6
                                  value
                                    integer value=1 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #9 name=a type=Int32
                                    variable_definition #10 name=k type=Int32
                                    variable_definition #11 type=Int32
                                  body
                                    local_variable_read variable=#10 type=Int32 @6
                    class @8
                      constant_path
                        constant_read name=B qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition #12 name=self type=#<Class:B>
                          body
                            method_definition #13 name=f kind=def forwarding=true return_variable=#14 @9
                              receiver
                                local_variable_read variable=#12 @9
                              positional_parameters
                                parameter variable=#16
                              keyword_parameters
                                parameter variable=#17
                              block_parameter
                                parameter variable=#15
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #14 type=Float
                                    variable_definition #15 type=nil
                                    variable_definition #16 type=Int32
                                    variable_definition #17 name=k type=Float
                                  body
                                    super forwarding=true callee=#4 @9
                                      arguments
                                        argument parameter=#5 @9
                                          value
                                            local_variable_read variable=#16 type=Int32 @9
                                        argument name=k parameter=#6 @9
                                          value
                                            local_variable_read variable=#17 type=Float @9
                    class @11
                      constant_path
                        constant_read name=C qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition #18 name=self type=#<Class:C>
                          body
                            method_definition #19 name=f kind=def forwarding=true return_variable=#20 @12
                              receiver
                                local_variable_read variable=#18 @12
                              positional_parameters
                                parameter variable=#22
                              block_parameter
                                parameter variable=#21
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #20 type=Int32
                                    variable_definition #21 type=nil
                                    variable_definition #22 type=Int32
                                  body
                                    super forwarding=true callee=#8 @12
                                      arguments
                                        argument parameter=#9 @12
                                          value
                                            local_variable_read variable=#22 type=Int32 @12
                    write @14
                      target
                        local_variable_target variable=#1 @14
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#13 @14
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @14
                          arguments
                            argument parameter=#16 @14
                              value
                                integer value=1 @14
                            argument name=k parameter=#17 @14
                              value
                                float value="2.5" @14
                    write @15
                      target
                        local_variable_target variable=#2 @15
                      value
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#19 @15
                          receiver
                            constant_read name=C qualified=false type=#<Class:C> owners=[:Object] @15
                          arguments
                            argument parameter=#22 @15
                              value
                                integer value=1 @15
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super without a block in methods given a block, no block and a block in a named parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.y = yield(1)
        end
        class B < A
          def self.y = super
        end
        class C < A
          def self.y(&b) = (b = nil; super)
        end
        a = B.y { |x| x }
        b = B.y
        c = C.y { |x| 2.5 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                    variable_definition #2 name=b type=nil
                    variable_definition #3 name=c type=Float
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=A qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #4 name=self type=#<Class:A>
                          body
                            method_definition #5 name=y kind=def forwarding=false return_variable=#6 @6
                              receiver
                                local_variable_read variable=#4 @6
                              block_parameter
                                parameter variable=#7
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #6 type=never
                                    variable_definition #7 type=nil
                                  body
                                    yield block_parameter=#7 callees=[] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                            method_definition #8 name=y kind=def forwarding=false return_variable=#9 @6
                              receiver
                                local_variable_read variable=#4 @6
                              block_parameter
                                parameter variable=#10
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #9 type=Int32
                                    variable_definition #10 type=Proc[(Int32) -> Int32]
                                  body
                                    yield block_parameter=#10 callees=[#25] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                            method_definition #11 name=y kind=def forwarding=false return_variable=#12 @6
                              receiver
                                local_variable_read variable=#4 @6
                              block_parameter
                                parameter variable=#13
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #12 type=Float
                                    variable_definition #13 type=Proc[(Int32) -> Float]
                                  body
                                    yield block_parameter=#13 callees=[#28] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                    class @8
                      constant_path
                        constant_read name=B qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition #14 name=self type=#<Class:B>
                          body
                            method_definition #15 name=y kind=def forwarding=false return_variable=#16 @9
                              receiver
                                local_variable_read variable=#14 @9
                              block_parameter
                                parameter variable=#17
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #16 type=never
                                    variable_definition #17 type=nil
                                  body
                                    super forwarding=false callee=#5 @9
                            method_definition #18 name=y kind=def forwarding=false return_variable=#19 @9
                              receiver
                                local_variable_read variable=#14 @9
                              block_parameter
                                parameter variable=#20
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #19 type=Int32
                                    variable_definition #20 type=Proc[(Int32) -> Int32]
                                  body
                                    super forwarding=false callee=#8 @9
                    class @11
                      constant_path
                        constant_read name=C qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition #21 name=self type=#<Class:C>
                          body
                            method_definition #22 name=y kind=def forwarding=false return_variable=#24 @12
                              receiver
                                local_variable_read variable=#21 @12
                              block_parameter
                                parameter variable=#23 @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #23 name=b type=Proc[(Int32) -> Float]?
                                    variable_definition #24 type=Float
                                  body
                                    write @12
                                      target
                                        local_variable_target variable=#23 @12
                                      value
                                        nil @12
                                    super forwarding=false callee=#11 @12
                    write @14
                      target
                        local_variable_target variable=#1 @14
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#18 @14
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @14
                          block
                            block #25 trailing_comma=false return_variable=#27 @14
                              positional_parameters
                                parameter variable=#26 @14
                              body
                                scope @14
                                  variables
                                    variable_definition #26 name=x type=Int32
                                    variable_definition #27 type=Int32
                                  body
                                    local_variable_read variable=#26 type=Int32 @14
                    write @15
                      target
                        local_variable_target variable=#2 @15
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#15 @15
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @15
                    write @16
                      target
                        local_variable_target variable=#3 @16
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#22 @16
                          receiver
                            constant_read name=C qualified=false type=#<Class:C> owners=[:Object] @16
                          block
                            block #28 trailing_comma=false return_variable=#30 @16
                              positional_parameters
                                parameter variable=#29 @16
                              body
                                scope @16
                                  variables
                                    variable_definition #29 name=x type=Int32
                                    variable_definition #30 type=Float
                                  body
                                    float value="2.5" @16
      TEXT

      it { is_expected.to eq(expected_text) }
    end
    context "with super without a block in methods given a Proc that may be nil and an integer with &" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.y = yield(1)
        end
        class B < A
          def self.y = super
        end
        t = true
        l = (t ? ->(x) { x } : nil)
        a = B.y(&l)
        b = B.y(&1)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=l type=Proc[(Int32) -> Int32]?
                    variable_definition #3 name=a type=Int32
                    variable_definition #4 name=b
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=A qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #5 name=self type=#<Class:A>
                          body
                            method_definition #6 name=y kind=def forwarding=false return_variable=#7 @6
                              receiver
                                local_variable_read variable=#5 @6
                              block_parameter
                                parameter variable=#8
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #7 type=Int32
                                    variable_definition #8 type=Proc[(Int32) -> Int32]?
                                  body
                                    yield block_parameter=#8 callees=[#19] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                            method_definition #9 name=y kind=def forwarding=false return_variable=#10 @6
                              receiver
                                local_variable_read variable=#5 @6
                              block_parameter
                                parameter variable=#11
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #10
                                    variable_definition #11 type=Int32
                                  body
                                    yield block_parameter=#11 callees=[] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                    class @8
                      constant_path
                        constant_read name=B qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition #12 name=self type=#<Class:B>
                          body
                            method_definition #13 name=y kind=def forwarding=false return_variable=#14 @9
                              receiver
                                local_variable_read variable=#12 @9
                              block_parameter
                                parameter variable=#15
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #14 type=Int32
                                    variable_definition #15 type=Proc[(Int32) -> Int32]?
                                  body
                                    super forwarding=false callee=#6 @9
                            method_definition #16 name=y kind=def forwarding=false return_variable=#17 @9
                              receiver
                                local_variable_read variable=#12 @9
                              block_parameter
                                parameter variable=#18
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #17
                                    variable_definition #18 type=Int32
                                  body
                                    super forwarding=false callee=#9 @9
                    write @11
                      target
                        local_variable_target variable=#1 @11
                      value
                        true @11
                    write @12
                      target
                        local_variable_target variable=#2 @12
                      value
                        if @12
                          predicate
                            local_variable_read variable=#1 type=Bool @12
                          statements reachable=true
                            lambda #19 return_variable=#21 @12
                              positional_parameters
                                parameter variable=#20 @12
                              body
                                scope @12
                                  variables
                                    variable_definition #20 name=x type=Int32
                                    variable_definition #21 type=Int32
                                  body
                                    local_variable_read variable=#20 type=Int32 @12
                          subsequent reachable=true
                            nil @12
                    write @13
                      target
                        local_variable_target variable=#3 @13
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#13 @13
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @13
                          block
                            block_argument @13
                              expression
                                local_variable_read variable=#2 type=Proc[(Int32) -> Int32]? @13
                    write @14
                      target
                        local_variable_target variable=#4 @14
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#16 @14
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @14
                          block
                            block_argument @14
                              expression
                                integer value=1 @14
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super with a block literal, with a Proc and nil given with & and with a block that breaks" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          def self.y = yield(1)
        end
        class B < A
          def self.y = super { |x| 2.5 }
        end
        class C < A
          def self.y(&b) = super(&b)
        end
        class D < A
          def self.y = super(&nil)
        end
        class E < A
          def self.y = super { |x| break 1.5 }
        end
        d = B.y
        e = C.y { |x| x }
        f = D.y { |x| x }
        g = E.y
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=d type=Float
                    variable_definition #2 name=e type=Int32
                    variable_definition #3 name=f type=nil
                    variable_definition #4 name=g type=Float
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=A qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #5 name=self type=#<Class:A>
                          body
                            method_definition #6 name=y kind=def forwarding=false return_variable=#7 @6
                              receiver
                                local_variable_read variable=#5 @6
                              block_parameter
                                parameter variable=#8
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:D>
                                    variable_definition #7 type=never
                                    variable_definition #8 type=nil
                                  body
                                    yield block_parameter=#8 callees=[] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                            method_definition #9 name=y kind=def forwarding=false return_variable=#10 @6
                              receiver
                                local_variable_read variable=#5 @6
                              block_parameter
                                parameter variable=#11
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #10 type=Float
                                    variable_definition #11 type=Proc[(Int32) -> Float]
                                  body
                                    yield block_parameter=#11 callees=[#21] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                            method_definition #12 name=y kind=def forwarding=false return_variable=#13 @6
                              receiver
                                local_variable_read variable=#5 @6
                              block_parameter
                                parameter variable=#14
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #13 type=Int32
                                    variable_definition #14 type=Proc[(Int32) -> Int32]
                                  body
                                    yield block_parameter=#14 callees=[#37] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                            method_definition #15 name=y kind=def forwarding=false return_variable=#16 @6
                              receiver
                                local_variable_read variable=#5 @6
                              block_parameter
                                parameter variable=#17
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:E>
                                    variable_definition #16 type=never
                                    variable_definition #17 type=Proc[(Int32) -> never]
                                  body
                                    yield block_parameter=#17 callees=[#34] @6
                                      arguments
                                        argument @6
                                          value
                                            integer value=1 @6
                    class @8
                      constant_path
                        constant_read name=B qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition #18 name=self type=#<Class:B>
                          body
                            method_definition #19 name=y kind=def forwarding=false return_variable=#20 @9
                              receiver
                                local_variable_read variable=#18 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #20 type=Float
                                  body
                                    super forwarding=false callee=#9 @9
                                      block
                                        block #21 trailing_comma=false return_variable=#23 @9
                                          positional_parameters
                                            parameter variable=#22 @9
                                          body
                                            scope @9
                                              variables
                                                variable_definition #22 name=x type=Int32
                                                variable_definition #23 type=Float
                                              body
                                                float value="2.5" @9
                    class @11
                      constant_path
                        constant_read name=C qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition #24 name=self type=#<Class:C>
                          body
                            method_definition #25 name=y kind=def forwarding=false return_variable=#27 @12
                              receiver
                                local_variable_read variable=#24 @12
                              block_parameter
                                parameter variable=#26 @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:C>
                                    variable_definition #26 name=b type=Proc[(Int32) -> Int32]
                                    variable_definition #27 type=Int32
                                  body
                                    super forwarding=false callee=#12 @12
                                      block
                                        block_argument @12
                                          expression
                                            local_variable_read variable=#26 type=Proc[(Int32) -> Int32] @12
                    class @14
                      constant_path
                        constant_read name=D qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition #28 name=self type=#<Class:D>
                          body
                            method_definition #29 name=y kind=def forwarding=false return_variable=#30 @15
                              receiver
                                local_variable_read variable=#28 @15
                              body
                                scope @15
                                  variables
                                    variable_definition name=self type=#<Class:D>
                                    variable_definition #30 type=never
                                  body
                                    super forwarding=false callee=#6 @15
                                      block
                                        block_argument @15
                                          expression
                                            nil @15
                    class @17
                      constant_path
                        constant_read name=E qualified=false @17
                      body
                        scope @17
                          variables
                            variable_definition #31 name=self type=#<Class:E>
                          body
                            method_definition #32 name=y kind=def forwarding=false return_variable=#33 @18
                              receiver
                                local_variable_read variable=#31 @18
                              body
                                scope @18
                                  variables
                                    variable_definition name=self type=#<Class:E>
                                    variable_definition #33 type=Float
                                  body
                                    super forwarding=false callee=#15 @18
                                      block
                                        block #34 trailing_comma=false return_variable=#36 @18
                                          positional_parameters
                                            parameter variable=#35 @18
                                          body
                                            scope @18
                                              variables
                                                variable_definition #35 name=x type=Int32
                                                variable_definition #36 type=never
                                              body
                                                break target=#34 @18
                                                  value
                                                    float value="1.5" @18
                    write @20
                      target
                        local_variable_target variable=#1 @20
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#19 @20
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @20
                    write @21
                      target
                        local_variable_target variable=#2 @21
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#25 @21
                          receiver
                            constant_read name=C qualified=false type=#<Class:C> owners=[:Object] @21
                          block
                            block #37 trailing_comma=false return_variable=#39 @21
                              positional_parameters
                                parameter variable=#38 @21
                              body
                                scope @21
                                  variables
                                    variable_definition #38 name=x type=Int32
                                    variable_definition #39 type=Int32
                                  body
                                    local_variable_read variable=#38 type=Int32 @21
                    write @22
                      target
                        local_variable_target variable=#3 @22
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#29 @22
                          receiver
                            constant_read name=D qualified=false type=#<Class:D> owners=[:Object] @22
                          block
                            block trailing_comma=false return_variable=#41 @22
                              positional_parameters
                                parameter variable=#40 @22
                              body
                                scope @22
                                  variables
                                    variable_definition #40 name=x
                                    variable_definition #41
                                  body
                                    local_variable_read variable=#40 @22
                    write @23
                      target
                        local_variable_target variable=#4 @23
                      value
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#32 @23
                          receiver
                            constant_read name=E qualified=false type=#<Class:E> owners=[:Object] @23
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super with a block literal to a method that keeps the block in a named parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class P
          def self.k(&f) = f
        end
        class Q < P
          def self.k
            v = 1
            super { v }
            v = nil
          end
        end
        h = Q.k
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=h type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=P qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #2 name=self type=#<Class:P>
                          body
                            method_definition #3 name=k kind=def forwarding=false return_variable=#5 @6
                              receiver
                                local_variable_read variable=#2 @6
                              block_parameter
                                parameter variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:Q>
                                    variable_definition #4 name=f type=Proc[() -> Int32?]
                                    variable_definition #5 type=Proc[() -> Int32?]
                                  body
                                    local_variable_read variable=#4 type=Proc[() -> Int32?] @6
                    class @8
                      constant_path
                        constant_read name=Q qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition #6 name=self type=#<Class:Q>
                          body
                            method_definition #7 name=k kind=def forwarding=false return_variable=#9 @9
                              receiver
                                local_variable_read variable=#6 @9
                              body
                                scope @9
                                  variables
                                    variable_definition name=self type=#<Class:Q>
                                    variable_definition #8 name=v type=Int32?
                                    variable_definition #9 type=nil
                                  body
                                    write @10
                                      target
                                        local_variable_target variable=#8 @10
                                      value
                                        integer value=1 @10
                                    super forwarding=false callee=#3 @11
                                      block
                                        block trailing_comma=false return_variable=#10 @11
                                          body
                                            scope @11
                                              variables
                                                variable_definition #10 type=Int32?
                                              body
                                                local_variable_read variable=#8 type=Int32? @11
                                    write @12
                                      target
                                        local_variable_target variable=#8 @12
                                      value
                                        nil @12
                    write @15
                      target
                        local_variable_target variable=#1 @15
                      value
                        call name=k safe_navigation=false forwarding=false attribute_write=false callee=#7 @15
                          receiver
                            constant_read name=Q qualified=false type=#<Class:Q> owners=[:Object] @15
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super to lambda with a block literal that returns and without a block" do
      let(:source) { <<~RUBY }
        #{prelude}class Class
        end
        class Object
          Primitive.builtin_def :lambda, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class I
          def self.lambda = super { |x| return 1 }
        end
        class J
          def self.lambda = super
        end
        l = I.lambda
        n = l.call(3)
        o = l.call(3, 4)
        m = J.lambda { |x| x }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=l type=Proc[(Int32) -> Int32]
                    variable_definition #2 name=n type=Int32
                    variable_definition #3 name=o type=nil
                    variable_definition #4 name=m type=nil
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=Class qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Class>
                    class @7
                      constant_path
                        constant_read name=Object qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #5 name=lambda kind=builtin_def forwarding=false return_variable=#6 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self
                                    variable_definition #6 type=Proc
                    class @10
                      constant_path
                        constant_read name=Proc qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #7 name=call kind=def forwarding=true return_variable=#8 @11
                              positional_parameters
                                parameter variable=#9
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Int32]
                                    variable_definition #8 type=Int32
                                    variable_definition #9 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#17] @11
                                      arguments
                                        argument @11
                                          value
                                            local_variable_read variable=#9 type=Int32 @11
                            method_definition #10 name=call kind=def forwarding=true return_variable=#11 @11
                              positional_parameters
                                parameter variable=#12
                                parameter variable=#13
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=Proc[(Int32) -> Int32]
                                    variable_definition #11 type=never
                                    variable_definition #12 type=Int32
                                    variable_definition #13 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#17] @11
                                      arguments
                                        argument @11
                                          value
                                            local_variable_read variable=#12 type=Int32 @11
                                        argument @11
                                          value
                                            local_variable_read variable=#13 type=Int32 @11
                    class @13
                      constant_path
                        constant_read name=I qualified=false @13
                      body
                        scope @13
                          variables
                            variable_definition #14 name=self type=#<Class:I>
                          body
                            method_definition #15 name=lambda kind=def forwarding=false return_variable=#16 @14
                              receiver
                                local_variable_read variable=#14 @14
                              body
                                scope @14
                                  variables
                                    variable_definition name=self type=#<Class:I>
                                    variable_definition #16 type=Proc[(Int32) -> Int32]
                                  body
                                    super forwarding=false callee=#5 @14
                                      block
                                        block #17 trailing_comma=false return_variable=#19 @14
                                          positional_parameters
                                            parameter variable=#18 @14
                                          body
                                            scope @14
                                              variables
                                                variable_definition #18 name=x type=Int32
                                                variable_definition #19 type=Int32
                                              body
                                                return target=#17 @14
                                                  value
                                                    integer value=1 @14
                    class @16
                      constant_path
                        constant_read name=J qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition #20 name=self type=#<Class:J>
                          body
                            method_definition #21 name=lambda kind=def forwarding=false return_variable=#22 @17
                              receiver
                                local_variable_read variable=#20 @17
                              block_parameter
                                parameter variable=#23
                              body
                                scope @17
                                  variables
                                    variable_definition name=self type=#<Class:J>
                                    variable_definition #22 type=never
                                    variable_definition #23
                                  body
                                    super forwarding=false callee=#5 @17
                    write @19
                      target
                        local_variable_target variable=#1 @19
                      value
                        call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#15 @19
                          receiver
                            constant_read name=I qualified=false type=#<Class:I> owners=[:Object] @19
                    write @20
                      target
                        local_variable_target variable=#2 @20
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#7 @20
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32) -> Int32] @20
                          arguments
                            argument parameter=#9 @20
                              value
                                integer value=3 @20
                    write @21
                      target
                        local_variable_target variable=#3 @21
                      value
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#10 @21
                          receiver
                            local_variable_read variable=#1 type=Proc[(Int32) -> Int32] @21
                          arguments
                            argument parameter=#12 @21
                              value
                                integer value=3 @21
                            argument parameter=#13 @21
                              value
                                integer value=4 @21
                    write @22
                      target
                        local_variable_target variable=#4 @22
                      value
                        call name=lambda safe_navigation=false forwarding=false attribute_write=false callee=#21 @22
                          receiver
                            constant_read name=J qualified=false type=#<Class:J> owners=[:Object] @22
                          block
                            block trailing_comma=false return_variable=#25 @22
                              positional_parameters
                                parameter variable=#24 @22
                              body
                                scope @22
                                  variables
                                    variable_definition #24 name=x
                                    variable_definition #25
                                  body
                                    local_variable_read variable=#24 @22
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super without arguments to a native method with an argument that may be nil and a row for nil" do
      let(:source) { <<~RUBY }
        #{prelude}class A
          class << self
            Primitive.native_def :add, function: :add_int, returns: Int, parameters: { other: Int }
            Primitive.native_def :add, function: :add_nil, returns: nil, parameters: { other: nil }
          end
        end
        class B < A
          def self.add(other) = super
        end
        t = true
        a = (t ? 1 : nil)
        r = B.add(a)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=t type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=r type=Int32?
                  body
        #{prelude_classes}
                    class @5
                      constant_path
                        constant_read name=A qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition #4 name=self type=#<Class:A>
                          body
                            singleton_class @6
                              expression
                                local_variable_read variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=#<Class:#<Class:A>>
                                  body
                                    method_definition #5 name=add kind=native_def function=add_int forwarding=false return_variable=#7 @7
                                      positional_parameters
                                        parameter variable=#6 @7
                                      body
                                        scope @7
                                          variables
                                            variable_definition name=self
                                            variable_definition #6 name=other type=Int32
                                            variable_definition #7 type=Int32
                                    method_definition #8 name=add kind=native_def function=add_nil forwarding=false return_variable=#10 @8
                                      positional_parameters
                                        parameter variable=#9 @8
                                      body
                                        scope @8
                                          variables
                                            variable_definition name=self
                                            variable_definition #9 name=other type=nil
                                            variable_definition #10 type=nil
                    class @11
                      constant_path
                        constant_read name=B qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition #11 name=self type=#<Class:B>
                          body
                            method_definition #12 name=add kind=def forwarding=false return_variable=#14 @12
                              receiver
                                local_variable_read variable=#11 @12
                              positional_parameters
                                parameter variable=#13 @12
                              block_parameter
                                parameter variable=#15
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #13 name=other type=Int32?
                                    variable_definition #14 type=Int32?
                                    variable_definition #15 type=nil
                                  body
                                    super forwarding=false callee=#5 @12
                                      arguments
                                        argument parameter=#6 @12
                                          value
                                            local_variable_read variable=#13 type=Int32? @12
                                      nil_argument_paths
                                        nil_argument_path nil_arguments=[0] callee=#8 @12
                    write @14
                      target
                        local_variable_target variable=#1 @14
                      value
                        true @14
                    write @15
                      target
                        local_variable_target variable=#2 @15
                      value
                        if @15
                          predicate
                            local_variable_read variable=#1 type=Bool @15
                          statements reachable=true
                            integer value=1 @15
                          subsequent reachable=true
                            nil @15
                    write @16
                      target
                        local_variable_target variable=#3 @16
                      value
                        call name=add safe_navigation=false forwarding=false attribute_write=false callee=#12 @16
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @16
                          arguments
                            argument parameter=#13 @16
                              value
                                local_variable_read variable=#2 type=Int32? @16
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a rescue clause that reads its exception only inside it" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue => e
          e
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
                    begin @1
                      statements
                        integer value=1 @2
                      rescue_clauses
                        rescue variable=#1 @3
                          variables
                            variable_definition #1 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#1 type=nil @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with two rescue clauses that read the same exception variable only inside them" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue A => e
          e
        rescue B => e
          e
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
                    begin @1
                      statements
                        integer value=1 @2
                      rescue_clauses
                        rescue variable=#1 @3
                          exceptions
                            constant_read name=A qualified=false owners=[] @3
                          variables
                            variable_definition #1 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#1 type=nil @4
                        rescue variable=#2 @5
                          exceptions
                            constant_read name=B qualified=false owners=[] @5
                          variables
                            variable_definition #2 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#2 type=nil @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a rescue clause inside a rescue clause that reads the outer exception" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue => e
          begin
            2
          rescue
            e
          end
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
                    begin @1
                      statements
                        integer value=1 @2
                      rescue_clauses
                        rescue variable=#1 @3
                          variables
                            variable_definition #1 name=e type=nil
                          statements reachable=false
                            begin @4
                              statements
                                integer value=2 @5
                              rescue_clauses
                                rescue @6
                                  statements reachable=false
                                    local_variable_read variable=#1 type=nil @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a rescue clause whose exception variable is read after the begin" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue => e
          e
        end
        e
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=e type=nil
                  body
                    begin @1
                      statements
                        integer value=1 @2
                      rescue_clauses
                        rescue variable=#1 @3
                          statements reachable=false
                            local_variable_read variable=#1 type=nil @4
                    local_variable_read variable=#1 type=nil @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method defined inside a rescue clause" do
      let(:source) { <<~RUBY }
        #{prelude}begin
          1
        rescue
          def m(a) = a
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
        #{prelude_classes}
                    begin @5
                      statements
                        integer value=1 @6
                      rescue_clauses
                        rescue @7
                          statements reachable=false
                            method_definition name=m kind=def forwarding=false return_variable=#2 @8
                              positional_parameters
                                parameter variable=#1 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self
                                    variable_definition #1 name=a
                                    variable_definition #2
                                  body
                                    local_variable_read variable=#1 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a local variable that each copy of a rescue clause writes with its own type and then reads" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class Foo < StandardError
          def code = 1
        end
        class Bar < StandardError
          def code = "b"
        end
        def f = Primitive.raise_exception(Foo)
        def g = Primitive.raise_exception(Bar)
        c = true
        begin
          c ? f : g
        rescue => e
          x = e.code
          x
          nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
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
                    class @5
                      constant_path
                        constant_read name=Exception qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Exception>
                          body
                            method_definition #2 name=initialize kind=def forwarding=false return_variable=#4 @6
                              positional_parameters
                                parameter variable=#3 @6
                                  value
                                    nil @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Foo
                                    variable_definition #3 name=message type=nil
                                    variable_definition #4 type=nil
                                  body
                                    nil @6
                            method_definition #5 name=initialize kind=def forwarding=false return_variable=#7 @6
                              positional_parameters
                                parameter variable=#6 @6
                                  value
                                    nil @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Bar
                                    variable_definition #6 name=message type=nil
                                    variable_definition #7 type=nil
                                  body
                                    nil @6
                    class @8
                      constant_path
                        constant_read name=StandardError qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @10
                      constant_path
                        constant_read name=Foo qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:Foo>
                          body
                            method_definition #8 name=code kind=def forwarding=false return_variable=#9 @11
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=Foo
                                    variable_definition #9 type=Int32
                                  body
                                    integer value=1 @11
                    class @13
                      constant_path
                        constant_read name=Bar qualified=false @13
                      body
                        scope @13
                          variables
                            variable_definition name=self type=#<Class:Bar>
                          body
                            method_definition #10 name=code kind=def forwarding=false return_variable=#11 @14
                              body
                                scope @14
                                  variables
                                    variable_definition name=self type=Bar
                                    variable_definition #11 type=String
                                  body
                                    string value="b" @14
                    method_definition #12 name=f kind=def forwarding=false return_variable=#13 @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=Object
                            variable_definition #13 type=never
                          body
                            raise_exception forwarding=false exception_class=Foo callee=#2 @16
                              arguments
                                argument @16
                                  value
                                    constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @16
                    method_definition #14 name=g kind=def forwarding=false return_variable=#15 @17
                      body
                        scope @17
                          variables
                            variable_definition name=self type=Object
                            variable_definition #15 type=never
                          body
                            raise_exception forwarding=false exception_class=Bar callee=#5 @17
                              arguments
                                argument @17
                                  value
                                    constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @17
                    write @18
                      target
                        local_variable_target variable=#1 @18
                      value
                        true @18
                    begin @19
                      statements
                        if @20
                          predicate
                            local_variable_read variable=#1 type=Bool @20
                          statements reachable=true
                            call name=f safe_navigation=false forwarding=false attribute_write=false callee=#12 @20
                          subsequent reachable=true
                            call name=g safe_navigation=false forwarding=false attribute_write=false callee=#14 @20
                      rescue_clauses
                        rescue variable=#16 exception_class=Foo @21
                          variables
                            variable_definition #16 name=e type=Foo
                            variable_definition #17 name=x type=Int32
                          statements reachable=true
                            write @22
                              target
                                local_variable_target variable=#17 @22
                              value
                                call name=code safe_navigation=false forwarding=false attribute_write=false callee=#8 @22
                                  receiver
                                    local_variable_read variable=#16 type=Foo @22
                            local_variable_read variable=#17 type=Int32 @23
                            nil @24
                        rescue variable=#18 exception_class=Bar @21
                          variables
                            variable_definition #18 name=e type=Bar
                            variable_definition #19 name=x type=String
                          statements reachable=true
                            write @22
                              target
                                local_variable_target variable=#19 @22
                              value
                                call name=code safe_navigation=false forwarding=false attribute_write=false callee=#10 @22
                                  receiver
                                    local_variable_read variable=#18 type=Bar @22
                            local_variable_read variable=#19 type=String @23
                            nil @24
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with locals a rescue clause reads before writing them, reads after the begin or takes as parameters" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a)
          1
        rescue
          a = 2
          a
        end
        begin
          1
        rescue
          x = x
          y = 2
        end
        y
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=x type=nil
                    variable_definition #2 name=y type=Int32?
                  body
        #{prelude_classes}
                    method_definition name=m kind=def forwarding=false return_variable=#4 @5
                      positional_parameters
                        parameter variable=#3 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self
                            variable_definition #3 name=a
                            variable_definition #4
                          body
                            begin @5
                              statements
                                integer value=1 @6
                              rescue_clauses
                                rescue @7
                                  statements
                                    write @8
                                      target
                                        local_variable_target variable=#3 @8
                                      value
                                        integer value=2 @8
                                    local_variable_read variable=#3 @9
                    begin @11
                      statements
                        integer value=1 @12
                      rescue_clauses
                        rescue @13
                          statements reachable=false
                            write @14
                              target
                                local_variable_target variable=#1 @14
                              value
                                local_variable_read variable=#1 type=nil @14
                            write @15
                              target
                                local_variable_target variable=#2 @15
                              value
                                integer value=2 @15
                    local_variable_read variable=#2 type=nil @17
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with locals a rescue clause writes on every way that reaches a read of them" do
      let(:source) { <<~RUBY }
        c = true
        begin
          1
        rescue
          if c
            a = 1
          else
            a = 2
          end
          a
          unless c
            b = 1
          else
            b = 2
          end
          b
          case
          when c then d = 1
          else d = 2
          end
          d
          while c
            if c
              g = 1
            else
              break
            end
            g
          end
          if c
            f = 1
          else
            retry
          end
          f
          begin
            1
          ensure
            h = 1
          end
          h
          if c
            q = 1
          else
            Primitive.raise_exception
          end
          q
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    begin #2 @2
                      statements
                        integer value=1 @3
                      rescue_clauses
                        rescue @4
                          variables
                            variable_definition #3 name=a type=Int32
                            variable_definition #4 name=b type=Int32
                            variable_definition #5 name=d type=Int32
                            variable_definition #6 name=g type=Int32
                            variable_definition #7 name=f type=Int32
                            variable_definition #8 name=h type=Int32
                            variable_definition #9 name=q type=Int32
                          statements reachable=false
                            if @5
                              predicate
                                local_variable_read variable=#1 type=Bool @5
                              statements reachable=true
                                write @6
                                  target
                                    local_variable_target variable=#3 @6
                                  value
                                    integer value=1 @6
                              subsequent reachable=true
                                write @8
                                  target
                                    local_variable_target variable=#3 @8
                                  value
                                    integer value=2 @8
                            local_variable_read variable=#3 type=Int32 @10
                            if @11
                              predicate
                                local_variable_read variable=#1 type=Bool @11
                              statements reachable=true
                                write @14
                                  target
                                    local_variable_target variable=#4 @14
                                  value
                                    integer value=2 @14
                              subsequent reachable=true
                                write @12
                                  target
                                    local_variable_target variable=#4 @12
                                  value
                                    integer value=1 @12
                            local_variable_read variable=#4 type=Int32 @16
                            case @17
                              conditions
                                when @18
                                  conditions
                                    local_variable_read variable=#1 type=Bool @18
                                  statements
                                    write @18
                                      target
                                        local_variable_target variable=#5 @18
                                      value
                                        integer value=1 @18
                              else_clause
                                write @19
                                  target
                                    local_variable_target variable=#5 @19
                                  value
                                    integer value=2 @19
                            local_variable_read variable=#5 type=Int32 @21
                            while #10 begin_modifier=false @22
                              predicate
                                local_variable_read variable=#1 type=Bool @22
                              statements reachable=true
                                if @23
                                  predicate
                                    local_variable_read variable=#1 type=Bool @23
                                  statements reachable=true
                                    write @24
                                      target
                                        local_variable_target variable=#6 @24
                                      value
                                        integer value=1 @24
                                  subsequent reachable=true
                                    break target=#10 @26
                                local_variable_read variable=#6 type=Int32 @28
                            if @30
                              predicate
                                local_variable_read variable=#1 type=Bool @30
                              statements reachable=true
                                write @31
                                  target
                                    local_variable_target variable=#7 @31
                                  value
                                    integer value=1 @31
                              subsequent reachable=true
                                retry target=#2 @33
                            local_variable_read variable=#7 type=Int32 @35
                            begin #11 @36
                              statements
                                integer value=1 @37
                              ensure_clause
                                ensure kind=normal source=#11 @38
                                  statements reachable=true
                                    write @39
                                      target
                                        local_variable_target variable=#8 @39
                                      value
                                        integer value=1 @39
                            local_variable_read variable=#8 type=Int32 @41
                            if @42
                              predicate
                                local_variable_read variable=#1 type=Bool @42
                              statements reachable=true
                                write @43
                                  target
                                    local_variable_target variable=#9 @43
                                  value
                                    integer value=1 @43
                              subsequent reachable=true
                                raise_exception forwarding=false @45
                            local_variable_read variable=#9 type=Int32 @47
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an else value followed by an assignment in ensure" do
      let(:source) { <<~RUBY }
        value = begin
          1
        rescue
          :rescued
        else
          "value"
        ensure
          count = 1
        end
        value
        count
      RUBY

      let(:expected_reads) { <<~TEXT.gsub(/^/, " " * 12) }
        local_variable_read variable=#1 type=String @10
        local_variable_read variable=#2 type=Int32 @11
      TEXT

      it { is_expected.to include(expected_reads) }
    end

    context "with an uncaught exception passing through an inner ensure" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        begin
          begin
            Primitive.raise_exception(CleanupError)
          ensure
            cleaned = 1
          end
        rescue CleanupError
          cleaned
        end
      RUBY

      it { is_expected.to match(/local_variable_read variable=#\d+ type=Int32 @17/) }
    end

    context "with two rescue classes read by the same ensure" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception; end
        class FirstError < CleanupError
          def cleanup = 1
        end
        class SecondError < CleanupError
          def cleanup = "second"
        end
        def run(flag)
          begin
            if flag
              Primitive.raise_exception(FirstError)
            else
              Primitive.raise_exception(SecondError)
            end
          rescue CleanupError => e
            nil
          ensure
            e.cleanup
          end
        end
        run(true)
      RUBY

      it { is_expected.to match(/call name=cleanup .*callee=#\d+ @25.*call name=cleanup .*callee=#\d+ @25/m) }
    end

    context "with a return in ensure replacing the pending return" do
      let(:source) { <<~RUBY }
        #{prelude}def run
          begin
            return "pending"
          ensure
            return 1
          end
        end
        value = run
        value
      RUBY

      it { is_expected.to match(/local_variable_read variable=#\d+ type=Int32 @13/) }
    end

    context "with a retry that runs an inner ensure before the next trial" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class RetryError < Exception
        end
        count = nil
        begin
          count
          Primitive.raise_exception(RetryError)
        rescue RetryError
          begin
            retry
          ensure
            count = 1
          end
        end
      RUBY

      it { is_expected.to match(/local_variable_read variable=#\d+ type=Int32\? @12/) }
    end

    context "with a new exception in ensure while a different instance is pending" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class PendingError < Exception
        end
        begin
          begin
            Primitive.raise_exception(PendingError)
          ensure
            Primitive.raise_exception(PendingError)
          end
        rescue PendingError
          :unreachable
        end
      RUBY

      it { is_expected.not_to include("rescue exception_class=PendingError") }
    end

    context "with a local assigned in rescue whose type is used only by the corresponding ensure" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception; end
        class FirstError < CleanupError
          def code = 1
        end
        class SecondError < CleanupError
          def code = "second"
        end
        def run(flag)
          begin
            if flag
              Primitive.raise_exception(FirstError)
            else
              Primitive.raise_exception(SecondError)
            end
          rescue CleanupError => e
            code = e.code
            nil
          ensure
            code
          end
        end
        run(true)
      RUBY

      it { is_expected.to match(/type=Int32 @26.*type=String @26/m) }
    end

    context "with a block break replaced by a return in the yielding method's ensure" do
      let(:source) { <<~RUBY }
        #{prelude}def invoke
          yield
        ensure
          return 1
        end
        value = invoke { break "pending" }
        value
      RUBY

      it { is_expected.to match(/local_variable_read variable=#\d+ type=Int32 @11/) }
    end

    context "with a shared yielding method invoked by two different blocks that break" do
      let(:source) { <<~RUBY }
        #{prelude}def invoke = yield
        def left
          begin
            invoke { break 1 }
          ensure
            0
          end
        end
        def right
          invoke { break 2 }
        end
        left
        right
      RUBY

      it { is_expected.not_to include("ensure kind=break") }
    end

    context "with a block break through ensure before a method's normal return" do
      let(:source) { <<~RUBY }
        #{prelude}def invoke
          yield
          "unreachable"
        ensure
          0
        end
        value = invoke { break 1 }
        value
      RUBY

      it { is_expected.to match(/local_variable_read variable=#\d+ type=Int32 @12/) }
    end

    context "with locals a rescue clause writes on some ways that reach a read of them" do
      let(:source) { <<~RUBY }
        c = true
        begin
          1
        rescue
          if c
            a = 1
          end
          a
          c && b = true
          b
          c || d = true
          d
          while c
            g = 1
          end
          g
          begin
            f = 1
          rescue
          end
          f
          x ||= 1
          c&.foo(m = 1)
          m
          begin
            k = 1
          end while c
          k
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                    variable_definition #2 name=a type=Int32?
                    variable_definition #3 name=b type=Bool?
                    variable_definition #4 name=d type=Bool?
                    variable_definition #5 name=g type=Int32?
                    variable_definition #6 name=f type=Int32
                    variable_definition #7 name=x type=Int32?
                    variable_definition #8 name=m type=Int32?
                    variable_definition #9 name=k type=Int32?
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        true @1
                    begin @2
                      statements
                        integer value=1 @3
                      rescue_clauses
                        rescue @4
                          statements reachable=false
                            if @5
                              predicate
                                local_variable_read variable=#1 type=Bool @5
                              statements reachable=true
                                write @6
                                  target
                                    local_variable_target variable=#2 @6
                                  value
                                    integer value=1 @6
                            local_variable_read variable=#2 type=Int32? @8
                            and @9
                              left
                                local_variable_read variable=#1 type=Bool @9
                              right reachable=true
                                write @9
                                  target
                                    local_variable_target variable=#3 @9
                                  value
                                    true @9
                            local_variable_read variable=#3 type=Bool? @10
                            or @11
                              left
                                local_variable_read variable=#1 type=Bool @11
                              right reachable=true
                                write @11
                                  target
                                    local_variable_target variable=#4 @11
                                  value
                                    true @11
                            local_variable_read variable=#4 type=Bool? @12
                            while begin_modifier=false @13
                              predicate
                                local_variable_read variable=#1 type=Bool @13
                              statements reachable=true
                                write @14
                                  target
                                    local_variable_target variable=#5 @14
                                  value
                                    integer value=1 @14
                            local_variable_read variable=#5 type=Int32? @16
                            begin @17
                              statements
                                write @18
                                  target
                                    local_variable_target variable=#6 @18
                                  value
                                    integer value=1 @18
                              rescue_clauses
                                rescue @19
                            local_variable_read variable=#6 type=Int32 @21
                            or @22
                              left
                                local_variable_read variable=#7 type=nil @22
                              right reachable=true
                                write @22
                                  target
                                    local_variable_target variable=#7 @22
                                  value
                                    integer value=1 @22
                            call name=foo safe_navigation=true forwarding=false attribute_write=false @23
                              receiver
                                local_variable_read variable=#1 type=Bool @23
                              arguments reachable=true
                                argument @23
                                  value
                                    write @23
                                      target
                                        local_variable_target variable=#8 @23
                                      value
                                        integer value=1 @23
                            local_variable_read variable=#8 type=Int32? @24
                            while begin_modifier=true @25
                              predicate
                                local_variable_read variable=#1 type=Bool @27
                              statements reachable=true
                                write @26
                                  target
                                    local_variable_target variable=#9 @26
                                  value
                                    integer value=1 @26
                            local_variable_read variable=#9 type=Int32? @28
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with locals a rescue clause writes and then reads in a block and in a lambda" do
      let(:source) { <<~RUBY }
        #{prelude}def run = yield
        begin
          1
        rescue
          a = 1
          run { a }
          b = 1
          -> { b }
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Int32
                    variable_definition #2 name=b type=Int32
                  body
        #{prelude_classes}
                    method_definition #3 name=run kind=def forwarding=false return_variable=#4 @5
                      block_parameter
                        parameter variable=#5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 type=Int32
                            variable_definition #5 type=Proc[() -> Int32]
                          body
                            yield block_parameter=#5 callees=[#6] @5
                    begin @6
                      statements
                        integer value=1 @7
                      rescue_clauses
                        rescue @8
                          statements reachable=false
                            write @9
                              target
                                local_variable_target variable=#1 @9
                              value
                                integer value=1 @9
                            call name=run safe_navigation=false forwarding=false attribute_write=false callee=#3 @10
                              block
                                block #6 trailing_comma=false return_variable=#7 @10
                                  body
                                    scope @10
                                      variables
                                        variable_definition #7 type=Int32
                                      body
                                        local_variable_read variable=#1 type=Int32 @10
                            write @11
                              target
                                local_variable_target variable=#2 @11
                              value
                                integer value=1 @11
                            lambda return_variable=#8 @12
                              body
                                scope @12
                                  variables
                                    variable_definition #8 type=Int32
                                  body
                                    local_variable_read variable=#2 type=Int32 @12
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with locals used up by side-by-side rescue clauses, by an inner clause and by an outer and an inner one" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue A
          a = 1
          a
        rescue B
          a = 2
          a
        end
        begin
          1
        rescue
          b = 1
          begin
            2
          rescue
            d = 1
            d
            b = 2
          end
          b
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
                    begin @1
                      statements
                        integer value=1 @2
                      rescue_clauses
                        rescue @3
                          exceptions
                            constant_read name=A qualified=false owners=[] @3
                          variables
                            variable_definition #1 name=a type=Int32
                          statements reachable=false
                            write @4
                              target
                                local_variable_target variable=#1 @4
                              value
                                integer value=1 @4
                            local_variable_read variable=#1 type=Int32 @5
                        rescue @6
                          exceptions
                            constant_read name=B qualified=false owners=[] @6
                          variables
                            variable_definition #2 name=a type=Int32
                          statements reachable=false
                            write @7
                              target
                                local_variable_target variable=#2 @7
                              value
                                integer value=2 @7
                            local_variable_read variable=#2 type=Int32 @8
                    begin @10
                      statements
                        integer value=1 @11
                      rescue_clauses
                        rescue @12
                          variables
                            variable_definition #3 name=b type=Int32
                          statements reachable=false
                            write @13
                              target
                                local_variable_target variable=#3 @13
                              value
                                integer value=1 @13
                            begin @14
                              statements
                                integer value=2 @15
                              rescue_clauses
                                rescue @16
                                  variables
                                    variable_definition #4 name=d type=Int32
                                  statements reachable=false
                                    write @17
                                      target
                                        local_variable_target variable=#4 @17
                                      value
                                        integer value=1 @17
                                    local_variable_read variable=#4 type=Int32 @18
                                    write @19
                                      target
                                        local_variable_target variable=#3 @19
                                      value
                                        integer value=2 @19
                            local_variable_read variable=#3 type=Int32 @21
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with raise exceptions of nothing, a message, a class, a class and a message, an exception and 1" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Class
          def new(...)
            Primitive.new_instance(...)
          end
        end
        class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        class Foo < StandardError
        end
        def r0 = Primitive.raise_exception
        def r1 = Primitive.raise_exception("x")
        def r2 = Primitive.raise_exception(Foo)
        def r3 = Primitive.raise_exception(Foo, "x")
        def r4(e) = Primitive.raise_exception(e)
        def r5 = Primitive.raise_exception(1)
        r0
        r1
        r2
        r3
        r4(Foo.new)
        r5
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                          body
                            method_definition name=initialize kind=def forwarding=false return_variable=#1 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #1
                    class @4
                      constant_path
                        constant_read name=Object qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Object>
                    class @6
                      constant_path
                        constant_read name=Class qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Class>
                          body
                            method_definition #2 name=new kind=def forwarding=true return_variable=#3 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:Foo>
                                    variable_definition #3 type=Foo
                                  body
                                    new_instance forwarding=true callee=#7 @8
                    class @11
                      constant_path
                        constant_read name=Exception qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:Exception>
                          body
                            method_definition #4 name=initialize kind=def forwarding=false return_variable=#6 @12
                              positional_parameters
                                parameter variable=#5 @12
                                  value
                                    nil @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=RuntimeError
                                    variable_definition #5 name=message type=String
                                    variable_definition #6 type=nil
                                  body
                                    nil @12
                            method_definition #7 name=initialize kind=def forwarding=false return_variable=#9 @12
                              positional_parameters
                                parameter variable=#8 @12
                                  value
                                    nil @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=Foo
                                    variable_definition #8 name=message type=nil
                                    variable_definition #9 type=nil
                                  body
                                    nil @12
                            method_definition #10 name=initialize kind=def forwarding=false return_variable=#12 @12
                              positional_parameters
                                parameter variable=#11 @12
                                  value
                                    nil @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=Foo
                                    variable_definition #11 name=message type=String
                                    variable_definition #12 type=nil
                                  body
                                    nil @12
                    class @14
                      constant_path
                        constant_read name=StandardError qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @16
                      constant_path
                        constant_read name=RuntimeError qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=#<Class:RuntimeError>
                    class @18
                      constant_path
                        constant_read name=Foo qualified=false @18
                      body
                        scope @18
                          variables
                            variable_definition name=self type=#<Class:Foo>
                    method_definition #13 name=r0 kind=def forwarding=false return_variable=#14 @20
                      body
                        scope @20
                          variables
                            variable_definition name=self type=Object
                            variable_definition #14 type=never
                          body
                            raise_exception forwarding=false @20
                    method_definition #15 name=r1 kind=def forwarding=false return_variable=#16 @21
                      body
                        scope @21
                          variables
                            variable_definition name=self type=Object
                            variable_definition #16 type=never
                          body
                            raise_exception forwarding=false exception_class=RuntimeError callee=#4 @21
                              arguments
                                argument parameter=#5 @21
                                  value
                                    string value="x" @21
                    method_definition #17 name=r2 kind=def forwarding=false return_variable=#18 @22
                      body
                        scope @22
                          variables
                            variable_definition name=self type=Object
                            variable_definition #18 type=never
                          body
                            raise_exception forwarding=false exception_class=Foo callee=#7 @22
                              arguments
                                argument @22
                                  value
                                    constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @22
                    method_definition #19 name=r3 kind=def forwarding=false return_variable=#20 @23
                      body
                        scope @23
                          variables
                            variable_definition name=self type=Object
                            variable_definition #20 type=never
                          body
                            raise_exception forwarding=false exception_class=Foo callee=#10 @23
                              arguments
                                argument @23
                                  value
                                    constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @23
                                argument parameter=#11 @23
                                  value
                                    string value="x" @23
                    method_definition #21 name=r4 kind=def forwarding=false return_variable=#23 @24
                      positional_parameters
                        parameter variable=#22 @24
                      body
                        scope @24
                          variables
                            variable_definition name=self type=Object
                            variable_definition #22 name=e type=Foo
                            variable_definition #23 type=never
                          body
                            raise_exception forwarding=false @24
                              arguments
                                argument @24
                                  value
                                    local_variable_read variable=#22 type=Foo @24
                    method_definition #24 name=r5 kind=def forwarding=false return_variable=#25 @25
                      body
                        scope @25
                          variables
                            variable_definition name=self type=Object
                            variable_definition #25 type=never
                          body
                            raise_exception forwarding=false @25
                              arguments
                                argument @25
                                  value
                                    integer value=1 @25
                    call name=r0 safe_navigation=false forwarding=false attribute_write=false callee=#13 @26
                    call name=r1 safe_navigation=false forwarding=false attribute_write=false callee=#15 @27
                    call name=r2 safe_navigation=false forwarding=false attribute_write=false callee=#17 @28
                    call name=r3 safe_navigation=false forwarding=false attribute_write=false callee=#19 @29
                    call name=r4 safe_navigation=false forwarding=false attribute_write=false callee=#21 @30
                      arguments
                        argument parameter=#22 @30
                          value
                            call name=new safe_navigation=false forwarding=false attribute_write=false callee=#2 @30
                              receiver
                                constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @30
                    call name=r5 safe_navigation=false forwarding=false attribute_write=false callee=#24 @31
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with exceptions from methods that rescue clauses catch in order and a clause no exception reaches" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class ArgumentError < StandardError
        end
        class TypeError < StandardError
        end
        class Bar < StandardError
        end
        class Foo < Exception
        end
        def f = Primitive.raise_exception(ArgumentError)
        def g = Primitive.raise_exception(TypeError)
        def h = Primitive.raise_exception(Bar)
        c = true
        begin
          if c
            f
          elsif c
            g
          else
            h
          end
        rescue ArgumentError => e
          e; nil
        rescue StandardError, Foo => e
          e; nil
        rescue Foo
          2
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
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
                    class @5
                      constant_path
                        constant_read name=Exception qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Exception>
                          body
                            method_definition #2 name=initialize kind=def forwarding=false return_variable=#4 @6
                              positional_parameters
                                parameter variable=#3 @6
                                  value
                                    nil @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=ArgumentError
                                    variable_definition #3 name=message type=nil
                                    variable_definition #4 type=nil
                                  body
                                    nil @6
                            method_definition #5 name=initialize kind=def forwarding=false return_variable=#7 @6
                              positional_parameters
                                parameter variable=#6 @6
                                  value
                                    nil @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=TypeError
                                    variable_definition #6 name=message type=nil
                                    variable_definition #7 type=nil
                                  body
                                    nil @6
                            method_definition #8 name=initialize kind=def forwarding=false return_variable=#10 @6
                              positional_parameters
                                parameter variable=#9 @6
                                  value
                                    nil @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Bar
                                    variable_definition #9 name=message type=nil
                                    variable_definition #10 type=nil
                                  body
                                    nil @6
                    class @8
                      constant_path
                        constant_read name=StandardError qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @10
                      constant_path
                        constant_read name=ArgumentError qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:ArgumentError>
                    class @12
                      constant_path
                        constant_read name=TypeError qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:TypeError>
                    class @14
                      constant_path
                        constant_read name=Bar qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=#<Class:Bar>
                    class @16
                      constant_path
                        constant_read name=Foo qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=#<Class:Foo>
                    method_definition #11 name=f kind=def forwarding=false return_variable=#12 @18
                      body
                        scope @18
                          variables
                            variable_definition name=self type=Object
                            variable_definition #12 type=never
                          body
                            raise_exception forwarding=false exception_class=ArgumentError callee=#2 @18
                              arguments
                                argument @18
                                  value
                                    constant_read name=ArgumentError qualified=false type=#<Class:ArgumentError> owners=[:Object] @18
                    method_definition #13 name=g kind=def forwarding=false return_variable=#14 @19
                      body
                        scope @19
                          variables
                            variable_definition name=self type=Object
                            variable_definition #14 type=never
                          body
                            raise_exception forwarding=false exception_class=TypeError callee=#5 @19
                              arguments
                                argument @19
                                  value
                                    constant_read name=TypeError qualified=false type=#<Class:TypeError> owners=[:Object] @19
                    method_definition #15 name=h kind=def forwarding=false return_variable=#16 @20
                      body
                        scope @20
                          variables
                            variable_definition name=self type=Object
                            variable_definition #16 type=never
                          body
                            raise_exception forwarding=false exception_class=Bar callee=#8 @20
                              arguments
                                argument @20
                                  value
                                    constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @20
                    write @21
                      target
                        local_variable_target variable=#1 @21
                      value
                        true @21
                    begin @22
                      statements
                        if @23
                          predicate
                            local_variable_read variable=#1 type=Bool @23
                          statements reachable=true
                            call name=f safe_navigation=false forwarding=false attribute_write=false callee=#11 @24
                          subsequent reachable=true
                            if @25
                              predicate
                                local_variable_read variable=#1 type=Bool @25
                              statements reachable=true
                                call name=g safe_navigation=false forwarding=false attribute_write=false callee=#13 @26
                              subsequent reachable=true
                                call name=h safe_navigation=false forwarding=false attribute_write=false callee=#15 @28
                      rescue_clauses
                        rescue variable=#17 exception_class=ArgumentError @30
                          exceptions
                            constant_read name=ArgumentError qualified=false type=#<Class:ArgumentError> owners=[:Object] @30
                          variables
                            variable_definition #17 name=e type=ArgumentError
                          statements reachable=true
                            local_variable_read variable=#17 type=ArgumentError @31
                            nil @31
                        rescue variable=#18 exception_class=TypeError @32
                          exceptions
                            constant_read name=StandardError qualified=false type=#<Class:StandardError> owners=[:Object] @32
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @32
                          variables
                            variable_definition #18 name=e type=TypeError
                          statements reachable=true
                            local_variable_read variable=#18 type=TypeError @33
                            nil @33
                        rescue variable=#19 exception_class=Bar @32
                          exceptions
                            constant_read name=StandardError qualified=false type=#<Class:StandardError> owners=[:Object] @32
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @32
                          variables
                            variable_definition #19 name=e type=Bar
                          statements reachable=true
                            local_variable_read variable=#19 type=Bar @33
                            nil @33
                        rescue @34
                          exceptions
                            constant_read name=Foo qualified=false type=#<Class:Foo> owners=[:Object] @34
                          statements reachable=false
                            integer value=2 @35
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with exceptions from a yielded block, a called Proc, super, Class#new and the initialize of a raise" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Class
          def new(...)
            Primitive.new_instance(...)
          end
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class E1 < StandardError
        end
        class E2 < StandardError
        end
        class E3 < StandardError
        end
        class E4 < StandardError
        end
        class E5 < StandardError
          def initialize = Primitive.raise_exception(E1)
        end
        class Base
          def m = Primitive.raise_exception(E3)
        end
        class Sub < Base
          def m = super
        end
        class Maker
          def initialize = Primitive.raise_exception(E4)
        end
        def each_one = yield
        def keep(&block) = block
        c = true
        begin
          if c
            each_one { Primitive.raise_exception(E1) }
          elsif c
            keep { Primitive.raise_exception(E2) }.call
          elsif c
            Sub.new.m
          elsif c
            Maker.new
          else
            Primitive.raise_exception(E5)
          end
        rescue E1 => e
          e; nil
        rescue E2 => e
          e; nil
        rescue E3 => e
          e; nil
        rescue E4 => e
          e; nil
        rescue E5 => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                          body
                            method_definition #2 name=initialize kind=def forwarding=false return_variable=#3 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=E1
                                    variable_definition #3 type=nil
                            method_definition #4 name=initialize kind=def forwarding=false return_variable=#5 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=E2
                                    variable_definition #5 type=nil
                            method_definition #6 name=initialize kind=def forwarding=false return_variable=#7 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Sub
                                    variable_definition #7 type=nil
                            method_definition #8 name=initialize kind=def forwarding=false return_variable=#9 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=E3
                                    variable_definition #9 type=nil
                            method_definition #10 name=initialize kind=def forwarding=false return_variable=#11 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=E4
                                    variable_definition #11 type=nil
                    class @4
                      constant_path
                        constant_read name=Object qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Object>
                    class @6
                      constant_path
                        constant_read name=Class qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Class>
                          body
                            method_definition #12 name=new kind=def forwarding=true return_variable=#13 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:Sub>
                                    variable_definition #13 type=Sub
                                  body
                                    new_instance forwarding=true callee=#6 @8
                            method_definition #14 name=new kind=def forwarding=true return_variable=#15 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:Maker>
                                    variable_definition #15 type=Maker
                                  body
                                    new_instance forwarding=true callee=#25 @8
                    class @11
                      constant_path
                        constant_read name=Proc qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #16 name=call kind=def forwarding=true return_variable=#17 @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=Proc[() -> never]
                                    variable_definition #17 type=never
                                  body
                                    proc_call forwarding=true callees=[#35] @12
                    class @14
                      constant_path
                        constant_read name=Exception qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @16
                      constant_path
                        constant_read name=StandardError qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @18
                      constant_path
                        constant_read name=E1 qualified=false @18
                      body
                        scope @18
                          variables
                            variable_definition name=self type=#<Class:E1>
                    class @20
                      constant_path
                        constant_read name=E2 qualified=false @20
                      body
                        scope @20
                          variables
                            variable_definition name=self type=#<Class:E2>
                    class @22
                      constant_path
                        constant_read name=E3 qualified=false @22
                      body
                        scope @22
                          variables
                            variable_definition name=self type=#<Class:E3>
                    class @24
                      constant_path
                        constant_read name=E4 qualified=false @24
                      body
                        scope @24
                          variables
                            variable_definition name=self type=#<Class:E4>
                    class @26
                      constant_path
                        constant_read name=E5 qualified=false @26
                      body
                        scope @26
                          variables
                            variable_definition name=self type=#<Class:E5>
                          body
                            method_definition #18 name=initialize kind=def forwarding=false return_variable=#19 @27
                              body
                                scope @27
                                  variables
                                    variable_definition name=self type=E5
                                    variable_definition #19 type=never
                                  body
                                    raise_exception forwarding=false exception_class=E1 callee=#2 @27
                                      arguments
                                        argument @27
                                          value
                                            constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @27
                    class @29
                      constant_path
                        constant_read name=Base qualified=false @29
                      body
                        scope @29
                          variables
                            variable_definition name=self type=#<Class:Base>
                          body
                            method_definition #20 name=m kind=def forwarding=false return_variable=#21 @30
                              body
                                scope @30
                                  variables
                                    variable_definition name=self type=Sub
                                    variable_definition #21 type=never
                                  body
                                    raise_exception forwarding=false exception_class=E3 callee=#8 @30
                                      arguments
                                        argument @30
                                          value
                                            constant_read name=E3 qualified=false type=#<Class:E3> owners=[:Object] @30
                    class @32
                      constant_path
                        constant_read name=Sub qualified=false @32
                      body
                        scope @32
                          variables
                            variable_definition name=self type=#<Class:Sub>
                          body
                            method_definition #22 name=m kind=def forwarding=false return_variable=#23 @33
                              block_parameter
                                parameter variable=#24
                              body
                                scope @33
                                  variables
                                    variable_definition name=self type=Sub
                                    variable_definition #23 type=never
                                    variable_definition #24 type=nil
                                  body
                                    super forwarding=false callee=#20 @33
                    class @35
                      constant_path
                        constant_read name=Maker qualified=false @35
                      body
                        scope @35
                          variables
                            variable_definition name=self type=#<Class:Maker>
                          body
                            method_definition #25 name=initialize kind=def forwarding=false return_variable=#26 @36
                              body
                                scope @36
                                  variables
                                    variable_definition name=self type=Maker
                                    variable_definition #26 type=never
                                  body
                                    raise_exception forwarding=false exception_class=E4 callee=#10 @36
                                      arguments
                                        argument @36
                                          value
                                            constant_read name=E4 qualified=false type=#<Class:E4> owners=[:Object] @36
                    method_definition #27 name=each_one kind=def forwarding=false return_variable=#28 @38
                      block_parameter
                        parameter variable=#29
                      body
                        scope @38
                          variables
                            variable_definition name=self type=Object
                            variable_definition #28 type=never
                            variable_definition #29 type=Proc[() -> never]
                          body
                            yield block_parameter=#29 callees=[#33] @38
                    method_definition #30 name=keep kind=def forwarding=false return_variable=#32 @39
                      block_parameter
                        parameter variable=#31 @39
                      body
                        scope @39
                          variables
                            variable_definition name=self type=Object
                            variable_definition #31 name=block type=Proc[() -> never]
                            variable_definition #32 type=Proc[() -> never]
                          body
                            local_variable_read variable=#31 type=Proc[() -> never] @39
                    write @40
                      target
                        local_variable_target variable=#1 @40
                      value
                        true @40
                    begin @41
                      statements
                        if @42
                          predicate
                            local_variable_read variable=#1 type=Bool @42
                          statements reachable=true
                            call name=each_one safe_navigation=false forwarding=false attribute_write=false callee=#27 @43
                              block
                                block #33 trailing_comma=false return_variable=#34 @43
                                  body
                                    scope @43
                                      variables
                                        variable_definition #34 type=never
                                      body
                                        raise_exception forwarding=false exception_class=E1 callee=#2 @43
                                          arguments
                                            argument @43
                                              value
                                                constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @43
                          subsequent reachable=true
                            if @44
                              predicate
                                local_variable_read variable=#1 type=Bool @44
                              statements reachable=true
                                call name=call safe_navigation=false forwarding=false attribute_write=false callee=#16 @45
                                  receiver
                                    call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#30 @45
                                      block
                                        block #35 trailing_comma=false return_variable=#36 @45
                                          body
                                            scope @45
                                              variables
                                                variable_definition #36 type=never
                                              body
                                                raise_exception forwarding=false exception_class=E2 callee=#4 @45
                                                  arguments
                                                    argument @45
                                                      value
                                                        constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @45
                              subsequent reachable=true
                                if @46
                                  predicate
                                    local_variable_read variable=#1 type=Bool @46
                                  statements reachable=true
                                    call name=m safe_navigation=false forwarding=false attribute_write=false callee=#22 @47
                                      receiver
                                        call name=new safe_navigation=false forwarding=false attribute_write=false callee=#12 @47
                                          receiver
                                            constant_read name=Sub qualified=false type=#<Class:Sub> owners=[:Object] @47
                                  subsequent reachable=true
                                    if @48
                                      predicate
                                        local_variable_read variable=#1 type=Bool @48
                                      statements reachable=true
                                        call name=new safe_navigation=false forwarding=false attribute_write=false callee=#14 @49
                                          receiver
                                            constant_read name=Maker qualified=false type=#<Class:Maker> owners=[:Object] @49
                                      subsequent reachable=true
                                        raise_exception forwarding=false exception_class=E5 callee=#18 @51
                                          arguments
                                            argument @51
                                              value
                                                constant_read name=E5 qualified=false type=#<Class:E5> owners=[:Object] @51
                      rescue_clauses
                        rescue variable=#37 exception_class=E1 @53
                          exceptions
                            constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @53
                          variables
                            variable_definition #37 name=e type=E1
                          statements reachable=true
                            local_variable_read variable=#37 type=E1 @54
                            nil @54
                        rescue variable=#38 exception_class=E2 @55
                          exceptions
                            constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @55
                          variables
                            variable_definition #38 name=e type=E2
                          statements reachable=true
                            local_variable_read variable=#38 type=E2 @56
                            nil @56
                        rescue variable=#39 exception_class=E3 @57
                          exceptions
                            constant_read name=E3 qualified=false type=#<Class:E3> owners=[:Object] @57
                          variables
                            variable_definition #39 name=e type=E3
                          statements reachable=true
                            local_variable_read variable=#39 type=E3 @58
                            nil @58
                        rescue variable=#40 exception_class=E4 @59
                          exceptions
                            constant_read name=E4 qualified=false type=#<Class:E4> owners=[:Object] @59
                          variables
                            variable_definition #40 name=e type=E4
                          statements reachable=true
                            local_variable_read variable=#40 type=E4 @60
                            nil @60
                        rescue variable=#41 exception_class=E5 @61
                          exceptions
                            constant_read name=E5 qualified=false type=#<Class:E5> owners=[:Object] @61
                          variables
                            variable_definition #41 name=e type=E5
                          statements reachable=true
                            local_variable_read variable=#41 type=E5 @62
                            nil @62
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with raises without arguments inside and outside rescue clauses and in a method a rescue clause calls" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        class RuntimeError < StandardError
        end
        class E1 < StandardError
        end
        def f = Primitive.raise_exception(E1)
        def again = Primitive.raise_exception
        def guarded
          begin
            Primitive.raise_exception
          rescue E1 => e
            e
          end
        end
        c = true
        begin
          begin
            f
          rescue E1
            if c
              Primitive.raise_exception
            else
              again
            end
          end
        rescue E1 => e
          e; nil
        rescue RuntimeError => e
          e; nil
        end
        begin
          Primitive.raise_exception
        rescue RuntimeError => e
          e; nil
        end
        begin
          guarded
        rescue RuntimeError => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                          body
                            method_definition #2 name=initialize kind=def forwarding=false return_variable=#3 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=E1
                                    variable_definition #3 type=nil
                    class @4
                      constant_path
                        constant_read name=Object qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Object>
                    class @6
                      constant_path
                        constant_read name=Exception qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @8
                      constant_path
                        constant_read name=StandardError qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @10
                      constant_path
                        constant_read name=RuntimeError qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:RuntimeError>
                    class @12
                      constant_path
                        constant_read name=E1 qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:E1>
                    method_definition #4 name=f kind=def forwarding=false return_variable=#5 @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=Object
                            variable_definition #5 type=never
                          body
                            raise_exception forwarding=false exception_class=E1 callee=#2 @14
                              arguments
                                argument @14
                                  value
                                    constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @14
                    method_definition #6 name=again kind=def forwarding=false return_variable=#7 @15
                      body
                        scope @15
                          variables
                            variable_definition name=self type=Object
                            variable_definition #7 type=never
                          body
                            raise_exception forwarding=false @15
                    method_definition #8 name=guarded kind=def forwarding=false return_variable=#9 @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=Object
                            variable_definition #9 type=E1
                          body
                            begin @17
                              statements
                                raise_exception forwarding=false @18
                              rescue_clauses
                                rescue variable=#10 exception_class=E1 @19
                                  exceptions
                                    constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @19
                                  variables
                                    variable_definition #10 name=e type=E1
                                  statements reachable=true
                                    local_variable_read variable=#10 type=E1 @20
                    write @23
                      target
                        local_variable_target variable=#1 @23
                      value
                        true @23
                    begin @24
                      statements
                        begin @25
                          statements
                            call name=f safe_navigation=false forwarding=false attribute_write=false callee=#4 @26
                          rescue_clauses
                            rescue exception_class=E1 @27
                              exceptions
                                constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @27
                              statements reachable=true
                                if @28
                                  predicate
                                    local_variable_read variable=#1 type=Bool @28
                                  statements reachable=true
                                    raise_exception forwarding=false @29
                                  subsequent reachable=true
                                    call name=again safe_navigation=false forwarding=false attribute_write=false callee=#6 @31
                      rescue_clauses
                        rescue variable=#11 exception_class=E1 @34
                          exceptions
                            constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @34
                          variables
                            variable_definition #11 name=e type=E1
                          statements reachable=true
                            local_variable_read variable=#11 type=E1 @35
                            nil @35
                        rescue variable=#12 @36
                          exceptions
                            constant_read name=RuntimeError qualified=false type=#<Class:RuntimeError> owners=[:Object] @36
                          variables
                            variable_definition #12 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#12 type=nil @37
                            nil @37
                    begin @39
                      statements
                        raise_exception forwarding=false @40
                      rescue_clauses
                        rescue variable=#13 exception_class=RuntimeError @41
                          exceptions
                            constant_read name=RuntimeError qualified=false type=#<Class:RuntimeError> owners=[:Object] @41
                          variables
                            variable_definition #13 name=e type=RuntimeError
                          statements reachable=true
                            local_variable_read variable=#13 type=RuntimeError @42
                            nil @42
                    begin @44
                      statements
                        call name=guarded safe_navigation=false forwarding=false attribute_write=false callee=#8 @45
                      rescue_clauses
                        rescue variable=#14 exception_class=RuntimeError @46
                          exceptions
                            constant_read name=RuntimeError qualified=false type=#<Class:RuntimeError> owners=[:Object] @46
                          variables
                            variable_definition #14 name=e type=RuntimeError
                          statements reachable=true
                            local_variable_read variable=#14 type=RuntimeError @47
                            nil @47
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with begins whose else and rescue clauses give their types and the variables at the raise" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        class E1 < StandardError
        end
        def f = Primitive.raise_exception(E1)
        c = true
        x = nil
        r = begin
          y = 1
          if c
            f
          end
          x = 2
          "body"
        rescue E1
          x
          y
        else
          x
        end
        x
        s = begin
          f
        rescue E1
          1
        else
          2.5
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                    variable_definition #2 name=x type=Int32?
                    variable_definition #3 name=r type=Int32
                    variable_definition #4 name=y type=Int32
                    variable_definition #5 name=s type=Int32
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
                    class @5
                      constant_path
                        constant_read name=Exception qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @7
                      constant_path
                        constant_read name=StandardError qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @9
                      constant_path
                        constant_read name=E1 qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:E1>
                    method_definition #6 name=f kind=def forwarding=false return_variable=#7 @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=Object
                            variable_definition #7 type=never
                          body
                            raise_exception forwarding=false exception_class=E1 @11
                              arguments
                                argument @11
                                  value
                                    constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @11
                    write @12
                      target
                        local_variable_target variable=#1 @12
                      value
                        true @12
                    write @13
                      target
                        local_variable_target variable=#2 @13
                      value
                        nil @13
                    write @14
                      target
                        local_variable_target variable=#3 @14
                      value
                        begin @14
                          statements
                            write @15
                              target
                                local_variable_target variable=#4 @15
                              value
                                integer value=1 @15
                            if @16
                              predicate
                                local_variable_read variable=#1 type=Bool @16
                              statements reachable=true
                                call name=f safe_navigation=false forwarding=false attribute_write=false callee=#6 @17
                            write @19
                              target
                                local_variable_target variable=#2 @19
                              value
                                integer value=2 @19
                            string value="body" @20
                          rescue_clauses
                            rescue exception_class=E1 @21
                              exceptions
                                constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @21
                              statements reachable=true
                                local_variable_read variable=#2 type=nil @22
                                local_variable_read variable=#4 type=Int32 @23
                          else_clause reachable=true
                            local_variable_read variable=#2 type=Int32 @25
                    local_variable_read variable=#2 type=Int32? @27
                    write @28
                      target
                        local_variable_target variable=#5 @28
                      value
                        begin @28
                          statements
                            call name=f safe_navigation=false forwarding=false attribute_write=false callee=#6 @29
                          rescue_clauses
                            rescue exception_class=E1 @30
                              exceptions
                                constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @30
                              statements reachable=true
                                integer value=1 @31
                          else_clause reachable=false
                            float value="2.5" @33
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with exceptions from a statement after one that never ends and from a branch that is not reached" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        class E1 < StandardError
        end
        class E2 < StandardError
        end
        def f = Primitive.raise_exception(E1)
        def g = Primitive.raise_exception(E2)
        begin
          f
          g
        rescue E1 => e
          e; nil
        rescue E2 => e
          e; nil
        end
        begin
          if false
            g
          end
        rescue E2 => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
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
                    class @5
                      constant_path
                        constant_read name=Exception qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @7
                      constant_path
                        constant_read name=StandardError qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @9
                      constant_path
                        constant_read name=E1 qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:E1>
                    class @11
                      constant_path
                        constant_read name=E2 qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:E2>
                    method_definition #1 name=f kind=def forwarding=false return_variable=#2 @13
                      body
                        scope @13
                          variables
                            variable_definition name=self type=Object
                            variable_definition #2 type=never
                          body
                            raise_exception forwarding=false exception_class=E1 @13
                              arguments
                                argument @13
                                  value
                                    constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @13
                    method_definition #3 name=g kind=def forwarding=false return_variable=#4 @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=Object
                            variable_definition #4 type=never
                          body
                            raise_exception forwarding=false exception_class=E2 @14
                              arguments
                                argument @14
                                  value
                                    constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @14
                    begin @15
                      statements
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#1 @16
                        call name=g safe_navigation=false forwarding=false attribute_write=false callee=#3 @17
                      rescue_clauses
                        rescue variable=#5 exception_class=E1 @18
                          exceptions
                            constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @18
                          variables
                            variable_definition #5 name=e type=E1
                          statements reachable=true
                            local_variable_read variable=#5 type=E1 @19
                            nil @19
                        rescue variable=#6 @20
                          exceptions
                            constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @20
                          variables
                            variable_definition #6 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#6 type=nil @21
                            nil @21
                    begin @23
                      statements
                        if @24
                          predicate
                            false @24
                          statements reachable=false
                            call name=g safe_navigation=false forwarding=false attribute_write=false callee=#3 @25
                      rescue_clauses
                        rescue variable=#7 @27
                          exceptions
                            constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @27
                          variables
                            variable_definition #7 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#7 type=nil @28
                            nil @28
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with rescue clauses that the exceptions of an earlier round reached and a later round does not" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        class E1 < StandardError
        end
        class E2 < StandardError
        end
        class E3 < StandardError
        end
        def f(c)
          begin
            Primitive.raise_exception(E3) if c
            f(c)
            Primitive.raise_exception(E2)
          rescue E2, E3 => e
            e; nil
          end
          Primitive.raise_exception(E1)
        end
        f(true)
        begin
          f(true)
          Primitive.raise_exception(E2)
        rescue E2 => e
          e; nil
        end
        def g(c)
          begin
            g(c)
            Primitive.raise_exception(E2)
          rescue E2 => e
            e; nil
          end
          Primitive.raise_exception(E1)
        end
        g(true)
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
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
                    class @5
                      constant_path
                        constant_read name=Exception qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @7
                      constant_path
                        constant_read name=StandardError qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @9
                      constant_path
                        constant_read name=E1 qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:E1>
                    class @11
                      constant_path
                        constant_read name=E2 qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:E2>
                    class @13
                      constant_path
                        constant_read name=E3 qualified=false @13
                      body
                        scope @13
                          variables
                            variable_definition name=self type=#<Class:E3>
                    method_definition #1 name=f kind=def forwarding=false return_variable=#3 @15
                      positional_parameters
                        parameter variable=#2 @15
                      body
                        scope @15
                          variables
                            variable_definition name=self type=Object
                            variable_definition #2 name=c type=Bool
                            variable_definition #3 type=never
                          body
                            begin @16
                              statements
                                if @17
                                  predicate
                                    local_variable_read variable=#2 type=Bool @17
                                  statements reachable=true
                                    raise_exception forwarding=false exception_class=E3 @17
                                      arguments
                                        argument @17
                                          value
                                            constant_read name=E3 qualified=false type=#<Class:E3> owners=[:Object] @17
                                call name=f safe_navigation=false forwarding=false attribute_write=false callee=#1 @18
                                  arguments
                                    argument parameter=#2 @18
                                      value
                                        local_variable_read variable=#2 type=Bool @18
                                raise_exception forwarding=false exception_class=E2 @19
                                  arguments
                                    argument @19
                                      value
                                        constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @19
                              rescue_clauses
                                rescue variable=#4 exception_class=E3 @20
                                  exceptions
                                    constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @20
                                    constant_read name=E3 qualified=false type=#<Class:E3> owners=[:Object] @20
                                  variables
                                    variable_definition #4 name=e type=E3
                                  statements reachable=true
                                    local_variable_read variable=#4 type=E3 @21
                                    nil @21
                            raise_exception forwarding=false exception_class=E1 @23
                              arguments
                                argument @23
                                  value
                                    constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @23
                    call name=f safe_navigation=false forwarding=false attribute_write=false callee=#1 @25
                      arguments
                        argument parameter=#2 @25
                          value
                            true @25
                    begin @26
                      statements
                        call name=f safe_navigation=false forwarding=false attribute_write=false callee=#1 @27
                          arguments
                            argument parameter=#2 @27
                              value
                                true @27
                        raise_exception forwarding=false exception_class=E2 @28
                          arguments
                            argument @28
                              value
                                constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @28
                      rescue_clauses
                        rescue variable=#5 @29
                          exceptions
                            constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @29
                          variables
                            variable_definition #5 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#5 type=nil @30
                            nil @30
                    method_definition #6 name=g kind=def forwarding=false return_variable=#8 @32
                      positional_parameters
                        parameter variable=#7 @32
                      body
                        scope @32
                          variables
                            variable_definition name=self type=Object
                            variable_definition #7 name=c type=Bool
                            variable_definition #8 type=never
                          body
                            begin @33
                              statements
                                call name=g safe_navigation=false forwarding=false attribute_write=false callee=#6 @34
                                  arguments
                                    argument parameter=#7 @34
                                      value
                                        local_variable_read variable=#7 type=Bool @34
                                raise_exception forwarding=false exception_class=E2 @35
                                  arguments
                                    argument @35
                                      value
                                        constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @35
                              rescue_clauses
                                rescue variable=#9 @36
                                  exceptions
                                    constant_read name=E2 qualified=false type=#<Class:E2> owners=[:Object] @36
                                  variables
                                    variable_definition #9 name=e type=E2?
                                  statements reachable=false
                                    local_variable_read variable=#9 type=nil @37
                                    nil @37
                            raise_exception forwarding=false exception_class=E1 @39
                              arguments
                                argument @39
                                  value
                                    constant_read name=E1 qualified=false type=#<Class:E1> owners=[:Object] @39
                    call name=g safe_navigation=false forwarding=false attribute_write=false callee=#6 @41
                      arguments
                        argument parameter=#7 @41
                          value
                            true @41
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with native rows that declare the exceptions they raise, one of them chosen for a nil argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Integer
          Primitive.native_def :read, function: :read_int, returns: Int, parameters: { self: Int, size: Int }, raises: [ReadError]
          Primitive.native_def :read, function: :read_nil, returns: Int, parameters: { self: Int, size: nil }, raises: [Io::TimeoutError]
          Primitive.native_def :peek, function: :peek, returns: Int, parameters: { self: Int }
        end
        class Exception
        end
        class StandardError < Exception
        end
        class ReadError < StandardError
        end
        module Io
          class TimeoutError < StandardError
          end
        end
        c = true
        x = c ? 2 : nil
        begin
          1.peek
          1.read(x)
        rescue => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                    variable_definition #2 name=x type=Int32?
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
                    class @5
                      constant_path
                        constant_read name=Integer qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #3 name=read kind=native_def function=read_int forwarding=false return_variable=#5 @6
                              positional_parameters
                                parameter variable=#4 @6
                              raises
                                constant_read name=ReadError qualified=false type=#<Class:ReadError> owners=[:Object] @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #4 name=size type=Int32
                                    variable_definition #5 type=Int32
                            method_definition #6 name=read kind=native_def function=read_nil forwarding=false return_variable=#8 @7
                              positional_parameters
                                parameter variable=#7 @7
                              raises
                                constant_read name=TimeoutError qualified=true type=#<Class:Io::TimeoutError> owners=[:Io] @7
                                  receiver
                                    constant_read name=Io qualified=false type=#<Class:Io> owners=[:Object] @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #7 name=size type=nil
                                    variable_definition #8 type=Int32
                            method_definition #9 name=peek kind=native_def function=peek forwarding=false return_variable=#10 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #10 type=Int32
                    class @10
                      constant_path
                        constant_read name=Exception qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @12
                      constant_path
                        constant_read name=StandardError qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @14
                      constant_path
                        constant_read name=ReadError qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=#<Class:ReadError>
                    module @16
                      constant_path
                        constant_read name=Io qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=#<Class:Io>
                          body
                            class @17
                              constant_path
                                constant_read name=TimeoutError qualified=false @17
                              body
                                scope @17
                                  variables
                                    variable_definition name=self type=#<Class:Io::TimeoutError>
                    write @20
                      target
                        local_variable_target variable=#1 @20
                      value
                        true @20
                    write @21
                      target
                        local_variable_target variable=#2 @21
                      value
                        if @21
                          predicate
                            local_variable_read variable=#1 type=Bool @21
                          statements reachable=true
                            integer value=2 @21
                          subsequent reachable=true
                            nil @21
                    begin @22
                      statements
                        call name=peek safe_navigation=false forwarding=false attribute_write=false callee=#9 @23
                          receiver
                            integer value=1 @23
                        call name=read safe_navigation=false forwarding=false attribute_write=false callee=#3 @24
                          receiver
                            integer value=1 @24
                          arguments
                            argument parameter=#4 @24
                              value
                                local_variable_read variable=#2 type=Int32? @24
                          nil_argument_paths
                            nil_argument_path nil_arguments=[0] callee=#6 @24
                      rescue_clauses
                        rescue variable=#11 exception_class=ReadError @25
                          variables
                            variable_definition #11 name=e type=ReadError
                          statements reachable=true
                            local_variable_read variable=#11 type=ReadError @26
                            nil @26
                        rescue variable=#12 exception_class=Io::TimeoutError @25
                          variables
                            variable_definition #12 name=e type=Io::TimeoutError
                          statements reachable=true
                            local_variable_read variable=#12 type=Io::TimeoutError @26
                            nil @26
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with calls whose receiver paths fail for a nil, a missing row or the arguments" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class NilClass
          def to_s = nil
          def add(other) = other
        end
        class Integer
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
          def bar = 1
          def to_s(base) = base
          def bad = 2
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NameError < StandardError
        end
        class NoMethodError < NameError
        end
        class ArgumentError < StandardError
        end
        class TypeError < StandardError
        end
        c = true
        y = c ? 1 : nil
        begin
          y.bar
          y.to_s(2)
          y.add(1.5)
        rescue => e
          e; nil
        end
        begin
          y&.bad(1)
        rescue => e
          e; nil
        end
        begin
          1.zap
          y.zap
        rescue => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                    variable_definition #2 name=y type=Int32?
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
                    class @5
                      constant_path
                        constant_read name=NilClass qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:NilClass>
                          body
                            method_definition #3 name=to_s kind=def forwarding=false return_variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self
                                    variable_definition #4
                                  body
                                    nil @6
                            method_definition #5 name=add kind=def forwarding=false return_variable=#7 @7
                              positional_parameters
                                parameter variable=#6 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=nil
                                    variable_definition #6 name=other type=Float
                                    variable_definition #7 type=Float
                                  body
                                    local_variable_read variable=#6 type=Float @7
                    class @9
                      constant_path
                        constant_read name=Integer qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition name=add kind=native_def function=add forwarding=false return_variable=#9 @10
                              positional_parameters
                                parameter variable=#8 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #8 name=other type=Int32
                                    variable_definition #9 type=Int32
                            method_definition #10 name=bar kind=def forwarding=false return_variable=#11 @11
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #11 type=Int32
                                  body
                                    integer value=1 @11
                            method_definition #12 name=to_s kind=def forwarding=false return_variable=#14 @12
                              positional_parameters
                                parameter variable=#13 @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #13 name=base type=Int32
                                    variable_definition #14 type=Int32
                                  body
                                    local_variable_read variable=#13 type=Int32 @12
                            method_definition #15 name=bad kind=def forwarding=false return_variable=#16 @13
                              body
                                scope @13
                                  variables
                                    variable_definition name=self
                                    variable_definition #16
                                  body
                                    integer value=2 @13
                    class @15
                      constant_path
                        constant_read name=Exception qualified=false @15
                      body
                        scope @15
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @17
                      constant_path
                        constant_read name=StandardError qualified=false @17
                      body
                        scope @17
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @19
                      constant_path
                        constant_read name=NameError qualified=false @19
                      body
                        scope @19
                          variables
                            variable_definition name=self type=#<Class:NameError>
                    class @21
                      constant_path
                        constant_read name=NoMethodError qualified=false @21
                      body
                        scope @21
                          variables
                            variable_definition name=self type=#<Class:NoMethodError>
                    class @23
                      constant_path
                        constant_read name=ArgumentError qualified=false @23
                      body
                        scope @23
                          variables
                            variable_definition name=self type=#<Class:ArgumentError>
                    class @25
                      constant_path
                        constant_read name=TypeError qualified=false @25
                      body
                        scope @25
                          variables
                            variable_definition name=self type=#<Class:TypeError>
                    write @27
                      target
                        local_variable_target variable=#1 @27
                      value
                        true @27
                    write @28
                      target
                        local_variable_target variable=#2 @28
                      value
                        if @28
                          predicate
                            local_variable_read variable=#1 type=Bool @28
                          statements reachable=true
                            integer value=1 @28
                          subsequent reachable=true
                            nil @28
                    begin @29
                      statements
                        call name=bar safe_navigation=false forwarding=false attribute_write=false callee=#10 @30
                          receiver
                            local_variable_read variable=#2 type=Int32? @30
                        call name=to_s safe_navigation=false forwarding=false attribute_write=false callee=#12 nil_callee=#3 @31
                          receiver
                            local_variable_read variable=#2 type=Int32? @31
                          arguments
                            argument parameter=#13 @31
                              value
                                integer value=2 @31
                        call name=add safe_navigation=false forwarding=false attribute_write=false nil_callee=#5 @32
                          receiver
                            local_variable_read variable=#2 type=Int32? @32
                          arguments
                            argument @32
                              value
                                float value="1.5" @32
                      rescue_clauses
                        rescue variable=#17 exception_class=NoMethodError @33
                          variables
                            variable_definition #17 name=e type=NoMethodError
                          statements reachable=true
                            local_variable_read variable=#17 type=NoMethodError @34
                            nil @34
                        rescue variable=#18 exception_class=ArgumentError @33
                          variables
                            variable_definition #18 name=e type=ArgumentError
                          statements reachable=true
                            local_variable_read variable=#18 type=ArgumentError @34
                            nil @34
                        rescue variable=#19 exception_class=TypeError @33
                          variables
                            variable_definition #19 name=e type=TypeError
                          statements reachable=true
                            local_variable_read variable=#19 type=TypeError @34
                            nil @34
                    begin @36
                      statements
                        call name=bad safe_navigation=true forwarding=false attribute_write=false callee=#15 @37
                          receiver
                            local_variable_read variable=#2 type=Int32? @37
                          arguments reachable=true
                            argument @37
                              value
                                integer value=1 @37
                      rescue_clauses
                        rescue variable=#20 exception_class=ArgumentError @38
                          variables
                            variable_definition #20 name=e type=ArgumentError
                          statements reachable=true
                            local_variable_read variable=#20 type=ArgumentError @39
                            nil @39
                    begin @41
                      statements
                        call name=zap safe_navigation=false forwarding=false attribute_write=false @42
                          receiver
                            integer value=1 @42
                        call name=zap safe_navigation=false forwarding=false attribute_write=false @43
                          receiver
                            local_variable_read variable=#2 type=Int32? @43
                      rescue_clauses
                        rescue variable=#21 @44
                          variables
                            variable_definition #21 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#21 type=nil @45
                            nil @45
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a native row that a call and a super choose for a value but not for a nil argument" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        module Adder
          Primitive.native_def :add, function: :add, returns: Int, parameters: { self: Int, other: Int }
        end
        class Integer
          include Adder
          Primitive.native_def :plus, function: :plus, returns: Int, parameters: { self: Int, other: Int }
          def add(other) = super(other)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class TypeError < StandardError
        end
        c = true
        y = c ? 1 : nil
        begin
          1.plus(y)
        rescue => e
          e; nil
        end
        begin
          1.add(y)
        rescue => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                    variable_definition #2 name=y type=Int32?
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
                    module @5
                      constant_path
                        constant_read name=Adder qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Adder>
                          body
                            method_definition #3 name=add kind=native_def function=add forwarding=false return_variable=#5 @6
                              positional_parameters
                                parameter variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #4 name=other type=Int32
                                    variable_definition #5 type=Int32
                    class @8
                      constant_path
                        constant_read name=Integer qualified=false @8
                      body
                        scope @8
                          variables
                            variable_definition name=self type=#<Class:Integer>
                          body
                            method_definition #6 name=plus kind=native_def function=plus forwarding=false return_variable=#8 @10
                              positional_parameters
                                parameter variable=#7 @10
                              body
                                scope @10
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #7 name=other type=Int32
                                    variable_definition #8 type=Int32
                            method_definition #9 name=add kind=def forwarding=false return_variable=#11 @11
                              positional_parameters
                                parameter variable=#10 @11
                              block_parameter
                                parameter variable=#12
                              body
                                scope @11
                                  variables
                                    variable_definition name=self type=Int32
                                    variable_definition #10 name=other type=Int32?
                                    variable_definition #11 type=Int32
                                    variable_definition #12 type=nil
                                  body
                                    super forwarding=false callee=#3 @11
                                      arguments
                                        argument parameter=#4 @11
                                          value
                                            local_variable_read variable=#10 type=Int32? @11
                                      nil_argument_paths
                                        nil_argument_path nil_arguments=[0] @11
                    class @13
                      constant_path
                        constant_read name=Exception qualified=false @13
                      body
                        scope @13
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @15
                      constant_path
                        constant_read name=StandardError qualified=false @15
                      body
                        scope @15
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @17
                      constant_path
                        constant_read name=TypeError qualified=false @17
                      body
                        scope @17
                          variables
                            variable_definition name=self type=#<Class:TypeError>
                    write @19
                      target
                        local_variable_target variable=#1 @19
                      value
                        true @19
                    write @20
                      target
                        local_variable_target variable=#2 @20
                      value
                        if @20
                          predicate
                            local_variable_read variable=#1 type=Bool @20
                          statements reachable=true
                            integer value=1 @20
                          subsequent reachable=true
                            nil @20
                    begin @21
                      statements
                        call name=plus safe_navigation=false forwarding=false attribute_write=false callee=#6 @22
                          receiver
                            integer value=1 @22
                          arguments
                            argument parameter=#7 @22
                              value
                                local_variable_read variable=#2 type=Int32? @22
                          nil_argument_paths
                            nil_argument_path nil_arguments=[0] @22
                      rescue_clauses
                        rescue variable=#13 exception_class=TypeError @23
                          variables
                            variable_definition #13 name=e type=TypeError
                          statements reachable=true
                            local_variable_read variable=#13 type=TypeError @24
                            nil @24
                    begin @26
                      statements
                        call name=add safe_navigation=false forwarding=false attribute_write=false callee=#9 @27
                          receiver
                            integer value=1 @27
                          arguments
                            argument parameter=#10 @27
                              value
                                local_variable_read variable=#2 type=Int32? @27
                      rescue_clauses
                        rescue variable=#14 exception_class=TypeError @28
                          variables
                            variable_definition #14 name=e type=TypeError
                          statements reachable=true
                            local_variable_read variable=#14 type=TypeError @29
                            nil @29
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with interpolations whose to_s raises, is missing on the value or is missing on every way" do
      let(:source) { <<~'RUBY' }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class NilClass
          def to_s = Primitive.raise_exception(Bar)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class Bar < StandardError
        end
        class NameError < StandardError
        end
        class NoMethodError < NameError
        end
        c = true
        y = c ? 1 : nil
        begin
          "#{y}"
        rescue => e
          e; nil
        end
        begin
          "#{2}"
        rescue => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                    variable_definition #2 name=y type=Int32?
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                          body
                            method_definition #3 name=initialize kind=def forwarding=false return_variable=#4 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Bar
                                    variable_definition #4 type=nil
                    class @4
                      constant_path
                        constant_read name=Object qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Object>
                    class @6
                      constant_path
                        constant_read name=NilClass qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:NilClass>
                          body
                            method_definition #5 name=to_s kind=def forwarding=false return_variable=#6 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=nil
                                    variable_definition #6 type=never
                                  body
                                    raise_exception forwarding=false exception_class=Bar callee=#3 @7
                                      arguments
                                        argument @7
                                          value
                                            constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @7
                    class @9
                      constant_path
                        constant_read name=Exception qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @11
                      constant_path
                        constant_read name=StandardError qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @13
                      constant_path
                        constant_read name=Bar qualified=false @13
                      body
                        scope @13
                          variables
                            variable_definition name=self type=#<Class:Bar>
                    class @15
                      constant_path
                        constant_read name=NameError qualified=false @15
                      body
                        scope @15
                          variables
                            variable_definition name=self type=#<Class:NameError>
                    class @17
                      constant_path
                        constant_read name=NoMethodError qualified=false @17
                      body
                        scope @17
                          variables
                            variable_definition name=self type=#<Class:NoMethodError>
                    write @19
                      target
                        local_variable_target variable=#1 @19
                      value
                        true @19
                    write @20
                      target
                        local_variable_target variable=#2 @20
                      value
                        if @20
                          predicate
                            local_variable_read variable=#1 type=Bool @20
                          statements reachable=true
                            integer value=1 @20
                          subsequent reachable=true
                            nil @20
                    begin @21
                      statements
                        interpolated_string @22
                          parts
                            embedded_statements type=Int32? nil_callee=#5 @22
                              body
                                local_variable_read variable=#2 type=Int32? @22
                      rescue_clauses
                        rescue variable=#7 exception_class=Bar @23
                          variables
                            variable_definition #7 name=e type=Bar
                          statements reachable=true
                            local_variable_read variable=#7 type=Bar @24
                            nil @24
                        rescue variable=#8 exception_class=NoMethodError @23
                          variables
                            variable_definition #8 name=e type=NoMethodError
                          statements reachable=true
                            local_variable_read variable=#8 type=NoMethodError @24
                            nil @24
                    begin @26
                      statements
                        interpolated_string @27
                          parts
                            embedded_statements type=Int32 @27
                              body
                                integer value=2 @27
                      rescue_clauses
                        rescue variable=#9 @28
                          variables
                            variable_definition #9 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#9 type=nil @29
                            nil @29
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with Proc calls and a yield that a literal rejects or a nil block fails" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class Bar < StandardError
        end
        class Baz < StandardError
        end
        class ArgumentError < StandardError
        end
        class LocalJumpError < StandardError
        end
        c = true
        f = c ? ->(a, k: 1) { Primitive.raise_exception(Bar) } : ->(a, k:) { Primitive.raise_exception(Baz) }
        begin
          f.call(1)
        rescue => e
          e; nil
        end
        def y = yield(1)
        g = c ? proc { |a| a } : nil
        begin
          y(&g)
        rescue => e
          e; nil
        end
        begin
          proc(&g)
        rescue => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                    variable_definition #2 name=f type=Proc[(Int32, k: Int32) -> never]
                    variable_definition #3 name=g type=Proc[(Int32) -> Int32]?
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                          body
                            method_definition #4 name=initialize kind=def forwarding=false return_variable=#5 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Bar
                                    variable_definition #5 type=nil
                            method_definition #6 name=initialize kind=def forwarding=false return_variable=#7 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self type=Baz
                                    variable_definition #7 type=nil
                    class @4
                      constant_path
                        constant_read name=Object qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #8 name=proc kind=builtin_def forwarding=false return_variable=#9 @5
                              body
                                scope @5
                                  variables
                                    variable_definition name=self
                                    variable_definition #9 type=Proc
                    class @7
                      constant_path
                        constant_read name=Proc qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #10 name=call kind=def forwarding=true return_variable=#11 @8
                              positional_parameters
                                parameter variable=#12
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=Proc[(Int32, k: Int32) -> never]
                                    variable_definition #11 type=never
                                    variable_definition #12 type=Int32
                                  body
                                    proc_call forwarding=true callees=[#13, #17] @8
                                      arguments
                                        argument @8
                                          value
                                            local_variable_read variable=#12 type=Int32 @8
                    class @10
                      constant_path
                        constant_read name=Exception qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @12
                      constant_path
                        constant_read name=StandardError qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @14
                      constant_path
                        constant_read name=Bar qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=#<Class:Bar>
                    class @16
                      constant_path
                        constant_read name=Baz qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=#<Class:Baz>
                    class @18
                      constant_path
                        constant_read name=ArgumentError qualified=false @18
                      body
                        scope @18
                          variables
                            variable_definition name=self type=#<Class:ArgumentError>
                    class @20
                      constant_path
                        constant_read name=LocalJumpError qualified=false @20
                      body
                        scope @20
                          variables
                            variable_definition name=self type=#<Class:LocalJumpError>
                    write @22
                      target
                        local_variable_target variable=#1 @22
                      value
                        true @22
                    write @23
                      target
                        local_variable_target variable=#2 @23
                      value
                        if @23
                          predicate
                            local_variable_read variable=#1 type=Bool @23
                          statements reachable=true
                            lambda #13 return_variable=#16 @23
                              positional_parameters
                                parameter variable=#14 @23
                              keyword_parameters
                                parameter variable=#15 @23
                                  value
                                    integer value=1 @23
                              body
                                scope @23
                                  variables
                                    variable_definition #14 name=a type=Int32
                                    variable_definition #15 name=k type=Int32
                                    variable_definition #16 type=never
                                  body
                                    raise_exception forwarding=false exception_class=Bar callee=#4 @23
                                      arguments
                                        argument @23
                                          value
                                            constant_read name=Bar qualified=false type=#<Class:Bar> owners=[:Object] @23
                          subsequent reachable=true
                            lambda #17 return_variable=#20 @23
                              positional_parameters
                                parameter variable=#18 @23
                              keyword_parameters
                                parameter variable=#19 @23
                              body
                                scope @23
                                  variables
                                    variable_definition #18 name=a
                                    variable_definition #19 name=k
                                    variable_definition #20 type=never
                                  body
                                    raise_exception forwarding=false exception_class=Baz callee=#6 @23
                                      arguments
                                        argument @23
                                          value
                                            constant_read name=Baz qualified=false type=#<Class:Baz> owners=[:Object] @23
                    begin @24
                      statements
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#10 @25
                          receiver
                            local_variable_read variable=#2 type=Proc[(Int32, k: Int32) -> never] @25
                          arguments
                            argument parameter=#12 @25
                              value
                                integer value=1 @25
                      rescue_clauses
                        rescue variable=#21 exception_class=Bar @26
                          variables
                            variable_definition #21 name=e type=Bar
                          statements reachable=true
                            local_variable_read variable=#21 type=Bar @27
                            nil @27
                        rescue variable=#22 exception_class=ArgumentError @26
                          variables
                            variable_definition #22 name=e type=ArgumentError
                          statements reachable=true
                            local_variable_read variable=#22 type=ArgumentError @27
                            nil @27
                    method_definition #23 name=y kind=def forwarding=false return_variable=#24 @29
                      block_parameter
                        parameter variable=#25
                      body
                        scope @29
                          variables
                            variable_definition name=self type=Object
                            variable_definition #24 type=Int32
                            variable_definition #25 type=Proc[(Int32) -> Int32]?
                          body
                            yield block_parameter=#25 callees=[#26] @29
                              arguments
                                argument @29
                                  value
                                    integer value=1 @29
                    write @30
                      target
                        local_variable_target variable=#3 @30
                      value
                        if @30
                          predicate
                            local_variable_read variable=#1 type=Bool @30
                          statements reachable=true
                            call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#8 @30
                              block
                                block #26 trailing_comma=false return_variable=#28 @30
                                  positional_parameters
                                    parameter variable=#27 @30
                                  body
                                    scope @30
                                      variables
                                        variable_definition #27 name=a type=Int32
                                        variable_definition #28 type=Int32
                                      body
                                        local_variable_read variable=#27 type=Int32 @30
                          subsequent reachable=true
                            nil @30
                    begin @31
                      statements
                        call name=y safe_navigation=false forwarding=false attribute_write=false callee=#23 @32
                          block
                            block_argument @32
                              expression
                                local_variable_read variable=#3 type=Proc[(Int32) -> Int32]? @32
                      rescue_clauses
                        rescue variable=#29 exception_class=LocalJumpError @33
                          variables
                            variable_definition #29 name=e type=LocalJumpError
                          statements reachable=true
                            local_variable_read variable=#29 type=LocalJumpError @34
                            nil @34
                    begin @36
                      statements
                        call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#8 @37
                          block
                            block_argument @37
                              expression
                                local_variable_read variable=#3 type=Proc[(Int32) -> Int32]? @37
                      rescue_clauses
                        rescue variable=#30 exception_class=ArgumentError @38
                          variables
                            variable_definition #30 name=e type=ArgumentError
                          statements reachable=true
                            local_variable_read variable=#30 type=ArgumentError @39
                            nil @39
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a return and a break that may run after their calls end and ones that run inside them" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
        end
        class StandardError < Exception
        end
        class LocalJumpError < StandardError
        end
        def keep(&b) = b
        def each1 = yield
        def f = proc { return nil }
        begin
          f.call
        rescue LocalJumpError => e
          e; nil
        end
        begin
          keep { break nil }.call
        rescue LocalJumpError => e
          e; nil
        end
        begin
          each1 { break nil }
          -> { return nil }.call
        rescue LocalJumpError => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                          body
                            method_definition name=initialize kind=def forwarding=false return_variable=#1 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #1
                    class @4
                      constant_path
                        constant_read name=Object qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Object>
                          body
                            method_definition #2 name=proc kind=builtin_def forwarding=false return_variable=#3 @5
                              body
                                scope @5
                                  variables
                                    variable_definition name=self
                                    variable_definition #3 type=Proc
                    class @7
                      constant_path
                        constant_read name=Proc qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:Proc>
                          body
                            method_definition #4 name=call kind=def forwarding=true return_variable=#5 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=Proc[() -> never]
                                    variable_definition #5 type=never
                                  body
                                    proc_call forwarding=true callees=[#18] @8
                            method_definition #6 name=call kind=def forwarding=true return_variable=#7 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=Proc[() -> never]
                                    variable_definition #7 type=never
                                  body
                                    proc_call forwarding=true callees=[#21] @8
                            method_definition #8 name=call kind=def forwarding=true return_variable=#9 @8
                              body
                                scope @8
                                  variables
                                    variable_definition name=self type=Proc[() -> nil]
                                    variable_definition #9 type=nil
                                  body
                                    proc_call forwarding=true callees=[#26] @8
                    class @10
                      constant_path
                        constant_read name=Exception qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @12
                      constant_path
                        constant_read name=StandardError qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @14
                      constant_path
                        constant_read name=LocalJumpError qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=#<Class:LocalJumpError>
                    method_definition #10 name=keep kind=def forwarding=false return_variable=#12 @16
                      block_parameter
                        parameter variable=#11 @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=Object
                            variable_definition #11 name=b type=Proc[() -> never]
                            variable_definition #12 type=Proc[() -> never]
                          body
                            local_variable_read variable=#11 type=Proc[() -> never] @16
                    method_definition #13 name=each1 kind=def forwarding=false return_variable=#14 @17
                      block_parameter
                        parameter variable=#15
                      body
                        scope @17
                          variables
                            variable_definition name=self type=Object
                            variable_definition #14 type=never
                            variable_definition #15 type=Proc[() -> never]
                          body
                            yield block_parameter=#15 callees=[#24] @17
                    method_definition #16 name=f kind=def forwarding=false return_variable=#17 @18
                      body
                        scope @18
                          variables
                            variable_definition name=self type=Object
                            variable_definition #17 type=Proc[() -> never]
                          body
                            call name=proc safe_navigation=false forwarding=false attribute_write=false callee=#2 @18
                              block
                                block #18 trailing_comma=false return_variable=#19 @18
                                  body
                                    scope @18
                                      variables
                                        variable_definition #19 type=never
                                      body
                                        return target=#16 @18
                                          value
                                            nil @18
                    begin @19
                      statements
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#4 @20
                          receiver
                            call name=f safe_navigation=false forwarding=false attribute_write=false callee=#16 @20
                      rescue_clauses
                        rescue variable=#20 exception_class=LocalJumpError @21
                          exceptions
                            constant_read name=LocalJumpError qualified=false type=#<Class:LocalJumpError> owners=[:Object] @21
                          variables
                            variable_definition #20 name=e type=LocalJumpError
                          statements reachable=true
                            local_variable_read variable=#20 type=LocalJumpError @22
                            nil @22
                    begin @24
                      statements
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#6 @25
                          receiver
                            call name=keep safe_navigation=false forwarding=false attribute_write=false callee=#10 @25
                              block
                                block #21 trailing_comma=false return_variable=#22 @25
                                  body
                                    scope @25
                                      variables
                                        variable_definition #22 type=never
                                      body
                                        break target=#21 @25
                                          value
                                            nil @25
                      rescue_clauses
                        rescue variable=#23 exception_class=LocalJumpError @26
                          exceptions
                            constant_read name=LocalJumpError qualified=false type=#<Class:LocalJumpError> owners=[:Object] @26
                          variables
                            variable_definition #23 name=e type=LocalJumpError
                          statements reachable=true
                            local_variable_read variable=#23 type=LocalJumpError @27
                            nil @27
                    begin @29
                      statements
                        call name=each1 safe_navigation=false forwarding=false attribute_write=false callee=#13 @30
                          block
                            block #24 trailing_comma=false return_variable=#25 @30
                              body
                                scope @30
                                  variables
                                    variable_definition #25 type=never
                                  body
                                    break target=#24 @30
                                      value
                                        nil @30
                        call name=call safe_navigation=false forwarding=false attribute_write=false callee=#8 @31
                          receiver
                            lambda #26 return_variable=#27 @31
                              body
                                scope @31
                                  variables
                                    variable_definition #27 type=nil
                                  body
                                    return target=#26 @31
                                      value
                                        nil @31
                      rescue_clauses
                        rescue variable=#28 @32
                          exceptions
                            constant_read name=LocalJumpError qualified=false type=#<Class:LocalJumpError> owners=[:Object] @32
                          variables
                            variable_definition #28 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#28 type=nil @33
                            nil @33
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with raises of nilable values and of a class whose initialize rejects the message" do
      let(:source) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Class
          def new(...)
            Primitive.new_instance(...)
          end
        end
        class Exception
          def initialize(message = nil) = nil
        end
        class StandardError < Exception
        end
        class E < StandardError
        end
        class Strict < StandardError
          def initialize = nil
        end
        class RuntimeError < StandardError
        end
        class TypeError < StandardError
        end
        c = true
        x = c ? E.new : nil
        k = c ? E : nil
        s = c ? "m" : nil
        begin
          Primitive.raise_exception(x)
        rescue => e
          e; nil
        end
        begin
          Primitive.raise_exception(k)
        rescue => e
          e; nil
        end
        begin
          Primitive.raise_exception(s)
        rescue => e
          e; nil
        end
        begin
          Primitive.raise_exception(Strict, "m")
        rescue => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=c type=Bool
                    variable_definition #2 name=x type=E?
                    variable_definition #3 name=k type=#<Class:E>?
                    variable_definition #4 name=s type=String?
                  body
                    class @1
                      constant_path
                        constant_read name=BasicObject qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=#<Class:BasicObject>
                          body
                            method_definition name=initialize kind=def forwarding=false return_variable=#5 @2
                              body
                                scope @2
                                  variables
                                    variable_definition name=self
                                    variable_definition #5
                    class @4
                      constant_path
                        constant_read name=Object qualified=false @4
                      body
                        scope @4
                          variables
                            variable_definition name=self type=#<Class:Object>
                    class @6
                      constant_path
                        constant_read name=Class qualified=false @6
                      body
                        scope @6
                          variables
                            variable_definition name=self type=#<Class:Class>
                          body
                            method_definition #6 name=new kind=def forwarding=true return_variable=#7 @7
                              body
                                scope @7
                                  variables
                                    variable_definition name=self type=#<Class:E>
                                    variable_definition #7 type=E
                                  body
                                    new_instance forwarding=true callee=#8 @8
                    class @11
                      constant_path
                        constant_read name=Exception qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:Exception>
                          body
                            method_definition #8 name=initialize kind=def forwarding=false return_variable=#10 @12
                              positional_parameters
                                parameter variable=#9 @12
                                  value
                                    nil @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=E
                                    variable_definition #9 name=message type=nil
                                    variable_definition #10 type=nil
                                  body
                                    nil @12
                            method_definition #11 name=initialize kind=def forwarding=false return_variable=#13 @12
                              positional_parameters
                                parameter variable=#12 @12
                                  value
                                    nil @12
                              body
                                scope @12
                                  variables
                                    variable_definition name=self type=RuntimeError
                                    variable_definition #12 name=message type=String
                                    variable_definition #13 type=nil
                                  body
                                    nil @12
                    class @14
                      constant_path
                        constant_read name=StandardError qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @16
                      constant_path
                        constant_read name=E qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=#<Class:E>
                    class @18
                      constant_path
                        constant_read name=Strict qualified=false @18
                      body
                        scope @18
                          variables
                            variable_definition name=self type=#<Class:Strict>
                          body
                            method_definition #14 name=initialize kind=def forwarding=false return_variable=#15 @19
                              body
                                scope @19
                                  variables
                                    variable_definition name=self
                                    variable_definition #15
                                  body
                                    nil @19
                    class @21
                      constant_path
                        constant_read name=RuntimeError qualified=false @21
                      body
                        scope @21
                          variables
                            variable_definition name=self type=#<Class:RuntimeError>
                    class @23
                      constant_path
                        constant_read name=TypeError qualified=false @23
                      body
                        scope @23
                          variables
                            variable_definition name=self type=#<Class:TypeError>
                    write @25
                      target
                        local_variable_target variable=#1 @25
                      value
                        true @25
                    write @26
                      target
                        local_variable_target variable=#2 @26
                      value
                        if @26
                          predicate
                            local_variable_read variable=#1 type=Bool @26
                          statements reachable=true
                            call name=new safe_navigation=false forwarding=false attribute_write=false callee=#6 @26
                              receiver
                                constant_read name=E qualified=false type=#<Class:E> owners=[:Object] @26
                          subsequent reachable=true
                            nil @26
                    write @27
                      target
                        local_variable_target variable=#3 @27
                      value
                        if @27
                          predicate
                            local_variable_read variable=#1 type=Bool @27
                          statements reachable=true
                            constant_read name=E qualified=false type=#<Class:E> owners=[:Object] @27
                          subsequent reachable=true
                            nil @27
                    write @28
                      target
                        local_variable_target variable=#4 @28
                      value
                        if @28
                          predicate
                            local_variable_read variable=#1 type=Bool @28
                          statements reachable=true
                            string value="m" @28
                          subsequent reachable=true
                            nil @28
                    begin @29
                      statements
                        raise_exception forwarding=false @30
                          arguments
                            argument @30
                              value
                                local_variable_read variable=#2 type=E? @30
                      rescue_clauses
                        rescue variable=#16 exception_class=E @31
                          variables
                            variable_definition #16 name=e type=E
                          statements reachable=true
                            local_variable_read variable=#16 type=E @32
                            nil @32
                        rescue variable=#17 exception_class=TypeError @31
                          variables
                            variable_definition #17 name=e type=TypeError
                          statements reachable=true
                            local_variable_read variable=#17 type=TypeError @32
                            nil @32
                    begin @34
                      statements
                        raise_exception forwarding=false exception_class=E callee=#8 @35
                          arguments
                            argument @35
                              value
                                local_variable_read variable=#3 type=#<Class:E>? @35
                      rescue_clauses
                        rescue variable=#18 exception_class=E @36
                          variables
                            variable_definition #18 name=e type=E
                          statements reachable=true
                            local_variable_read variable=#18 type=E @37
                            nil @37
                        rescue variable=#19 exception_class=TypeError @36
                          variables
                            variable_definition #19 name=e type=TypeError
                          statements reachable=true
                            local_variable_read variable=#19 type=TypeError @37
                            nil @37
                    begin @39
                      statements
                        raise_exception forwarding=false exception_class=RuntimeError callee=#11 @40
                          arguments
                            argument parameter=#12 @40
                              value
                                local_variable_read variable=#4 type=String? @40
                      rescue_clauses
                        rescue variable=#20 exception_class=RuntimeError @41
                          variables
                            variable_definition #20 name=e type=RuntimeError
                          statements reachable=true
                            local_variable_read variable=#20 type=RuntimeError @42
                            nil @42
                        rescue variable=#21 exception_class=TypeError @41
                          variables
                            variable_definition #21 name=e type=TypeError
                          statements reachable=true
                            local_variable_read variable=#21 type=TypeError @42
                            nil @42
                    begin @44
                      statements
                        raise_exception forwarding=false exception_class=Strict callee=#14 @45
                          arguments
                            argument @45
                              value
                                constant_read name=Strict qualified=false type=#<Class:Strict> owners=[:Object] @45
                            argument @45
                              value
                                string value="m" @45
                      rescue_clauses
                        rescue variable=#22 @46
                          variables
                            variable_definition #22 name=e type=nil
                          statements reachable=false
                            local_variable_read variable=#22 type=nil @47
                            nil @47
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with reads of value constants, class constants and class variables of one and two owners" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Exception
        end
        class StandardError < Exception
        end
        class NameError < StandardError
        end
        class RuntimeError < StandardError
        end
        X = 1
        class A
          @@v = 1
          def self.read = @@v
        end
        class B < A
          @@v = 2
          def self.read = @@v
        end
        begin
          X
          A
        rescue => e
          e; nil
        end
        begin
          X &&= 2
        rescue => e
          e; nil
        end
        begin
          A.read
        rescue => e
          e; nil
        end
        begin
          B.read
        rescue => e
          e; nil
        end
        begin
          Y &&= 2
        rescue => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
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
                    class @5
                      constant_path
                        constant_read name=Exception qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @7
                      constant_path
                        constant_read name=StandardError qualified=false @7
                      body
                        scope @7
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @9
                      constant_path
                        constant_read name=NameError qualified=false @9
                      body
                        scope @9
                          variables
                            variable_definition name=self type=#<Class:NameError>
                    class @11
                      constant_path
                        constant_read name=RuntimeError qualified=false @11
                      body
                        scope @11
                          variables
                            variable_definition name=self type=#<Class:RuntimeError>
                    write @13
                      target
                        constant_target name=X qualified=false type=Int32 @13
                      value
                        integer value=1 @13
                    class @14
                      constant_path
                        constant_read name=A qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition #1 name=self type=#<Class:A>
                          body
                            write @15
                              target
                                class_variable_target name=@@v type=Int32 owners=[:A] @15
                              value
                                integer value=1 @15
                            method_definition #2 name=read kind=def forwarding=false return_variable=#3 @16
                              receiver
                                local_variable_read variable=#1 @16
                              body
                                scope @16
                                  variables
                                    variable_definition name=self type=#<Class:A>
                                    variable_definition #3 type=Int32
                                  body
                                    class_variable_read name=@@v type=Int32 owners=[:A] @16
                    class @18
                      constant_path
                        constant_read name=B qualified=false @18
                      body
                        scope @18
                          variables
                            variable_definition #4 name=self type=#<Class:B>
                          body
                            write @19
                              target
                                class_variable_target name=@@v type=Int32 owners=[:B, :A] @19
                              value
                                integer value=2 @19
                            method_definition #5 name=read kind=def forwarding=false return_variable=#6 @20
                              receiver
                                local_variable_read variable=#4 @20
                              body
                                scope @20
                                  variables
                                    variable_definition name=self type=#<Class:B>
                                    variable_definition #6 type=Int32
                                  body
                                    class_variable_read name=@@v type=Int32 owners=[:B, :A] @20
                    begin @22
                      statements
                        constant_read name=X qualified=false type=Int32 owners=[:Object] @23
                        constant_read name=A qualified=false type=#<Class:A> owners=[:Object] @24
                      rescue_clauses
                        rescue variable=#7 exception_class=NameError @25
                          variables
                            variable_definition #7 name=e type=NameError
                          statements reachable=true
                            local_variable_read variable=#7 type=NameError @26
                            nil @26
                    begin @28
                      statements
                        and_write @29
                          target
                            constant_target name=X qualified=false type=Int32 owners=[:Object] @29
                          value reachable=true
                            integer value=2 @29
                      rescue_clauses
                        rescue variable=#8 exception_class=NameError @30
                          variables
                            variable_definition #8 name=e type=NameError
                          statements reachable=true
                            local_variable_read variable=#8 type=NameError @31
                            nil @31
                    begin @33
                      statements
                        call name=read safe_navigation=false forwarding=false attribute_write=false callee=#2 @34
                          receiver
                            constant_read name=A qualified=false type=#<Class:A> owners=[:Object] @34
                      rescue_clauses
                        rescue variable=#9 exception_class=NameError @35
                          variables
                            variable_definition #9 name=e type=NameError
                          statements reachable=true
                            local_variable_read variable=#9 type=NameError @36
                            nil @36
                    begin @38
                      statements
                        call name=read safe_navigation=false forwarding=false attribute_write=false callee=#5 @39
                          receiver
                            constant_read name=B qualified=false type=#<Class:B> owners=[:Object] @39
                      rescue_clauses
                        rescue variable=#10 exception_class=NameError @40
                          variables
                            variable_definition #10 name=e type=NameError
                          statements reachable=true
                            local_variable_read variable=#10 type=NameError @41
                            nil @41
                        rescue variable=#11 exception_class=RuntimeError @40
                          variables
                            variable_definition #11 name=e type=RuntimeError
                          statements reachable=true
                            local_variable_read variable=#11 type=RuntimeError @41
                            nil @41
                    begin @43
                      statements
                        and_write @44
                          target
                            constant_target name=Y qualified=false type=Int32 owners=[:Object] @44
                          value reachable=true
                            integer value=2 @44
                      rescue_clauses
                        rescue variable=#12 exception_class=NameError @45
                          variables
                            variable_definition #12 name=e type=NameError
                          statements reachable=true
                            local_variable_read variable=#12 type=NameError @46
                            nil @46
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an element write that may fall outside the array" do
      let(:source) { <<~RUBY }
        class BasicObject
        end
        class Object < BasicObject
        end
        class Array
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        class Exception
        end
        class StandardError < Exception
        end
        class IndexError < StandardError
        end
        class RangeError < StandardError
        end
        a = [1]
        begin
          a[0] = 2
        rescue => e
          e; nil
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{program_header}
                    variable_definition #1 name=a type=Array[Int32]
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
                    class @5
                      constant_path
                        constant_read name=Array qualified=false @5
                      body
                        scope @5
                          variables
                            variable_definition name=self type=#<Class:Array>
                          body
                            method_definition #2 name=[]= kind=def forwarding=false return_variable=#5 @6
                              positional_parameters
                                parameter variable=#3 @6
                                parameter variable=#4 @6
                              body
                                scope @6
                                  variables
                                    variable_definition name=self type=Array[Int32]
                                    variable_definition #3 name=index type=Int32
                                    variable_definition #4 name=value type=Int32
                                    variable_definition #5 type=Int32
                                  body
                                    primitive_call name=array_store @7
                                      arguments
                                        argument @7
                                          value
                                            local_variable_read variable=#3 type=Int32 @7
                                        argument @7
                                          value
                                            local_variable_read variable=#4 type=Int32 @7
                    class @10
                      constant_path
                        constant_read name=Exception qualified=false @10
                      body
                        scope @10
                          variables
                            variable_definition name=self type=#<Class:Exception>
                    class @12
                      constant_path
                        constant_read name=StandardError qualified=false @12
                      body
                        scope @12
                          variables
                            variable_definition name=self type=#<Class:StandardError>
                    class @14
                      constant_path
                        constant_read name=IndexError qualified=false @14
                      body
                        scope @14
                          variables
                            variable_definition name=self type=#<Class:IndexError>
                    class @16
                      constant_path
                        constant_read name=RangeError qualified=false @16
                      body
                        scope @16
                          variables
                            variable_definition name=self type=#<Class:RangeError>
                    write @18
                      target
                        local_variable_target variable=#1 @18
                      value
                        array @18
                          elements
                            integer value=1 @18
                    begin @19
                      statements
                        call name=[]= safe_navigation=false forwarding=false attribute_write=true callee=#2 @20
                          receiver
                            local_variable_read variable=#1 type=Array[Int32] @20
                          arguments
                            argument parameter=#3 @20
                              value
                                integer value=0 @20
                            argument parameter=#4 @20
                              value
                                integer value=2 @20
                      rescue_clauses
                        rescue variable=#6 exception_class=IndexError @21
                          variables
                            variable_definition #6 name=e type=IndexError
                          statements reachable=true
                            local_variable_read variable=#6 type=IndexError @22
                            nil @22
                        rescue variable=#7 exception_class=RangeError @21
                          variables
                            variable_definition #7 name=e type=RangeError
                          statements reachable=true
                            local_variable_read variable=#7 type=RangeError @22
                            nil @22
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
