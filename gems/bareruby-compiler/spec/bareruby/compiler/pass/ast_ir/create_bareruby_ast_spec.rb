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
            statements
    TEXT

    context "with an empty source" do
      let(:source) { "" }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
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
        #{source_header}
                write @1
                  target
                    local_variable_target name=x depth=0 @1
                  value
                    integer value=1 @1
                local_variable_read name=x depth=0 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with assignments to two local variables" do
      let(:source) { <<~RUBY }
        x = 1
        y = x
      RUBY

      let(:expected_text) { <<~TEXT }
        #{source_header}
                write @1
                  target
                    local_variable_target name=x depth=0 @1
                  value
                    integer value=1 @1
                write @2
                  target
                    local_variable_target name=y depth=0 @2
                  value
                    local_variable_read name=x depth=0 @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an operator assignment to a local variable" do
      let(:source) { "x += 1" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                call_write binary_operator=+ @1
                  target
                    local_variable_target name=x depth=0 @1
                  value
                    integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an or-assignment to a local variable" do
      let(:source) { "x ||= 1" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                or_write @1
                  target
                    local_variable_target name=x depth=0 @1
                  value
                    integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an and-assignment to a local variable" do
      let(:source) { "x &&= 1" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                and_write @1
                  target
                    local_variable_target name=x depth=0 @1
                  value
                    integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call without a receiver or arguments" do
      let(:source) { "m" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                call name=m safe_navigation=false forwarding=false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with positional arguments" do
      let(:source) { "m 1, 2" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                call name=m safe_navigation=false forwarding=false @1
                  arguments
                    integer value=1 @1
                    integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with a receiver" do
      let(:source) { "1.m(2)" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                call name=m safe_navigation=false forwarding=false @1
                  receiver
                    integer value=1 @1
                  arguments
                    integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a binary operator" do
      let(:source) { "1 + 2" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                call name=+ safe_navigation=false forwarding=false @1
                  receiver
                    integer value=1 @1
                  arguments
                    integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a safe navigation call" do
      let(:source) { "1&.m" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                call name=m safe_navigation=true forwarding=false @1
                  receiver
                    integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call with a positional and a keyword argument" do
      let(:source) { "m(1, a: 2)" }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                call name=m safe_navigation=false forwarding=false @1
                  arguments
                    integer value=1 @1
                  keyword_arguments
                    keyword_argument name=a @1
                      value
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
