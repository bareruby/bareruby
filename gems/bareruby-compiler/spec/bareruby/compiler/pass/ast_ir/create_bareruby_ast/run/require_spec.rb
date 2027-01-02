# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST do
  include BrastTree

  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before do
    %w[led.rb led_write.rb].each { File.write(it, "1\n") }
    File.write("main.rb", source)
  end

  let(:libraries) { { "led" => %w[led.rb led_write.rb] } }
  let(:inputs) { compile_context("main.rb", libraries:) }

  describe "#run" do
    subject(:statements) { scope_statements.map { it[:fields][:path] || it[:kind] } }

    let(:tree) { described_class.new(inputs).run.result.to_tree }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope_statements) { children(children(program, :scope).fetch(0), :body) }

    context "with a require between two statements" do
      let(:source) { <<~RUBY }
        "before"
        require "led"
        :after
      RUBY

      it { is_expected.to eq([:string, "led.rb", "led_write.rb", :symbol]) }
    end

    context "with a second require of the same name" do
      let(:source) { <<~RUBY }
        require "led"
        require "led"
        :after
      RUBY

      it { is_expected.to eq(["led.rb", "led_write.rb", :symbol]) }
    end

    context "with a require in a library" do
      let(:libraries) { { "led" => %w[led.rb], "board" => %w[board.rb] } }
      let(:source) { <<~RUBY }
        require "board"
        require "led"
      RUBY

      let(:board_statements) { children(children(scope_statements.fetch(0), :scope).fetch(0), :body) }

      before { File.write("board.rb", "require \"led\"\n") }

      it { expect(board_statements.map { it[:fields][:path] }).to eq(%w[led.rb]) }
      it { expect(statements.grep(String)).to eq(%w[board.rb]) }
    end

    context "with two libraries that require each other" do
      let(:libraries) { { "led" => %w[led.rb], "board" => %w[board.rb] } }
      let(:source) { "require \"board\"\n" }

      before do
        File.write("board.rb", "require \"led\"\n")
        File.write("led.rb", "require \"board\"\n")
      end

      it { is_expected.to eq(%w[board.rb]) }
    end
  end

  describe "#run that stops" do
    subject(:run) { described_class.new(inputs).run }

    context "with a name that the libraries do not have" do
      let(:source) { <<~RUBY }
        1
        require "gpio"
      RUBY

      let(:message) { "main.rb:2: cannot load such file -- gpio" }

      it { expect { run }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with a name that is not a string literal" do
      let(:source) { <<~RUBY }
        name = "led"
        require name
      RUBY

      let(:message) { "main.rb:2: the argument of require is not a string literal" }

      it { expect { run }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with a name that embeds an expression" do
      let(:source) { "require \"\#{1}ed\"\n" }
      let(:message) { "main.rb:1: the argument of require is not a string literal" }

      it { expect { run }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with a syntax error in a library" do
      let(:source) { "require \"led\"\n" }

      before { File.write("led_write.rb", "1\n)\n") }

      it { expect { run }.to raise_error(BareRuby::Compiler::Error, /\Aled_write.rb:2: /) }
    end
  end
end
