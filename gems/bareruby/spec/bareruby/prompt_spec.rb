# frozen_string_literal: true

require "bareruby/prompt"
require "support/pseudo_terminal"

RSpec.describe BareRuby::Prompt do
  let(:lib_directory) { File.expand_path("../../lib", __dir__) }
  let(:command) { [RbConfig.ruby, "-I", lib_directory, "-r", "bareruby", "-r", "bareruby/prompt", "-e", script] }

  describe "#terminal?" do
    subject { PseudoTerminal.capture2e(*command, **options).first }

    let(:script) { "$stderr.print BareRuby::Prompt.new.terminal?" }

    context "with a terminal" do
      let(:options) { {} }

      it { is_expected.to eq("true") }
    end

    context "with a standard input that is not a terminal" do
      let(:options) { { in: File::NULL } }

      it { is_expected.to eq("false") }
    end

    context "with a standard output that is not a terminal" do
      let(:options) { { out: File::NULL } }

      it { is_expected.to eq("false") }
    end
  end

  describe "#choose" do
    subject { PseudoTerminal.capture2e(*command, stdin_data:, **options).first }

    let(:options) { {} }
    let(:script) { <<~RUBY }
      begin
        choices = [["host (try without a board)", "host"], ["example-board", "example-board"]]
        answer = BareRuby::Prompt.new.choose("Which machine do you use?", choices)
        puts "", "answer: \#{answer.inspect}"
      rescue BareRuby::Error => e
        puts "error: \#{e.message}"
      end
    RUBY
    let(:question) { <<~TEXT.chomp }
      Which machine do you use?
        1. host (try without a board)
        2. example-board
      Enter a number:#{" "}
    TEXT

    context "with the number of a choice" do
      let(:stdin_data) { "1\n" }

      it { is_expected.to eq("#{question}\nanswer: \"host\"\n") }
    end

    context "with a number that no choice has before the number of a choice" do
      let(:stdin_data) { "0\n3\n2\n" }

      it { is_expected.to eq("#{question * 3}\nanswer: \"example-board\"\n") }
    end

    context "with the text of a choice before the number of a choice" do
      let(:stdin_data) { "example-board\n2\n" }

      it { is_expected.to eq("#{question * 2}\nanswer: \"example-board\"\n") }
    end

    context "with an empty line before the number of a choice" do
      let(:stdin_data) { "\n2\n" }

      it { is_expected.to eq("#{question * 2}\nanswer: \"example-board\"\n") }
    end

    context "with an input that ends before the number of a choice" do
      let(:stdin_data) { "3\n" }

      let(:expected_text) { <<~TEXT }
        #{question * 2}
        error: the input ended before the answer to "Which machine do you use?"
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a standard input that is not a terminal" do
      let(:options) { { in: File::NULL } }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        error: cannot ask "Which machine do you use?" because the input or the output is not a terminal
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end

  describe "#ask" do
    subject { PseudoTerminal.capture2e(environment, *command, stdin_data:, **options).first }

    let(:options) { {} }
    let(:environment) { {} }
    let(:script) { <<~RUBY }
      begin
        answer = BareRuby::Prompt.new.ask(#{arguments})
        puts "", "answer: \#{answer.inspect}"
      rescue BareRuby::Error => e
        puts "error: \#{e.message}"
      end
    RUBY

    context "with a text between spaces" do
      let(:arguments) { '"Name of the target"' }
      let(:stdin_data) { "  blink \n" }

      it { is_expected.to eq("Name of the target: \nanswer: \"blink\"\n") }
    end

    context "with an empty line before a text" do
      let(:arguments) { '"Name of the target"' }
      let(:stdin_data) { "\nblink\n" }

      it { is_expected.to eq("Name of the target: Name of the target: \nanswer: \"blink\"\n") }
    end

    context "with a default and a text" do
      let(:arguments) { '"File to run", default: "app/main.rb"' }
      let(:stdin_data) { "app/blink.rb\n" }

      it { is_expected.to eq("File to run [app/main.rb]: \nanswer: \"app/blink.rb\"\n") }
    end

    context "with a default and an empty line" do
      let(:arguments) { '"File to run", default: "app/main.rb"' }
      let(:stdin_data) { "\n" }

      it { is_expected.to eq("File to run [app/main.rb]: \nanswer: \"app/main.rb\"\n") }
    end

    context "with a text that is not ASCII in the C locale" do
      let(:environment) { { "LC_ALL" => "C" } }
      let(:arguments) { '"File to run"' }
      let(:stdin_data) { "app/光.rb\n" }

      it { is_expected.to eq("File to run: \nanswer: \"app/\\u5149.rb\"\n") }
    end

    context "with an input that ends before a text" do
      let(:arguments) { '"File to run", default: "app/main.rb"' }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        File to run [app/main.rb]:#{" "}
        error: the input ended before the answer to "File to run"
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a standard input that is not a terminal" do
      let(:options) { { in: File::NULL } }
      let(:arguments) { '"File to run", default: "app/main.rb"' }
      let(:stdin_data) { "" }

      let(:expected_text) { <<~TEXT }
        error: cannot ask "File to run" because the input or the output is not a terminal
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
