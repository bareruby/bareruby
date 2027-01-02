# frozen_string_literal: true

require "fileutils"
require "tmpdir"
require_relative "../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST do
  include BrastTree

  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before do
    FileUtils.mkdir_p("app/parts")
    File.write("app/parts/led.rb", led)
    File.write("app/pin.rb", "1\n")
    File.write("app/main.rb", source)
  end

  let(:led) { "2\n" }
  let(:directory) { File.join(Dir.pwd, "app") }
  let(:libraries) { {} }
  let(:inputs) { compile_context("app/main.rb", libraries:) }

  describe "#run" do
    subject(:statements) { scope_statements.map { it[:fields][:path] || it[:kind] } }

    let(:tree) { described_class.new(inputs).run.result.to_tree }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope_statements) { children(children(program, :scope).fetch(0), :body) }

    context "with a require_relative between two statements" do
      let(:source) { <<~RUBY }
        "before"
        require_relative "parts/led"
        :after
      RUBY

      it { is_expected.to eq([:string, File.join(directory, "parts/led.rb"), :symbol]) }
    end

    context "with the extension in the name" do
      let(:source) { "require_relative \"pin.rb\"\n" }

      it { is_expected.to eq([File.join(directory, "pin.rb")]) }
    end

    context "with two names for the same file" do
      let(:source) { <<~RUBY }
        require_relative "pin"
        require_relative "./parts/../pin.rb"
        :after
      RUBY

      it { is_expected.to eq([File.join(directory, "pin.rb"), :symbol]) }
    end

    context "with a file that a library has already read" do
      let(:libraries) { { "pin" => [File.join(directory, "pin.rb")] } }
      let(:source) { <<~RUBY }
        require "pin"
        require_relative "pin"
        :after
      RUBY

      it { is_expected.to eq([File.join(directory, "pin.rb"), :symbol]) }
    end

    context "with a require_relative in a file of another directory" do
      let(:led) { "require_relative \"../pin\"\n" }
      let(:source) { "require_relative \"parts/led\"\n" }

      let(:led_statements) { children(children(scope_statements.fetch(0), :scope).fetch(0), :body) }

      it { expect(led_statements.map { it[:fields][:path] }).to eq([File.join(directory, "pin.rb")]) }
    end
  end

  describe "#run that stops" do
    subject(:run) { described_class.new(inputs).run }

    context "with a name of no file" do
      let(:source) { <<~RUBY }
        1
        require_relative "gpio"
      RUBY

      let(:message) { "app/main.rb:2: cannot load such file -- #{File.join(directory, "gpio")}" }

      it { expect { run }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with a name of a directory" do
      let(:source) { "require_relative \"parts\"\n" }
      let(:message) { "app/main.rb:1: cannot load such file -- #{File.join(directory, "parts")}" }

      it { expect { run }.to raise_error(BareRuby::Compiler::Error, message) }
    end

    context "with a name that is not a string literal" do
      let(:source) { <<~RUBY }
        name = "pin"
        require_relative name
      RUBY

      let(:message) { "app/main.rb:2: the argument of require_relative is not a string literal" }

      it { expect { run }.to raise_error(BareRuby::Compiler::Error, message) }
    end
  end
end
