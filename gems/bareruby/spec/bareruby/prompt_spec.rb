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
    subject { PseudoTerminal.capture2e(*command, stdin_data:).first }

    let(:script) { <<~RUBY }
      choices = [["host (try without a board)", "host"], ["example-board", "example-board"]]
      answer = BareRuby::Prompt.new.choose("Which machine do you use?", choices)
      puts "", "answer: \#{answer.inspect}"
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
  end

  describe "#ask" do
    subject { PseudoTerminal.capture2e(environment, *command, stdin_data:).first }

    let(:environment) { {} }
    let(:script) { <<~RUBY }
      answer = BareRuby::Prompt.new.ask(#{arguments})
      puts "", "answer: \#{answer.inspect}"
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
  end
end
