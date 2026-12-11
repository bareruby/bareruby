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
            scope
              scope @1
                variables
                  variable_definition name=self
                body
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
                        constant_read name=A qualified=false @1
                      statements
                        integer value=1 @2
                      subsequent
                        integer value=2 @4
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
                    if @1
                      predicate
                        constant_read name=A qualified=false @1
                      statements
                        integer value=2 @4
                      subsequent
                        integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an unless without else" do
      let(:source) { <<~RUBY }
        unless A
          1
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    if @1
                      predicate
                        constant_read name=A qualified=false @1
                      subsequent
                        integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an unless in the body of an unless" do
      let(:source) { <<~RUBY }
        unless A
          unless B
            1
          end
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    if @1
                      predicate
                        constant_read name=A qualified=false @1
                      subsequent
                        if @2
                          predicate
                            constant_read name=B qualified=false @2
                          subsequent
                            integer value=1 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a modifier unless in a method body" do
      let(:source) { <<~RUBY }
        def m
          1 unless A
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
                            if @2
                              predicate
                                constant_read name=A qualified=false @2
                              subsequent
                                integer value=1 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a rescue modifier" do
      let(:source) { "1 rescue 2" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    begin @1
                      statements
                        integer value=1 @1
                      rescue_clauses
                        rescue @1
                          statements
                            integer value=2 @1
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
                      body
                        scope @1
                          variables
                            variable_definition name=self
                          body
                            call name=include safe_navigation=false forwarding=false attribute_write=false @1
                              arguments
                                argument @1
                                  value
                                    constant_read name=B qualified=false @1
                            constant_read name=C qualified=false @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to an attribute, to an index and to an attribute with safe navigation" do
      let(:source) { <<~RUBY }
        A.x = 1
        A[2] = 3
        A&.x = 4
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=x= safe_navigation=false forwarding=false attribute_write=true @1
                      receiver
                        constant_read name=A qualified=false @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
                    call name=[]= safe_navigation=false forwarding=false attribute_write=true @2
                      receiver
                        constant_read name=A qualified=false @2
                      arguments
                        argument @2
                          value
                            integer value=2 @2
                        argument @2
                          value
                            integer value=3 @2
                    call name=x= safe_navigation=true forwarding=false attribute_write=true @3
                      receiver
                        constant_read name=A qualified=false @3
                      arguments
                        argument @3
                          value
                            integer value=4 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with operator assignments to a local, an instance, a global, a class variable and constants" do
      let(:source) { <<~RUBY }
        a = 1
        a += 2
        @b -= 3
        $c *= 4
        @@d /= 5
        E %= 6
        F::G += 7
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
                    write @2
                      target
                        local_variable_target variable=#1 @2
                      value
                        call name=+ safe_navigation=false forwarding=false attribute_write=false @2
                          receiver
                            local_variable_read variable=#1 @2
                          arguments
                            argument @2
                              value
                                integer value=2 @2
                    write @3
                      target
                        instance_variable_target name=@b @3
                      value
                        call name=- safe_navigation=false forwarding=false attribute_write=false @3
                          receiver
                            instance_variable_read name=@b @3
                          arguments
                            argument @3
                              value
                                integer value=3 @3
                    write @4
                      target
                        global_variable_target name=$c @4
                      value
                        call name=* safe_navigation=false forwarding=false attribute_write=false @4
                          receiver
                            global_variable_read name=$c @4
                          arguments
                            argument @4
                              value
                                integer value=4 @4
                    write @5
                      target
                        class_variable_target name=@@d @5
                      value
                        call name=/ safe_navigation=false forwarding=false attribute_write=false @5
                          receiver
                            class_variable_read name=@@d @5
                          arguments
                            argument @5
                              value
                                integer value=5 @5
                    write @6
                      target
                        constant_target name=E qualified=false @6
                      value
                        call name=% safe_navigation=false forwarding=false attribute_write=false @6
                          receiver
                            constant_read name=E qualified=false @6
                          arguments
                            argument @6
                              value
                                integer value=6 @6
                    write @7
                      target
                        constant_target name=G qualified=true @7
                          receiver
                            constant_read name=F qualified=false @7
                      value
                        call name=+ safe_navigation=false forwarding=false attribute_write=false @7
                          receiver
                            constant_read name=G qualified=true @7
                              receiver
                                constant_read name=F qualified=false @7
                          arguments
                            argument @7
                              value
                                integer value=7 @7
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with operator assignments to an attribute, to an attribute with safe navigation and to an index" do
      let(:source) { <<~RUBY }
        A.x += 1
        A&.y -= 2
        A[3] *= 4
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self
                    variable_definition #1
                    variable_definition #2
                    variable_definition #3
                    variable_definition #4
                  body
                    statements @1
                      body
                        write @1
                          target
                            local_variable_target variable=#1 @1
                          value
                            constant_read name=A qualified=false @1
                        call name=x= safe_navigation=false forwarding=false attribute_write=true @1
                          receiver
                            local_variable_read variable=#1 @1
                          arguments
                            argument @1
                              value
                                call name=+ safe_navigation=false forwarding=false attribute_write=false @1
                                  receiver
                                    call name=x safe_navigation=false forwarding=false attribute_write=false @1
                                      receiver
                                        local_variable_read variable=#1 @1
                                  arguments
                                    argument @1
                                      value
                                        integer value=1 @1
                    statements @2
                      body
                        write @2
                          target
                            local_variable_target variable=#2 @2
                          value
                            constant_read name=A qualified=false @2
                        call name=y= safe_navigation=true forwarding=false attribute_write=true @2
                          receiver
                            local_variable_read variable=#2 @2
                          arguments
                            argument @2
                              value
                                call name=- safe_navigation=false forwarding=false attribute_write=false @2
                                  receiver
                                    call name=y safe_navigation=false forwarding=false attribute_write=false @2
                                      receiver
                                        local_variable_read variable=#2 @2
                                  arguments
                                    argument @2
                                      value
                                        integer value=2 @2
                    statements @3
                      body
                        write @3
                          target
                            local_variable_target variable=#3 @3
                          value
                            constant_read name=A qualified=false @3
                        write @3
                          target
                            local_variable_target variable=#4 @3
                          value
                            integer value=3 @3
                        call name=[]= safe_navigation=false forwarding=false attribute_write=true @3
                          receiver
                            local_variable_read variable=#3 @3
                          arguments
                            argument @3
                              value
                                local_variable_read variable=#4 @3
                            argument @3
                              value
                                call name=* safe_navigation=false forwarding=false attribute_write=false @3
                                  receiver
                                    call name=[] safe_navigation=false forwarding=false attribute_write=false @3
                                      receiver
                                        local_variable_read variable=#3 @3
                                      arguments
                                        argument @3
                                          value
                                            local_variable_read variable=#4 @3
                                  arguments
                                    argument @3
                                      value
                                        integer value=4 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an operator assignment to an attribute in the default value of a parameter" do
      let(:source) { "def m(a = (A.x += 1)) = a\n" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=m kind=def forwarding=false return_variable=#2 @1
                      positional_parameters
                        parameter variable=#1 @1
                          value
                            statements @1
                              body
                                write @1
                                  target
                                    local_variable_target variable=#3 @1
                                  value
                                    constant_read name=A qualified=false @1
                                call name=x= safe_navigation=false forwarding=false attribute_write=true @1
                                  receiver
                                    local_variable_read variable=#3 @1
                                  arguments
                                    argument @1
                                      value
                                        call name=+ safe_navigation=false forwarding=false attribute_write=false @1
                                          receiver
                                            call name=x safe_navigation=false forwarding=false attribute_write=false @1
                                              receiver
                                                local_variable_read variable=#3 @1
                                          arguments
                                            argument @1
                                              value
                                                integer value=1 @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                            variable_definition #1 name=a
                            variable_definition #2
                            variable_definition #3
                          body
                            local_variable_read variable=#1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with logical assignments to a local, an instance, a global, a class variable and a constant" do
      let(:source) { <<~RUBY }
        a ||= 1
        @b &&= 2
        $c ||= 3
        D ||= 4
        @@e &&= 5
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
                    or @1
                      left
                        local_variable_read variable=#1 @1
                      right
                        write @1
                          target
                            local_variable_target variable=#1 @1
                          value
                            integer value=1 @1
                    and @2
                      left
                        instance_variable_read name=@b @2
                      right
                        write @2
                          target
                            instance_variable_target name=@b @2
                          value
                            integer value=2 @2
                    or @3
                      left
                        global_variable_read name=$c @3
                      right
                        write @3
                          target
                            global_variable_target name=$c @3
                          value
                            integer value=3 @3
                    or_write @4
                      target
                        constant_target name=D qualified=false @4
                      value
                        integer value=4 @4
                    and_write @5
                      target
                        class_variable_target name=@@e @5
                      value
                        integer value=5 @5
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with logical assignments to an attribute, to an attribute with safe navigation and to an index" do
      let(:source) { <<~RUBY }
        A.x ||= 1
        A&.y &&= 2
        A[3] ||= 4
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self
                    variable_definition #1
                    variable_definition #2
                    variable_definition #3
                    variable_definition #4
                  body
                    statements @1
                      body
                        write @1
                          target
                            local_variable_target variable=#1 @1
                          value
                            constant_read name=A qualified=false @1
                        or @1
                          left
                            call name=x safe_navigation=false forwarding=false attribute_write=false @1
                              receiver
                                local_variable_read variable=#1 @1
                          right
                            call name=x= safe_navigation=false forwarding=false attribute_write=true @1
                              receiver
                                local_variable_read variable=#1 @1
                              arguments
                                argument @1
                                  value
                                    integer value=1 @1
                    statements @2
                      body
                        write @2
                          target
                            local_variable_target variable=#2 @2
                          value
                            constant_read name=A qualified=false @2
                        and @2
                          left
                            call name=y safe_navigation=true forwarding=false attribute_write=false @2
                              receiver
                                local_variable_read variable=#2 @2
                          right
                            call name=y= safe_navigation=true forwarding=false attribute_write=true @2
                              receiver
                                local_variable_read variable=#2 @2
                              arguments
                                argument @2
                                  value
                                    integer value=2 @2
                    statements @3
                      body
                        write @3
                          target
                            local_variable_target variable=#3 @3
                          value
                            constant_read name=A qualified=false @3
                        write @3
                          target
                            local_variable_target variable=#4 @3
                          value
                            integer value=3 @3
                        or @3
                          left
                            call name=[] safe_navigation=false forwarding=false attribute_write=false @3
                              receiver
                                local_variable_read variable=#3 @3
                              arguments
                                argument @3
                                  value
                                    local_variable_read variable=#4 @3
                          right
                            call name=[]= safe_navigation=false forwarding=false attribute_write=true @3
                              receiver
                                local_variable_read variable=#3 @3
                              arguments
                                argument @3
                                  value
                                    local_variable_read variable=#4 @3
                                argument @3
                                  value
                                    integer value=4 @3
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a class without a superclass" do
      let(:source) { <<~RUBY }
        class A
          C
        end
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class @1
                      constant_path
                        constant_read name=A qualified=false @1
                      body
                        scope @1
                          variables
                            variable_definition name=self
                          body
                            constant_read name=C qualified=false @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
