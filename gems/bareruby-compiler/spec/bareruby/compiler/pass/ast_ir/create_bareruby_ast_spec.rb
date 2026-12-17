# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST do
  describe "#run" do
    subject { described_class.new("main.rb").run.result.inspect_text }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:source_header) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            scope
              scope @1
                variables
                  variable_definition name=self
                body
    TEXT

    let(:source_header_with_x) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            scope
              scope @1
                variables
                  variable_definition name=self
                  variable_definition #1 name=x
                body
    TEXT

    let(:source_header_with_self) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            scope
              scope @1
                variables
                  variable_definition #1 name=self
                body
    TEXT

    context "with an empty source" do
      let(:source) { "" }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with nil" do
      let(:source) { "nil" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    nil @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with true" do
      let(:source) { "true" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    true @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with false" do
      let(:source) { "false" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an integer literal" do
      let(:source) { "1_000" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    integer value=1000 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a float literal" do
      let(:source) { "1_000.5" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    float value="1000.5" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a string literal" do
      let(:source) { '"a\n"' }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    string value="a\\n" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a symbol literal" do
      let(:source) { ":a" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    symbol value=a @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with statements on two lines" do
      let(:source) { <<~RUBY }
        1
        2
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    integer value=1 @1
                    integer value=2 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an assignment to a local variable and a read of it" do
      let(:source) { <<~RUBY }
        x = 1
        x
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header_with_x}
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
                    local_variable_read variable=#1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to two local variables" do
      let(:source) { <<~RUBY }
        x = 1
        y = x
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self
                    variable_definition #1 name=x
                    variable_definition #2 name=y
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
                        local_variable_read variable=#1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an operator assignment to a local variable" do
      let(:source) { "x += 1" }

      let(:expected_text) { <<~TEXT }
        #{source_header_with_x}
                    operator_write binary_operator=+ @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an or-assignment to a local variable" do
      let(:source) { "x ||= 1" }

      let(:expected_text) { <<~TEXT }
        #{source_header_with_x}
                    or_write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an and-assignment to a local variable" do
      let(:source) { "x &&= 1" }

      let(:expected_text) { <<~TEXT }
        #{source_header_with_x}
                    and_write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call without a receiver or arguments" do
      let(:source) { "m" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=false attribute_write=false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with positional arguments" do
      let(:source) { "m 1, 2" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=false attribute_write=false @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
                        argument @1
                          value
                            integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with a receiver" do
      let(:source) { "1.m(2)" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=false attribute_write=false @1
                      receiver
                        integer value=1 @1
                      arguments
                        argument @1
                          value
                            integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a binary operator" do
      let(:source) { "1 + 2" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=+ safe_navigation=false forwarding=false attribute_write=false @1
                      receiver
                        integer value=1 @1
                      arguments
                        argument @1
                          value
                            integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a safe navigation call" do
      let(:source) { "1&.m" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=true forwarding=false attribute_write=false @1
                      receiver
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with a positional and a keyword argument" do
      let(:source) { "m(1, a: 2)" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=false attribute_write=false @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
                        argument name=a @1
                          value
                            integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end
    context "with a string with interpolated statements and an instance variable" do
      let(:source) { <<~'RUBY' }
        "a#{1}b#@x"
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    interpolated_string @1
                      parts
                        string value="a" @1
                        embedded_statements @1
                          body
                            integer value=1 @1
                        string value="b" @1
                        instance_variable_read name=@x @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with adjacent string literals" do
      let(:source) { <<~RUBY }
        "a" "b"
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    string value="ab" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with adjacent string literals with interpolation" do
      let(:source) { <<~'RUBY' }
        "a" "#{1}"
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    interpolated_string @1
                      parts
                        string value="a" @1
                        embedded_statements @1
                          body
                            integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an array literal" do
      let(:source) { "[1, 2]" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    array @1
                      elements
                        integer value=1 @1
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a range literal" do
      let(:source) { "1..2" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    range exclude_end=false @1
                      left
                        integer value=1 @1
                      right
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an endless range literal that excludes its end" do
      let(:source) { "1..." }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    range exclude_end=true @1
                      left
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with reads of an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a
        @@b
        $c
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    instance_variable_read name=@a @1
                    class_variable_read name=@@b @2
                    global_variable_read name=$c @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with reads of a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A
        A::B
        ::C
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    constant_read name=A qualified=false @1
                    constant_read name=B qualified=true @2
                      receiver
                        constant_read name=A qualified=false @2
                    constant_read name=C qualified=true @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a = 1
        @@b = 1
        $c = 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    write @1
                      target
                        instance_variable_target name=@a @1
                      value
                        integer value=1 @1
                    write @2
                      target
                        class_variable_target name=@@b @2
                      value
                        integer value=1 @2
                    write @3
                      target
                        global_variable_target name=$c @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with operator assignments to an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a += 1
        @@b -= 1
        $c *= 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    operator_write binary_operator=+ @1
                      target
                        instance_variable_target name=@a @1
                      value
                        integer value=1 @1
                    operator_write binary_operator=- @2
                      target
                        class_variable_target name=@@b @2
                      value
                        integer value=1 @2
                    operator_write binary_operator=* @3
                      target
                        global_variable_target name=$c @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with or-assignments to an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a ||= 1
        @@b ||= 1
        $c ||= 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    or_write @1
                      target
                        instance_variable_target name=@a @1
                      value
                        integer value=1 @1
                    or_write @2
                      target
                        class_variable_target name=@@b @2
                      value
                        integer value=1 @2
                    or_write @3
                      target
                        global_variable_target name=$c @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with and-assignments to an instance variable, a class variable and a global variable" do
      let(:source) { <<~RUBY }
        @a &&= 1
        @@b &&= 1
        $c &&= 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    and_write @1
                      target
                        instance_variable_target name=@a @1
                      value
                        integer value=1 @1
                    and_write @2
                      target
                        class_variable_target name=@@b @2
                      value
                        integer value=1 @2
                    and_write @3
                      target
                        global_variable_target name=$c @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A = 1
        A::B = 1
        ::C = 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    write @1
                      target
                        constant_target name=A qualified=false @1
                      value
                        integer value=1 @1
                    write @2
                      target
                        constant_target name=B qualified=true @2
                          receiver
                            constant_read name=A qualified=false @2
                      value
                        integer value=1 @2
                    write @3
                      target
                        constant_target name=C qualified=true @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with operator assignments to a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A += 1
        A::B -= 1
        ::C *= 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    operator_write binary_operator=+ @1
                      target
                        constant_target name=A qualified=false @1
                      value
                        integer value=1 @1
                    operator_write binary_operator=- @2
                      target
                        constant_target name=B qualified=true @2
                          receiver
                            constant_read name=A qualified=false @2
                      value
                        integer value=1 @2
                    operator_write binary_operator=* @3
                      target
                        constant_target name=C qualified=true @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with or-assignments to a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A ||= 1
        A::B ||= 1
        ::C ||= 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    or_write @1
                      target
                        constant_target name=A qualified=false @1
                      value
                        integer value=1 @1
                    or_write @2
                      target
                        constant_target name=B qualified=true @2
                          receiver
                            constant_read name=A qualified=false @2
                      value
                        integer value=1 @2
                    or_write @3
                      target
                        constant_target name=C qualified=true @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with and-assignments to a constant, a qualified constant and a constant from the top level" do
      let(:source) { <<~RUBY }
        A &&= 1
        A::B &&= 1
        ::C &&= 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    and_write @1
                      target
                        constant_target name=A qualified=false @1
                      value
                        integer value=1 @1
                    and_write @2
                      target
                        constant_target name=B qualified=true @2
                          receiver
                            constant_read name=A qualified=false @2
                      value
                        integer value=1 @2
                    and_write @3
                      target
                        constant_target name=C qualified=true @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to an attribute and an index" do
      let(:source) { <<~RUBY }
        self.a = 1
        self&.b = 1
        self[1] = 3
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header_with_self}
                    write @1
                      target
                        attribute_target name=a safe_navigation=false @1
                          receiver
                            local_variable_read variable=#1 @1
                      value
                        integer value=1 @1
                    write @2
                      target
                        attribute_target name=b safe_navigation=true @2
                          receiver
                            local_variable_read variable=#1 @2
                      value
                        integer value=1 @2
                    write @3
                      target
                        index_target @3
                          receiver
                            local_variable_read variable=#1 @3
                          arguments
                            argument @3
                              value
                                integer value=1 @3
                      value
                        integer value=3 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with operator, or- and and-assignments to an attribute" do
      let(:source) { <<~RUBY }
        self.a += 1
        self.b ||= 1
        self.c &&= 1
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header_with_self}
                    operator_write binary_operator=+ @1
                      target
                        attribute_target name=a safe_navigation=false @1
                          receiver
                            local_variable_read variable=#1 @1
                      value
                        integer value=1 @1
                    or_write @2
                      target
                        attribute_target name=b safe_navigation=false @2
                          receiver
                            local_variable_read variable=#1 @2
                      value
                        integer value=1 @2
                    and_write @3
                      target
                        attribute_target name=c safe_navigation=false @3
                          receiver
                            local_variable_read variable=#1 @3
                      value
                        integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with operator, or- and and-assignments to an index" do
      let(:source) { <<~RUBY }
        self[1] += 2
        self[1] ||= 2
        self[1] &&= 2
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header_with_self}
                    operator_write binary_operator=+ @1
                      target
                        index_target @1
                          receiver
                            local_variable_read variable=#1 @1
                          arguments
                            argument @1
                              value
                                integer value=1 @1
                      value
                        integer value=2 @1
                    or_write @2
                      target
                        index_target @2
                          receiver
                            local_variable_read variable=#1 @2
                          arguments
                            argument @2
                              value
                                integer value=1 @2
                      value
                        integer value=2 @2
                    and_write @3
                      target
                        index_target @3
                          receiver
                            local_variable_read variable=#1 @3
                          arguments
                            argument @3
                              value
                                integer value=1 @3
                      value
                        integer value=2 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end
    context "with a class with a superclass whose body reads a constant" do
      let(:source) { <<~RUBY }
        class A < B
          C
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class @1
                      constant_path
                        constant_read name=A qualified=false @1
                      superclass
                        constant_read name=B qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                          body
                            constant_read name=C qualified=false @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a class whose name is qualified" do
      let(:source) { <<~RUBY }
        class A::B
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class @1
                      constant_path
                        constant_read name=B qualified=true @1
                          receiver
                            constant_read name=A qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a module whose body reads a constant" do
      let(:source) { <<~RUBY }
        module M
          C
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    module @1
                      constant_path
                        constant_read name=M qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                          body
                            constant_read name=C qualified=false @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with the singleton class of self whose body reads a constant" do
      let(:source) { <<~RUBY }
        class << self
          C
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header_with_self}
                    singleton_class @1
                      expression
                        local_variable_read variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                          body
                            constant_read name=C qualified=false @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method with required, optional, keyword and block parameters" do
      let(:source) { <<~RUBY }
        def m(a, b = C, c, d:, e: 2, &f)
          a
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=false return_variable=#7 @1
                      positional_parameters
                        parameter variable=#1 @1
                        parameter variable=#2 @1
                          value
                            constant_read name=C qualified=false @1
                        parameter variable=#3 @1
                      keyword_parameters
                        parameter variable=#4 @1
                        parameter variable=#5 @1
                          value
                            integer value=2 @1
                      block_parameter
                        parameter variable=#6 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1 name=a
                            variable_definition #2 name=b
                            variable_definition #3 name=c
                            variable_definition #4 name=d
                            variable_definition #5 name=e
                            variable_definition #6 name=f
                            variable_definition #7
                          body
                            local_variable_read variable=#1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method on self" do
      let(:source) { <<~RUBY }
        def self.m
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header_with_self}
                    method_definition name=m kind=def forwarding=false return_variable=#2 @1
                      receiver
                        local_variable_read variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that forwards its arguments with ..." do
      let(:source) { <<~RUBY }
        def m(...)
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=true return_variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a native method definition with the type of self" do
      let(:source) { <<~RUBY }
        Primitive.native_def :<=>, function: :cmp, returns: Int?, parameters: { self: Int, other: Float }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=<=> kind=native_def function=cmp forwarding=false return_variable=#2 @1
                      positional_parameters
                        parameter variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self type=Int
                            variable_definition #1 name=other type=Float
                            variable_definition #2 type=Int?
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a native method definition that returns nil without the type of self" do
      let(:source) { <<~RUBY }
        Primitive.native_def :puts, function: :puts_int, returns: nil, parameters: { value: Int }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=puts kind=native_def function=puts_int forwarding=false return_variable=#2 @1
                      positional_parameters
                        parameter variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1 name=value type=Int
                            variable_definition #2 type=nil
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a native method definition that declares the exceptions it raises" do
      let(:source) { <<~RUBY }
        Primitive.native_def :read, function: :read, returns: Int, parameters: {}, raises: [ReadError, Io::TimeoutError]
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=read kind=native_def function=read forwarding=false return_variable=#1 @1
                      raises
                        constant_read name=ReadError qualified=false @1
                        constant_read name=TimeoutError qualified=true @1
                          receiver
                            constant_read name=Io qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1 type=Int
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a built-in method definition" do
      let(:source) { <<~RUBY }
        Primitive.builtin_def :proc, returns: Proc, parameters: {}
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=proc kind=builtin_def forwarding=false return_variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1 type=Proc
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a primitive call" do
      let(:source) { "Primitive.array_store(1, 2)" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    primitive_call name=array_store @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
                        argument @1
                          value
                            integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a proc call that forwards the arguments of its method with ..." do
      let(:source) { <<~RUBY }
        def call(...)
          Primitive.proc_call(...)
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=call kind=def forwarding=true return_variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                          body
                            proc_call forwarding=true @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a new instance that forwards the arguments of its method with ..." do
      let(:source) { <<~RUBY }
        def new(...)
          Primitive.new_instance(...)
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=new kind=def forwarding=true return_variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                          body
                            new_instance forwarding=true @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a raise exception that forwards the arguments of its method with ..." do
      let(:source) { <<~RUBY }
        def raise(...)
          Primitive.raise_exception(...)
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=raise kind=def forwarding=true return_variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                          body
                            raise_exception forwarding=true @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a raise exception that passes an argument" do
      let(:source) { "Primitive.raise_exception(1)\n" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    raise_exception forwarding=false @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an if with elsif and else" do
      let(:source) { <<~RUBY }
        if A
          1
        elsif B
          2
        else
          3
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    if @1
                      predicate
                        constant_read name=A qualified=false @1
                      statements
                        integer value=1 @2
                      subsequent
                        if @3
                          predicate
                            constant_read name=B qualified=false @3
                          statements
                            integer value=2 @4
                          subsequent
                            integer value=3 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a modifier if" do
      let(:source) { "1 if A" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    if @1
                      predicate
                        constant_read name=A qualified=false @1
                      statements
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a conditional operator" do
      let(:source) { "A ? 1 : 2" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    if @1
                      predicate
                        constant_read name=A qualified=false @1
                      statements
                        integer value=1 @1
                      subsequent
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an unless with else" do
      let(:source) { <<~RUBY }
        unless A
          1
        else
          2
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    unless @1
                      predicate
                        constant_read name=A qualified=false @1
                      statements
                        integer value=1 @2
                      else_clause
                        integer value=2 @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a case with a value, a when clause with two conditions and else" do
      let(:source) { <<~RUBY }
        case A
        when 1, 2
          3
        else
          4
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    case @1
                      predicate
                        constant_read name=A qualified=false @1
                      conditions
                        when @2
                          conditions
                            call name==== safe_navigation=false forwarding=false attribute_write=false @2
                              receiver
                                integer value=1 @2
                              arguments
                                argument @2
                                  value
                                    case_subject @2
                            call name==== safe_navigation=false forwarding=false attribute_write=false @2
                              receiver
                                integer value=2 @2
                              arguments
                                argument @2
                                  value
                                    case_subject @2
                          statements
                            integer value=3 @3
                      else_clause
                        integer value=4 @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a case without a value" do
      let(:source) { <<~RUBY }
        case
        when A then 1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    case @1
                      conditions
                        when @2
                          conditions
                            constant_read name=A qualified=false @2
                          statements
                            integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with short-circuit operators" do
      let(:source) { "A && B || C" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    or @1
                      left
                        and @1
                          left
                            constant_read name=A qualified=false @1
                          right
                            constant_read name=B qualified=false @1
                      right
                        constant_read name=C qualified=false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a while loop" do
      let(:source) { <<~RUBY }
        while A
          1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    while begin_modifier=false @1
                      predicate
                        constant_read name=A qualified=false @1
                      statements
                        integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an until loop" do
      let(:source) { <<~RUBY }
        until A
          1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    until begin_modifier=false @1
                      predicate
                        constant_read name=A qualified=false @1
                      statements
                        integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a for loop" do
      let(:source) { <<~RUBY }
        for x in [1]
          x
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header_with_x}
                    for variable=#1 @1
                      collection
                        array @1
                          elements
                            integer value=1 @1
                      statements
                        local_variable_read variable=#1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with a block with parameters and a block local variable" do
      let(:source) { <<~RUBY }
        m do |x, y; z|
          x
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=false attribute_write=false @1
                      block
                        block trailing_comma=false return_variable=#3 @1
                          positional_parameters
                            parameter variable=#1 @1
                            parameter variable=#2 @1
                          body
                            scope @1
                              variables
                                variable_definition #1 name=x
                                variable_definition #2 name=y
                                variable_definition name=z
                                variable_definition #3
                              body
                                local_variable_read variable=#1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with a block with a trailing comma after its parameter" do
      let(:source) { "m { |x,| x }" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=false attribute_write=false @1
                      block
                        block trailing_comma=true return_variable=#2 @1
                          positional_parameters
                            parameter variable=#1 @1
                          body
                            scope @1
                              variables
                                variable_definition #1 name=x
                                variable_definition #2
                              body
                                local_variable_read variable=#1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a block that reads a local variable and a constant from outside it" do
      let(:source) { <<~RUBY }
        a = 1
        m { a + C }
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self
                    variable_definition #1 name=a
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
                    call name=m safe_navigation=false forwarding=false attribute_write=false @2
                      block
                        block trailing_comma=false return_variable=#2 @2
                          body
                            scope @2
                              variables
                                variable_definition #2
                              body
                                call name=+ safe_navigation=false forwarding=false attribute_write=false @2
                                  receiver
                                    local_variable_read variable=#1 @2
                                  arguments
                                    argument @2
                                      value
                                        constant_read name=C qualified=false @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with a block argument" do
      let(:source) { "m(&:x)" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=false attribute_write=false @1
                      block
                        block_argument @1
                          expression
                            symbol value=x @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a lambda" do
      let(:source) { "-> (x) { x }" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    lambda return_variable=#2 @1
                      positional_parameters
                        parameter variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition #1 name=x
                            variable_definition #2
                          body
                            local_variable_read variable=#1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super with a positional, a keyword and a block argument" do
      let(:source) { "super(1, a: 2, &:x)" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    super forwarding=false @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
                        argument name=a @1
                          value
                            integer value=2 @1
                      block
                        block_argument @1
                          expression
                            symbol value=x @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super without arguments and parentheses with a block in a method with parameters" do
      let(:source) { <<~RUBY }
        def m(a, b = 1, c:, &d)
          super { 1 }
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=false return_variable=#5 @1
                      positional_parameters
                        parameter variable=#1 @1
                        parameter variable=#2 @1
                          value
                            integer value=1 @1
                      keyword_parameters
                        parameter variable=#3 @1
                      block_parameter
                        parameter variable=#4 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1 name=a
                            variable_definition #2 name=b
                            variable_definition #3 name=c
                            variable_definition #4 name=d
                            variable_definition #5
                          body
                            super forwarding=false @2
                              arguments
                                argument @2
                                  value
                                    local_variable_read variable=#1 @2
                                argument @2
                                  value
                                    local_variable_read variable=#2 @2
                                argument name=c @2
                                  value
                                    local_variable_read variable=#3 @2
                              block
                                block trailing_comma=false return_variable=#6 @2
                                  body
                                    scope @2
                                      variables
                                        variable_definition #6
                                      body
                                        integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super without arguments and parentheses in a method that forwards its arguments with ..." do
      let(:source) { <<~RUBY }
        def m(...)
          super
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=true return_variable=#1 @1
                      block_parameter
                        parameter variable=#2
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                            variable_definition #2
                          body
                            super forwarding=true @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super without arguments and parentheses at the top level and in the body of a class" do
      let(:source) { <<~RUBY }
        super
        class X
          super
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    super forwarding=false @1
                    class @2
                      constant_path
                        constant_read name=X qualified=false @2
                      body
                        scope @2
                          variables
                            variable_definition name=self
                          body
                            super forwarding=false @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with super with and without a block in methods with and without a block parameter" do
      let(:source) { <<~RUBY }
        def m = super
        def n(&b) = super()
        def o = super(1)
        def p = super(&nil)
        def q = super { 1 }
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=false return_variable=#1 @1
                      block_parameter
                        parameter variable=#2
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                            variable_definition #2
                          body
                            super forwarding=false @1
                    method_definition name=n kind=def forwarding=false return_variable=#4 @2
                      block_parameter
                        parameter variable=#3 @2
                      body
                        scope @2
                          variables
                            variable_definition name=self
                            variable_definition #3 name=b
                            variable_definition #4
                          body
                            super forwarding=false @2
                    method_definition name=o kind=def forwarding=false return_variable=#5 @3
                      block_parameter
                        parameter variable=#6
                      body
                        scope @3
                          variables
                            variable_definition name=self
                            variable_definition #5
                            variable_definition #6
                          body
                            super forwarding=false @3
                              arguments
                                argument @3
                                  value
                                    integer value=1 @3
                    method_definition name=p kind=def forwarding=false return_variable=#7 @4
                      body
                        scope @4
                          variables
                            variable_definition name=self
                            variable_definition #7
                          body
                            super forwarding=false @4
                              block
                                block_argument @4
                                  expression
                                    nil @4
                    method_definition name=q kind=def forwarding=false return_variable=#8 @5
                      body
                        scope @5
                          variables
                            variable_definition name=self
                            variable_definition #8
                          body
                            super forwarding=false @5
                              block
                                block trailing_comma=false return_variable=#9 @5
                                  body
                                    scope @5
                                      variables
                                        variable_definition #9
                                      body
                                        integer value=1 @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with yield with a positional and a keyword argument in a method without a block parameter" do
      let(:source) { <<~RUBY }
        def m
          yield 1, a: 2
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=false return_variable=#1 @1
                      block_parameter
                        parameter variable=#2
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                            variable_definition #2
                          body
                            yield block_parameter=#2 @2
                              arguments
                                argument @2
                                  value
                                    integer value=1 @2
                                argument name=a @2
                                  value
                                    integer value=2 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with yield in a block in a method with a block parameter" do
      let(:source) { <<~RUBY }
        def m(&b)
          n { yield }
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=false return_variable=#2 @1
                      block_parameter
                        parameter variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1 name=b
                            variable_definition #2
                          body
                            call name=n safe_navigation=false forwarding=false attribute_write=false @2
                              block
                                block trailing_comma=false return_variable=#3 @2
                                  body
                                    scope @2
                                      variables
                                        variable_definition #3
                                      body
                                        yield block_parameter=#1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with block_given? in a method without a block parameter" do
      let(:source) { <<~RUBY }
        def m
          block_given?
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=false return_variable=#1 @1
                      block_parameter
                        parameter variable=#2
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                            variable_definition #2
                          body
                            call name=block_given? safe_navigation=false forwarding=false attribute_write=false @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with block_given? at the top level" do
      let(:source) { "block_given?" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=block_given? safe_navigation=false forwarding=false attribute_write=false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method that forwards its arguments to a call and super with ..." do
      let(:source) { <<~RUBY }
        def m(...)
          n(...)
          super(...)
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=true return_variable=#1 @1
                      block_parameter
                        parameter variable=#2
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                            variable_definition #2
                          body
                            call name=n safe_navigation=false forwarding=true attribute_write=false @2
                            super forwarding=true @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with break with a value and next without a value in a loop" do
      let(:source) { <<~RUBY }
        while A
          break 1
          next
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    while #1 begin_modifier=false @1
                      predicate
                        constant_read name=A qualified=false @1
                      statements
                        break target=#1 @2
                          value
                            integer value=1 @2
                        next target=#1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with return with a value in a method" do
      let(:source) { <<~RUBY }
        def m
          return 1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition #1 name=m kind=def forwarding=false return_variable=#2 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #2
                          body
                            return target=#1 @2
                              value
                                integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with break and return in a block in a method" do
      let(:source) { <<~RUBY }
        def m
          n do
            break
            return
          end
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition #1 name=m kind=def forwarding=false return_variable=#2 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #2
                          body
                            call name=n safe_navigation=false forwarding=false attribute_write=false @2
                              block
                                block #3 trailing_comma=false return_variable=#4 @2
                                  body
                                    scope @2
                                      variables
                                        variable_definition #4
                                      body
                                        break target=#3 @3
                                        return target=#1 @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with return in a lambda" do
      let(:source) { "-> { return }" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    lambda #1 return_variable=#2 @1
                      body
                        scope @1
                          variables
                            variable_definition #2
                          body
                            return target=#1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with return at the top level" do
      let(:source) { "return" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    return @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with begin with a rescue clause with a variable, else and ensure" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue StandardError => e
          retry
        else
          2
        ensure
          3
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self
                    variable_definition #1 name=e
                  body
                    begin #2 @1
                      statements
                        integer value=1 @2
                      rescue_clauses
                        rescue variable=#1 @3
                          exceptions
                            constant_read name=StandardError qualified=false @3
                          statements
                            retry target=#2 @4
                      else_clause
                        integer value=2 @6
                      ensure_clause
                        ensure @7
                          statements
                            integer value=3 @8
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a begin expression that rescues an exception" do
      let(:source) { "begin; 1; rescue; 2; #{ending}end" }

      let(:begin_text) { <<~TEXT.chomp }
        #{source_header}
                    begin @1
                      statements
                        integer value=1 @1
                      rescue_clauses
                        rescue @1
                          statements
                            integer value=2 @1
      TEXT

      context "without an else clause" do
        let(:ending) { "" }

        let(:expected_text) { "#{begin_text}\n" }

        it { is_expected.to eq(expected_text) }
      end

      context "with an empty else clause" do
        let(:ending) { "else; " }

        let(:expected_text) { <<~TEXT }
          #{begin_text}
                        else_clause
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with nil in the else clause" do
        let(:ending) { "else; nil; " }

        let(:expected_text) { <<~TEXT }
          #{begin_text}
                        else_clause
                          nil @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with an empty else clause before ensure" do
        let(:ending) { "else; ensure; 3; " }

        let(:expected_text) { <<~TEXT }
          #{begin_text}
                        else_clause
                        ensure_clause
                          ensure @1
                            statements
                              integer value=3 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with an empty ensure clause" do
      let(:source) { "begin; 1; ensure; end" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    begin @1
                      statements
                        integer value=1 @1
                      ensure_clause
                        ensure @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an empty else clause in a method body" do
      let(:source) { "def f; 1; rescue; 2; else; end" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=f kind=def forwarding=false return_variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                          body
                            begin @1
                              statements
                                integer value=1 @1
                              rescue_clauses
                                rescue @1
                                  statements
                                    integer value=2 @1
                              else_clause
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with begin with two rescue clauses" do
      let(:source) { <<~RUBY }
        begin
          1
        rescue A, B
          2
        rescue
          3
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    begin @1
                      statements
                        integer value=1 @2
                      rescue_clauses
                        rescue @3
                          exceptions
                            constant_read name=A qualified=false @3
                            constant_read name=B qualified=false @3
                          statements
                            integer value=2 @4
                        rescue @5
                          statements
                            integer value=3 @6
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a method whose body has a rescue clause" do
      let(:source) { <<~RUBY }
        def m
          1
        rescue
          2
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=false return_variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1
                          body
                            begin @1
                              statements
                                integer value=1 @2
                              rescue_clauses
                                rescue @3
                                  statements
                                    integer value=2 @4
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with begin without rescue or ensure as the value of an assignment" do
      let(:source) { <<~RUBY }
        x = begin
          1
          2
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header_with_x}
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @2
                        integer value=2 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a loop that tests its condition after its body" do
      let(:source) { <<~RUBY }
        begin
          1
        end while A
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    while begin_modifier=true @1
                      predicate
                        constant_read name=A qualified=false @3
                      statements
                        integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a rescue modifier" do
      let(:source) { "1 rescue 2" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    rescue_modifier @1
                      expression
                        integer value=1 @1
                      rescue_expression
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with parenthesized statements as the value of an assignment" do
      let(:source) { "x = (1; 2)" }

      let(:expected_text) { <<~TEXT }
        #{source_header_with_x}
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with parenthesized statements as an argument" do
      let(:source) { "m((1; 2))" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=false attribute_write=false @1
                      arguments
                        argument @1
                          value
                            statements @1
                              body
                                integer value=1 @1
                                integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
