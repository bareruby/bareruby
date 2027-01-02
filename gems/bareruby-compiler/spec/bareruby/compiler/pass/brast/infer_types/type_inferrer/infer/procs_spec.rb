# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before { File.write("main.rb", source) }
  before { described_class.new(root, definitions).infer }

  let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
  let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
  let(:root) { bareruby_ast.root }
  let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

  describe "#infer" do
    subject(:dump) { bareruby_ast.dump }

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/procs" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with Procs that their calls pass arguments of different types" do
      let(:fixture) { "procs_whose_calls_pass_different_types" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that calls the Procs it receives" do
      let(:fixture) { "method_that_calls_procs_it_receives" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with two blocks of the same type that a method returns and calls pass different arguments" do
      let(:fixture) { "returned_blocks_whose_calls_pass_different_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Procs that proc makes from blocks and a proc without a block" do
      let(:fixture) { "procs_that_proc_makes_and_proc_without_block" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with calls that pass a Proc, nil and a received block with &" do
      let(:fixture) { "calls_that_pass_proc_nil_and_received_block_as_block_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Procs that read and assign local variables outside them after they are made" do
      let(:fixture) { "procs_that_use_local_variables_outside_them" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a block of proc that breaks" do
      let(:fixture) { "block_of_proc_that_breaks" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with block_given? in a method called with and without a block" do
      let(:fixture) { "block_given_in_method_called_with_and_without_block" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a Proc whose calls pass nil to its keyword, omit it and pass an unknown keyword" do
      let(:fixture) { "proc_whose_calls_pass_nil_to_keyword_omit_it_and_pass_unknown_keyword" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a return and a break that may run after their calls end and ones that run inside them" do
      let(:fixture) { "return_and_break_that_may_run_after_their_calls_end" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  describe "#infer read by to_tree" do
    include BrastTree

    subject(:tree) { bareruby_ast.to_tree }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:variable_definitions) { children(scope, :variables) }

    context "with a yield to a variable that holds blocks returning different types" do
      let(:source) { <<~RUBY }
        #{prelude}def keep(&b) = b
        def give = yield
        k = keep { 1 }
        k = keep { nil } if true
        k = keep { Primitive.raise_exception(Exception) } if true
        a = give(&k)
        b = give { 2 }
      RUBY

      let(:yields) { nodes_of_kind(tree, :yield).map { it[:fields] } }

      it { expect(yields.map { it.fetch(:callees).size }).to contain_exactly(3, 1) }
      it { expect(yields.map { it.fetch(:type) }).to contain_exactly(:Int32?, :Int32) }
    end

    context "with a variable that a loop reads before it assigns another Proc that returns an array" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = proc { [1] }
        while true
          b = f.call
          f = proc { [2] }
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[() -> Array[Int32]]", :"Array[Int32]"]) }
    end

    context "with a variable that a retry reads before it assigns another Proc that returns an array" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
          def initialize = nil
        end
        f = proc { [1] }
        begin
          b = f.call
          f = proc { [2] }
          Primitive.raise_exception(Exception)
        rescue Exception
          retry
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[() -> Array[Int32]]", :"Array[Int32]"]) }
    end

    context "with a variable that a loop reads before it assigns another Proc that takes arrays" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = proc { |x, k:| 1 }
        while true
          b = f.call([1], k: [1.5])
          f = proc { |x, k:| 2 }
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[(Array[Int32], k: Array[Float]) -> Int32]", :Int32]) }
    end

    context "with a variable that a loop reads before it assigns another Proc that returns a Proc" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = proc { proc { 1 } }
        while true
          b = f.call
          f = proc { proc { 2 } }
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[() -> Proc[() -> Int32]]", :"Proc[() -> Int32]"]) }
    end

    context "with a variable that takes Procs returning arrays of different elements and is not called" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = nil
        p = proc { [1] }
        q = proc { [3_000_000_000] }
        x = p.call
        r = proc { |a, b| a }.call(x)
        f = p
        f = q
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }
      let(:proc_type) { :"Proc[() -> Array[Int64]]" }

      it { expect(types).to match([:"#{proc_type}?", proc_type, proc_type, :"Array[Int64]", :Int64?]) }
    end

    context "with Procs that no call runs" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Array
          def [](i) = Primitive.array_element(i)
        end
        def keep(&b) = b
        f = proc { |x| x }
        g = ->(x, k:) { 1 }
        h = keep { |x| ->(y) { x } }
        i = proc { unknown }
        j = [->(x) { x }]
        k = j[0]
        $f = ->(x) { x }
        l = $f
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }
      let(:proc_type) { :"Proc[(never) -> never]" }
      let(:keyword_type) { :"Proc[(never, k: never) -> Int32]" }
      let(:nested_type) { :"Proc[(never) -> #{proc_type}]" }
      let(:kept_types) { [:"Array[#{proc_type}]", :"#{proc_type}?", proc_type] }

      it { expect(types).to match([proc_type, keyword_type, nested_type, :"Proc[() -> never]", *kept_types]) }
    end

    context "with Procs that take none of the arguments of their calls" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = ->(x) { x }
        f.call(1, 2)
        g = proc { |x| x }
        g.call(1, k: 2)
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[(never) -> never]", :"Proc[(never) -> never]"]) }
    end

    context "with a Proc that only a block that no call runs calls" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = ->(x) { x }
        g = ->(y) { f.call(y) }
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(types).to match([:"Proc[(never) -> never]", :"Proc[(never) -> never]"]) }
    end

    context "with a Proc that no call runs and that assigns arrays of its parameter to variables outside it" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def []=(i, v)
            Primitive.array_store(i, v)
          end
        end
        a = nil
        b = [nil]
        f = ->(x) do
          a = [x]
          b[0] = [[x]]
          [x]
        end
      RUBY

      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }
      let(:array_types) { [:"Array[never]?", :"Array[Array[Array[never]]?]"] }

      it { expect(types).to match([*array_types, :"Proc[(never) -> Array[never]]"]) }
    end

    context "with calls that pass and omit the block of a lambda and a proc that take a block parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = ->(x, &b) { b }
        f.call(1)
        f.call(1) { |v| v }
        g = proc { |x, &b| b }
        g.call(1) { |v| 2.5 }
        h = ->(&b) { b }
        h.call
        i = ->(x, &b) { b }
        i.call(1, 2) { |v| 2.5 }
        i.call(1)
      RUBY

      let(:literals) { nodes_of_kind(tree, :lambda) + nodes_of_kind(tree, :block) }
      let(:taking) { literals.select { children(it, :block_parameter).any? } }
      let(:reads) { taking.map { nodes_of_kind(it, :local_variable_read).fetch(0) } }
      let(:types) { [:"Proc[(never) -> never]?", :nil, :nil, :"Proc[(never) -> Float]"] }

      it { expect(reads.map { it[:fields].fetch(:type) }).to eq(types) }
    end

    context "with a lambda that calls the block of its calls" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        f = ->(x, &b) { b ? b.call(x) : nil }
        y = f.call(1)
        z = f.call(1) { |v| 2.5 }
      RUBY

      let(:block) { nodes_of_kind(tree, :block).fetch(0) }
      let(:block_types) { children(children(block, :body).fetch(0), :variables).map { it[:fields].fetch(:type) } }
      let(:types) { variable_definitions.drop(1).map { it[:fields].fetch(:type) } }

      it { expect(block_types).to eq(%i[Int32 Float]) }
      it { expect(types).to match([:"Proc[(Int32) -> Float?]", :Float?, :Float?]) }
    end
  end
end
