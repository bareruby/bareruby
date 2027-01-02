# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  include BrastTree

  describe "#infer" do
    subject(:tree) { bareruby_ast.to_tree }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }

    context "with an else value followed by an assignment in ensure" do
      let(:source) { <<~RUBY }
        value = begin
          1
        rescue
          :rescued
        else
          "value"
        ensure
          count = 1
        end
        value
        count
      RUBY

      let(:program) { children(tree, :programs).first }
      let(:scope) { children(program, :scope).first }
      let(:variables) { children(scope, :variables) }
      let(:reads) { children(scope, :body).last(2) }
      let(:value) { variables.find { it[:fields][:name] == :value } }
      let(:count) { variables.find { it[:fields][:name] == :count } }

      it do
        expect(reads.size).to eq(2)
        expect(reads.fetch(0)[:kind]).to eq(:local_variable_read)
        expect(reads.fetch(1)[:kind]).to eq(:local_variable_read)
        expect(reads.fetch(0)[:line]).to eql(10)
        expect(reads.fetch(1)[:line]).to eql(11)
        expect(reads.first[:fields].size).to eq(3)
        expect(reads.first[:fields].fetch(:variable)).to eql(value.fetch(:id))
        expect(reads.first[:fields].fetch(:type)).to eq(:String)
        expect(reads.last[:fields].size).to eq(3)
        expect(reads.last[:fields].fetch(:variable)).to eql(count.fetch(:id))
        expect(reads.last[:fields].fetch(:type)).to eq(:Int32)
      end
    end

    context "with an uncaught exception passing through an inner ensure" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        begin
          begin
            Primitive.raise_exception(CleanupError)
          ensure
            cleaned = 1
          end
        rescue CleanupError
          cleaned
        end
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }
      let(:read) { reads.find { it.fetch(:line) == 17 } }
      let(:variables) { nodes_of_kind(tree, :variable_definition) }
      let(:definition) { variables.find { it[:fields][:name] == :cleaned } }

      it do
        expect(read.fetch(:fields).fetch(:type)).to eq(:Int32)
        expect(read.fetch(:fields).fetch(:variable)).to eql(definition.fetch(:id))
      end
    end

    context "with two rescue classes read by the same ensure" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception; end
        class FirstError < CleanupError
          def cleanup = 1
        end
        class SecondError < CleanupError
          def cleanup = "second"
        end
        def run(flag)
          begin
            if flag
              Primitive.raise_exception(FirstError)
            else
              Primitive.raise_exception(SecondError)
            end
          rescue CleanupError => e
            nil
          ensure
            e.cleanup
          end
        end
        run(true)
      RUBY

      let(:calls) { nodes_of_kind(tree, :call).select { it[:line] == 25 && it[:fields][:name] == :cleanup } }
      let(:callees) { calls.filter_map { it[:fields].fetch(:callee) } }
      let(:cleanup_methods) { nodes_of_kind(tree, :method_definition).select { it[:fields][:name] == :cleanup } }
      let(:first_cleanup) { cleanup_methods.find { it[:line] == 10 } }
      let(:second_cleanup) { cleanup_methods.find { it[:line] == 13 } }

      it do
        expect(callees).to contain_exactly(first_cleanup.fetch(:id), second_cleanup.fetch(:id))
      end
    end

    context "with two calls that raise the same class before and after an assignment that ensure reads" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class NoMethodError < Exception
        end
        class Boom < Exception
        end
        class Integer
          def one = 1
        end
        def fail_with(a)
          Primitive.raise_exception(Boom) if a
          1
        end
        def run(a)
          x = nil
          fail_with(a)
          x = 1
          fail_with(a)
        ensure
          x.one
        end
        c = true
        run(c)
      RUBY

      let(:clauses) { nodes_of_kind(tree, :ensure) }
      let(:ways) { clauses.map { it[:fields].values_at(:kind, :exception_class) } }
      let(:calls) { clauses.map { children(it, :statements).fetch(0) } }
      let(:receivers) { calls.map { children(it, :receiver).fetch(0) } }

      it { expect(ways).to match([%i[exception Boom], [:normal, nil]]) }
      it { expect(receivers.map { it[:fields].fetch(:type) }).to eq(%i[Int32? Int32]) }
      it { expect(calls.map { it[:fields].fetch(:failure_class) }).to eq([nil, nil]) }
      it { expect(calls.map { it[:fields].fetch(:nil_failure_class) }).to eq([:NoMethodError, nil]) }
    end

    context "with two calls that raise the same class in the body, in a rescue clause and in the else clause" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class Boom < Exception
        end
        class Other < Exception
        end
        def boom(a)
          Primitive.raise_exception(Boom) if a
          1
        end
        def other(a)
          Primitive.raise_exception(Other) if a
          1
        end
        def run(a)
          boom(a)
          other(a)
          other(a)
        rescue Boom => e
          Primitive.raise_exception(e) if a
          Primitive.raise_exception(e)
        else
          other(a)
          other(a)
        ensure
          2
        end
        c = true
        run(c)
      RUBY

      let(:raises) { nodes_of_kind(tree, :call) + nodes_of_kind(tree, :raise_exception) }
      let(:lines) { raises.to_h { [it.fetch(:id), it.fetch(:line)] } }
      let(:clauses) { nodes_of_kind(tree, :ensure).select { it[:fields].fetch(:kind) == :exception } }
      let(:ways) { clauses.map { [it[:fields].fetch(:exception_class), lines.fetch(it[:fields].fetch(:source))] } }
      let(:rescue_node) { nodes_of_kind(tree, :rescue).fetch(0) }
      let(:rescue_clauses) { children(rescue_node, :ensure_clauses) }

      it { expect(ways).to contain_exactly([:Other, 22], [:Other, 28], [:Boom, 25]) }
      it { expect(rescue_clauses.map { it[:fields].fetch(:exception_class) }).to eq([:Boom]) }
    end

    context "with a return from the program through an ensure clause" do
      let(:source) { <<~RUBY }
        #{prelude}c = true
        x = nil
        begin
          x = 1
          return if c
          x = nil
        ensure
          x
        end
      RUBY

      let(:clauses) { nodes_of_kind(tree, :ensure) }
      let(:return_node) { nodes_of_kind(tree, :return).fetch(0) }
      let(:way) { clauses.find { it[:fields].fetch(:kind) == :return } }

      it { expect(clauses.map { it[:fields].fetch(:kind) }).to contain_exactly(:return, :normal) }
      it { expect(way[:fields].fetch(:source)).to eql(return_node.fetch(:id)) }
      it { expect(way[:fields].fetch(:target)).to be_nil }
      it { expect(children(way, :statements).fetch(0)[:fields].fetch(:type)).to eq(:Int32) }
    end

    context "with a return in ensure replacing the pending return" do
      let(:source) { <<~RUBY }
        #{prelude}def run
          begin
            return "pending"
          ensure
            return 1
          end
        end
        value = run
        value
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }
      let(:read) { reads.find { it.fetch(:line) == 13 } }
      let(:variables) { nodes_of_kind(tree, :variable_definition) }
      let(:definition) { variables.find { it[:fields][:name] == :value } }

      it do
        expect(read.fetch(:fields).fetch(:type)).to eq(:Int32)
        expect(read.fetch(:fields).fetch(:variable)).to eql(definition.fetch(:id))
      end
    end

    context "with a retry that runs an inner ensure before the next trial" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class RetryError < Exception
        end
        count = nil
        begin
          count
          Primitive.raise_exception(RetryError)
        rescue RetryError
          begin
            retry
          ensure
            count = 1
          end
        end
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }
      let(:read) { reads.find { it.fetch(:line) == 12 } }
      let(:variables) { nodes_of_kind(tree, :variable_definition) }
      let(:definition) { variables.find { it[:fields][:name] == :count } }

      it do
        expect(read.fetch(:fields).fetch(:type)).to eq(:Int32?)
        expect(read.fetch(:fields).fetch(:variable)).to eql(definition.fetch(:id))
      end
    end

    context "with a new exception in ensure while a different instance is pending" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class PendingError < Exception
        end
        begin
          begin
            Primitive.raise_exception(PendingError)
          ensure
            Primitive.raise_exception(PendingError)
          end
        rescue PendingError
          :unreachable
        end
      RUBY

      let(:rescues) { nodes_of_kind(tree, :rescue) }

      it do
        expect(rescues.any? { it[:fields].fetch(:exception_class) == :PendingError }).to be(false)
      end
    end

    context "with a local assigned in rescue whose type is used only by the corresponding ensure" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception; end
        class FirstError < CleanupError
          def code = 1
        end
        class SecondError < CleanupError
          def code = "second"
        end
        def run(flag)
          begin
            if flag
              Primitive.raise_exception(FirstError)
            else
              Primitive.raise_exception(SecondError)
            end
          rescue CleanupError => e
            code = e.code
            nil
          ensure
            code
          end
        end
        run(true)
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read).select { it[:line] == 26 } }
      let(:typed_reads) { reads.select { it[:fields].fetch(:type) } }

      it do
        expect(typed_reads.size).to eq(2)
        expect(typed_reads.first[:fields].fetch(:type)).to eq(:Int32)
        expect(typed_reads.last[:fields].fetch(:type)).to eq(:String)
      end
    end

    context "with a block break replaced by a return in the yielding method's ensure" do
      let(:source) { <<~RUBY }
        #{prelude}def invoke
          yield
        ensure
          return 1
        end
        value = invoke { break "pending" }
        value
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }
      let(:read) { reads.find { it.fetch(:line) == 11 } }
      let(:variables) { nodes_of_kind(tree, :variable_definition) }
      let(:definition) { variables.find { it[:fields][:name] == :value } }

      it do
        expect(read.fetch(:fields).fetch(:type)).to eq(:Int32)
        expect(read.fetch(:fields).fetch(:variable)).to eql(definition.fetch(:id))
      end
    end

    context "with a shared yielding method invoked by two different blocks that break" do
      let(:source) { <<~RUBY }
        #{prelude}def invoke = yield
        def left
          begin
            invoke { break 1 }
          ensure
            0
          end
        end
        def right
          invoke { break 2 }
        end
        left
        right
      RUBY

      let(:clauses) { nodes_of_kind(tree, :ensure) }

      it do
        expect(clauses.any? { it[:fields].fetch(:kind) == :break }).to be(false)
      end
    end

    context "with a block break through ensure before a method's normal return" do
      let(:source) { <<~RUBY }
        #{prelude}def invoke
          yield
          "unreachable"
        ensure
          0
        end
        value = invoke { break 1 }
        value
      RUBY

      let(:reads) { nodes_of_kind(tree, :local_variable_read) }
      let(:read) { reads.find { it.fetch(:line) == 12 } }
      let(:variables) { nodes_of_kind(tree, :variable_definition) }
      let(:definition) { variables.find { it[:fields][:name] == :value } }

      it do
        expect(read.fetch(:fields).fetch(:type)).to eq(:Int32)
        expect(read.fetch(:fields).fetch(:variable)).to eql(definition.fetch(:id))
      end
    end

    context "with a return through ensure after a call that always raises" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        class Exception
          def initialize = nil
        end
        def inner(n, &b) = b.call(n)
        def outer(n, &b) = inner(n) { |x| b.call(x) }
        def find(a)
          begin
            outer(a) do |x|
              inner(x) { Primitive.raise_exception(Exception) }
              return x
            end
          ensure
            0
          end
        end
        find(1)
      RUBY

      let(:clauses) { nodes_of_kind(tree, :ensure) }

      it { expect(clauses.map { it[:fields].fetch(:kind) }).not_to include(:return) }
    end

    context "with a return in a default value and an ensure clause around each of two calls of the Proc" do
      let(:source) { <<~RUBY }
        #{prelude}class Object < BasicObject
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def run(k)
          pr = proc { |a = (return 5 if k)| 6 }
          begin
            pr.call(1)
          ensure
            0
          end
          begin
            pr.call
          ensure
            0
          end
        end
        run(true)
      RUBY

      let(:begins) { nodes_of_kind(tree, :begin) }
      let(:clauses) { begins.map { children(it, :ensure_clause) } }
      let(:kinds) { clauses.map { |copies| copies.map { it[:fields].fetch(:kind) } } }

      it { expect(kinds.map { it.include?(:return) }).to eq([false, true]) }
    end

    context "with a recursive call that a stored block may end by returning from an earlier run" do
      let(:source) { <<~RUBY }
        #{prelude}class Object < BasicObject
          def keep(&block) = block
        end
        class Proc
          def call(...) = Primitive.proc_call(...)
        end
        $k = nil
        def outer(first)
          $k = keep { return 5 } if first
          begin
            first ? outer(false) : $k.call
          ensure
            0
          end
        end
        outer(true)
      RUBY

      let(:clauses) { children(nodes_of_kind(tree, :begin).fetch(0), :ensure_clause) }
      let(:return_clauses) { clauses.select { it[:fields].fetch(:kind) == :return } }
      let(:calls) { nodes_of_kind(tree, :call).select { it[:line] == 15 } }

      it { expect(return_clauses.map { it[:fields].fetch(:source) }).to match_array(calls.map { it.fetch(:id) }) }
    end

    context "with a recursive call beside a call whose block returns from the run that makes it" do
      let(:source) { <<~RUBY }
        #{prelude}def yielding = yield
        def outer(first)
          begin
            outer(false) if first
            yielding { return 5 }
          ensure
            0
          end
        end
        outer(true)
      RUBY

      let(:clauses) { children(nodes_of_kind(tree, :begin).fetch(0), :ensure_clause) }
      let(:return_clauses) { clauses.select { it[:fields].fetch(:kind) == :return } }
      let(:call) { nodes_of_kind(tree, :call).find { it[:fields].fetch(:name) == :yielding } }

      it { expect(return_clauses.map { it[:fields].fetch(:source) }).to eq([call.fetch(:id)]) }
    end
  end
end
