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
