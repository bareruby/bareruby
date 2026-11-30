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
              statements
                write @1
                  target
                    local_variable_target name=x depth=0 @1
                  value
                    integer value=1 @1
                call name=puts safe_navigation=false forwarding=false @2
                  arguments
                    local_variable_read name=x depth=0 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a program that calls a method unless a constant is truthy" do
      let(:source) { "puts 1 unless A" }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              statements
                if @1
                  predicate
                    variable_read name=A qualified=false @1
                  subsequent
                    call name=puts safe_navigation=false forwarding=false @1
                      arguments
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
