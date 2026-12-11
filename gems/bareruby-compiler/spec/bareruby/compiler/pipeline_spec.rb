# frozen_string_literal: true

require "tmpdir"

RSpec.describe BareRuby::Compiler::Pipeline do
  describe "#run" do
    subject { described_class.new("main.rb").run.result.inspect_text }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    context "with a program that assigns a local variable and passes it to a call" do
      let(:source) { <<~RUBY }
        x = 1
        puts x
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                    variable_definition #1 name=x type=Int32
                  body
                    write @1
                      target
                        local_variable_target variable=#1 @1
                      value
                        integer value=1 @1
                    call name=puts safe_navigation=false forwarding=false attribute_write=false @2
                      arguments
                        argument @2
                          value
                            local_variable_read variable=#1 type=Int32 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a program that calls a method unless a constant is truthy" do
      let(:source) { "puts 1 unless A" }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                  body
                    if @1
                      predicate
                        constant_read name=A qualified=false owners=[] @1
                      subsequent reachable=true
                        call name=puts safe_navigation=false forwarding=false attribute_write=false @1
                          arguments
                            argument @1
                              value
                                integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a program that branches on an undefined constant" do
      let(:source) { <<~RUBY }
        if A then b = 1 else c = 2 end
      RUBY

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition name=self type=Object
                    variable_definition #1 name=b type=Int32
                    variable_definition #2 name=c type=Int32
                  body
                    if @1
                      predicate
                        constant_read name=A qualified=false owners=[] @1
                      statements reachable=true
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
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
