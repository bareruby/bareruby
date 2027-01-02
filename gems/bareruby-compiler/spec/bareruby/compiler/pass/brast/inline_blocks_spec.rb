# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

# Long examples keep all checks for one input together so the compiler runs once per input.
RSpec.describe BareRuby::Compiler::Pass::BRAST::InlineBlocks do
  include BrastTree

  describe "#run" do
    subject(:pass) { described_class.new(bareruby_ast).run }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:desugared_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::InferTypes.new(desugared_ast).run.result }
    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }

    let(:tree) { pass.result.to_tree }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }
    let(:self_definition) { variable_definitions.fetch(0) }

    context "with a call that passes a block to a method that only yields" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m { 1 }
      RUBY

      let(:method_definition) { statements.fetch(2) }
      let(:method_scope) { children(method_definition, :body).fetch(0) }
      let(:yield_node) { children(method_scope, :body).fetch(0) }
      let(:inlined) { statements.fetch(3) }
      let(:self_write) { children(inlined, :body).fetch(0) }
      let(:self_target) { children(self_write, :target).fetch(0) }
      let(:self_read) { children(self_write, :value).fetch(0) }
      let(:block_body) { children(inlined, :body).fetch(1) }
      let(:integer_node) { children(block_body, :body).fetch(0) }
      let(:inlined_self_definition) { variable_definitions.fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(statements.size).to eq(4)
        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:fields].fetch(:callees)).to be_empty

        expect(inlined[:kind]).to eq(:statements)
        expect(inlined[:line]).to eql(6)
        expect(inlined[:fields].compact.size).to eq(1)
        expect(inlined[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(inlined).keys).to contain_exactly(:body)
        expect(children(inlined, :body).size).to eq(2)

        expect(self_write[:kind]).to eq(:write)
        expect(self_write[:line]).to eql(6)
        expect(populated_blocks(self_write).keys).to contain_exactly(:target, :value)
        expect(children(self_write, :target).size).to eq(1)
        expect(children(self_write, :value).size).to eq(1)

        expect(self_target[:kind]).to eq(:local_variable_target)
        expect(self_target[:line]).to eql(6)
        expect(self_target[:fields].fetch(:variable)).to eql(inlined_self_definition.fetch(:id))

        expect(self_read[:kind]).to eq(:local_variable_read)
        expect(self_read[:line]).to eql(6)
        expect(self_read[:fields].fetch(:variable)).to eql(self_definition.fetch(:id))
        expect(self_read[:fields].fetch(:type)).to eq(:Object)

        expect(block_body[:kind]).to eq(:statements)
        expect(block_body[:line]).to eql(6)
        expect(children(block_body, :body).size).to eq(1)
        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:fields].fetch(:value)).to eq(1)

        expect(variable_definitions.size).to eq(2)
        expect(inlined_self_definition[:kind]).to eq(:variable_definition)
        expect(inlined_self_definition[:fields].fetch(:name)).to eq(:self)
        expect(inlined_self_definition[:fields].fetch(:type)).to eq(:Object)
      end
    end

    context "with a call that passes a receiver, arguments and a block to a method with default values" do
      let(:source) { <<~RUBY }
        #{prelude}def r = self
        def m(a, b = 2, j: 3, k: 4)
          yield(a)
        end
        r.m(5, j: 6) { 7 }
      RUBY

      let(:inlined) { statements.fetch(4) }
      let(:writes) { children(inlined, :body).first(5) }
      let(:targets) { writes.map { children(it, :target).fetch(0) } }
      let(:values) { writes.map { children(it, :value).fetch(0) } }
      let(:block_body) { children(inlined, :body).fetch(5) }
      let(:argument_read) { children(block_body, :body).fetch(0) }
      let(:integer_node) { children(block_body, :body).fetch(1) }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(children(inlined, :body).size).to eq(6)
        expect(writes.map { it[:kind] }).to all(eq(:write))
        expect(targets.map { it[:fields].fetch(:variable) })
          .to eql(inlined_definitions.values_at(0, 1, 3, 2, 4).map { it.fetch(:id) })
        expect(values.map { it[:kind] }).to eq(%i[call integer integer integer integer])
        expect(values.fetch(0)[:fields].fetch(:name)).to eq(:r)
        expect(values.drop(1).map { it[:fields].fetch(:value) }).to eq([5, 6, 2, 4])

        expect(children(block_body, :body).size).to eq(2)
        expect(argument_read[:kind]).to eq(:local_variable_read)
        expect(argument_read[:fields].fetch(:variable)).to eql(inlined_definitions.fetch(1).fetch(:id))
        expect(integer_node[:fields].fetch(:value)).to eq(7)

        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self a b j k])
      end
    end

    context "with a call that passes an empty block to a method that yields an argument" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        m {}
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:block_body) { children(inlined, :body).fetch(1) }

      it { expect(children(block_body, :body).map { it[:kind] }).to eq(%i[integer nil]) }
    end

    context "with a call that passes a block to a method with an empty body" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a); end
        m(5) { 1 }
      RUBY

      let(:inlined) { statements.fetch(3) }

      it { expect(children(inlined, :body).map { it[:kind] }).to eq(%i[write write nil]) }
    end

    context "with a call that passes a block to a method that yields in a loop and may read a local unassigned" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
        end
        def m(n)
          i = 0
          while i < n
            yield
            s = i
            i += 1
          end
          s
        end
        m(3) { 7 }
      RUBY

      let(:inlined) { statements.fetch(4) }
      let(:inlined_statements) { children(inlined, :body) }
      let(:nil_write) { inlined_statements.fetch(2) }
      let(:while_node) { inlined_statements.fetch(4) }
      let(:block_body) { children(while_node, :statements).fetch(0) }
      let(:s_read) { inlined_statements.fetch(5) }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(inlined_statements.map { it[:kind] }).to eq(%i[write write write write while local_variable_read])
        expect(children(nil_write, :target).fetch(0)[:fields].fetch(:variable))
          .to eql(inlined_definitions.fetch(3).fetch(:id))
        expect(children(nil_write, :value).map { it[:kind] }).to eq(%i[nil])
        expect(children(inlined_statements.fetch(3), :target).fetch(0)[:fields].fetch(:variable))
          .to eql(inlined_definitions.fetch(2).fetch(:id))

        expect(block_body[:kind]).to eq(:statements)
        expect(children(block_body, :body).map { it[:kind] }).to eq(%i[integer])
        expect(s_read[:fields].fetch(:variable)).to eql(inlined_definitions.fetch(3).fetch(:id))

        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self n i s])
        expect(inlined_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Int32 Int32 Int32?])
      end
    end

    context "with a call that passes a block to a method that assigns a local variable in a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(x = (t = nil; t = 5; 1)) = yield(t)
        m { |a| a }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:writes) { children(inlined, :body).first(3) }
      let(:targets) { writes.map { children(it, :target).fetch(0) } }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self x t a])
        expect(inlined_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Int32 Int32? Int32])
        expect(children(inlined, :body).map { it[:kind] }).to eq(%i[write write write statements])
        expect(targets.map { it[:fields].fetch(:variable) })
          .to eql(inlined_definitions.values_at(0, 2, 1).map { it.fetch(:id) })
        expect(children(writes.fetch(1), :value).map { it[:kind] }).to eq(%i[nil])
      end
    end

    context "with a call that passes a block to a method that may read its parameter before the default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(c, x = (x = 1 if c; y = x; 5)) = yield(y)
        m(true) { |a| a }
      RUBY

      let(:writes) { children(statements.fetch(3), :body).select { it[:kind] == :write } }
      let(:targets) { writes.map { children(it, :target).fetch(0) } }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self c x y a])
        expect(targets.map { it[:fields].fetch(:variable) })
          .to eql(inlined_definitions.values_at(0, 1, 2, 3, 2).map { it.fetch(:id) })
        expect(writes.values_at(2, 3).map { children(it, :value).fetch(0)[:kind] }).to eq(%i[nil nil])
      end
    end

    context "with a call that passes a block and an argument to a method whose default value may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}def m(c, x = nil) = yield(x)
        m(true, true ? 1 : nil) { |a| a }
      RUBY

      let(:writes) { children(statements.fetch(3), :body).select { it[:kind] == :write } }

      it { expect(writes.map { children(it, :value).fetch(0)[:kind] }).to eq(%i[local_variable_read true if]) }
    end

    context "with a method and a block that assign the value of a call without a callee" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          x = missing if false
          yield
        end
        m { y = missing if false }
      RUBY

      let(:writes) { children(statements.fetch(3), :body).select { it[:kind] == :write } }

      it { expect(variable_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self self x y]) }
      it { expect(writes.size).to eq(1) }
    end

    context "with a call that passes a block to a method that calls a method of its receiver without writing it" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def g = 1
          def m
            g
            yield
          end
        end
        m { g }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:callee_call) { children(inlined, :body).fetch(1) }
      let(:callee_receiver) { children(callee_call, :receiver).fetch(0) }
      let(:block_body) { children(inlined, :body).fetch(2) }
      let(:block_call) { children(block_body, :body).fetch(0) }

      it do
        expect(callee_call[:kind]).to eq(:call)
        expect(children(callee_call, :receiver).size).to eq(1)
        expect(callee_receiver[:kind]).to eq(:local_variable_read)
        expect(callee_receiver[:line]).to eql(12)
        expect(callee_receiver[:fields].fetch(:variable)).to eql(variable_definitions.fetch(1).fetch(:id))
        expect(callee_receiver[:fields].fetch(:type)).to eq(:Object)

        expect(block_call[:kind]).to eq(:call)
        expect(children(block_call, :receiver)).to be_empty
      end
    end

    context "with a call that leaves out a parameter whose default value calls a method of the receiver" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def g = 1
          def m(a = g) = yield(a)
        end
        m { |x| x }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:default_write) { children(inlined, :body).fetch(1) }
      let(:default_call) { children(default_write, :value).fetch(0) }
      let(:default_receivers) { children(default_call, :receiver) }

      it do
        expect(default_call[:fields].fetch(:name)).to eq(:g)
        expect(default_receivers.map { it[:kind] }).to eq(%i[local_variable_read])
        expect(default_receivers.map { it[:fields].fetch(:variable) })
          .to eql([variable_definitions.fetch(1).fetch(:id)])
        expect(default_receivers.map { it[:fields].fetch(:type) }).to eq(%i[Object])
      end
    end

    context "with a call that passes a block that calls another method with a block" do
      let(:source) { <<~RUBY }
        #{prelude}def outer = yield
        def inner = yield
        outer { inner { 1 } }
      RUBY

      let(:inlined) { statements.fetch(4) }
      let(:outer_block_body) { children(inlined, :body).fetch(1) }
      let(:inner_inlined) { children(outer_block_body, :body).fetch(0) }
      let(:inner_block_body) { children(inner_inlined, :body).fetch(1) }
      let(:inner_yield) { children(children(statements.fetch(3), :body).fetch(0), :body).fetch(0) }

      it do
        expect(inner_yield[:fields].fetch(:callees)).to be_empty
        expect(children(inlined, :body).map { it[:kind] }).to eq(%i[write statements])
        expect(children(outer_block_body, :body).map { it[:kind] }).to eq(%i[statements])
        expect(children(inner_inlined, :body).map { it[:kind] }).to eq(%i[write statements])
        expect(children(inner_block_body, :body).map { it[:kind] }).to eq(%i[integer])
      end
    end

    context "with a call that passes a block to a method that calls itself with a block" do
      let(:source) { <<~RUBY }
        #{prelude}def r
          r { 1 }
          yield
        end
        r { 2 }
      RUBY

      let(:method_scope) { children(statements.fetch(2), :body).fetch(0) }
      let(:inlined) { statements.fetch(3) }

      it do
        expect(children(method_scope, :body).map { it[:kind] }).to eq(%i[call yield])
        expect(children(inlined, :body).map { it[:kind] }).to eq(%i[write call statements])
      end
    end

    context "with a call that passes a block to a method that calls itself with arguments and a block" do
      let(:source) { <<~RUBY }
        #{prelude}def r(a, k: 2)
          r(3, k: 4) { 1 }
          yield
        end
        r(5, k: 6) { 2 }
      RUBY

      let(:method_definition) { statements.fetch(2) }
      let(:positional_parameter) { children(method_definition, :positional_parameters).fetch(0) }
      let(:keyword_parameter) { children(method_definition, :keyword_parameters).fetch(0) }
      let(:parameters) { [positional_parameter, keyword_parameter] }
      let(:recursive_call) { nodes_of_kind(statements.fetch(3), :call).fetch(0) }
      let(:arguments) { children(recursive_call, :arguments) }

      it "passes the arguments of the remaining call to the parameters of its callee" do
        expect(recursive_call[:fields].fetch(:callee)).to eql(method_definition.fetch(:id))
        expect(arguments.map { it[:fields].fetch(:parameter) })
          .to eql(parameters.map { it[:fields].fetch(:variable) })
      end
    end

    context "with a call that leaves out a parameter whose default value calls the same method with an argument" do
      let(:source) { <<~RUBY }
        #{prelude}def r(a, x = r(3) { 1 }) = yield
        r(5) { 2 }
      RUBY

      let(:method_definition) { statements.fetch(2) }
      let(:parameter) { children(method_definition, :positional_parameters).fetch(0) }
      let(:recursive_call) { nodes_of_kind(statements.fetch(3), :call).fetch(0) }
      let(:argument) { children(recursive_call, :arguments).fetch(0) }

      it { expect(argument[:fields].fetch(:parameter)).to eql(parameter[:fields].fetch(:variable)) }
    end

    context "with a call that leaves out a parameter whose default value calls the same method with a block" do
      let(:source) { <<~RUBY }
        #{prelude}def r(x = r { 1 }) = yield
        r { 2 }
      RUBY

      let(:method_definition) { statements.fetch(2) }
      let(:inlined) { statements.fetch(3) }
      let(:default_write) { children(inlined, :body).fetch(1) }
      let(:default_call) { children(default_write, :value).fetch(0) }

      it { expect(default_call[:kind]).to eq(:call) }
      it { expect(default_call[:fields].fetch(:callee)).to eql(method_definition.fetch(:id)) }
    end

    context "with a cycle of calls between methods" do
      let(:definitions) { nodes_of_kind(program, :method_definition).select { methods.include?(it[:fields][:name]) } }
      let(:remaining_calls) { [*definitions, statements.last].map { nodes_of_kind(it, :call).size } }
      let(:copied_bodies) { [*definitions, statements.last].map { nodes_of_kind(it, :while).size } }

      context "with a method that calls itself with blocks of several types" do
        let(:methods) { %i[visit] }
        let(:source) { <<~RUBY }
          #{prelude}def visit(flag)
            while flag
              visit(flag) { 1 }
              visit(flag) { nil }
            end
            yield
            nil
          end
          visit(true) { nil }
        RUBY

        it { expect(remaining_calls).to eq([2, 2, 2]) }
        it { expect(copied_bodies).to eq([1, 1, 1]) }
      end

      context "with a method that calls another method twice, which calls it back" do
        let(:methods) { %i[first second] }
        let(:source) { <<~RUBY }
          #{prelude}def first(flag)
            while flag
              second(flag) { 1 }
              second(flag) { 2 }
            end
            yield
            nil
          end
          def second(flag)
            while flag
              first(flag) { 3 }
            end
            yield
            nil
          end
          first(true) { 4 }
        RUBY

        it { expect(remaining_calls).to eq([2, 1, 2]) }
        it { expect(copied_bodies).to eq([3, 1, 3]) }
      end

      context "with a method that yields in a block of a call in the cycle" do
        let(:methods) { %i[first second] }
        let(:source) { <<~RUBY }
          #{prelude}def first(flag)
            while flag
              second(flag) { 1 }
            end
            yield
            nil
          end
          def second(flag)
            while flag
              first(flag) { yield }
              first(flag) { 2 }
            end
            nil
          end
          first(true) { 3 }
        RUBY

        it { expect(remaining_calls).to eq([1, 2, 1]) }
        it { expect(copied_bodies).to eq([1, 3, 1]) }
      end

      context "with methods that each have one call of the cycle" do
        let(:methods) { %i[first second] }
        let(:source) { <<~RUBY }
          #{prelude}def first(flag)
            while flag
              second(flag) { 1 }
            end
            yield
            nil
          end
          def second(flag)
            while flag
              first(flag) { 2 }
            end
            yield
            nil
          end
          first(true) { 3 }
        RUBY

        it { expect(remaining_calls).to eq([1, 1, 1]) }
        it { expect(copied_bodies).to eq([2, 3, 2]) }
      end

      context "with three methods that each have one call of the cycle in a block" do
        let(:methods) { %i[first second third] }
        let(:source) { <<~RUBY }
          #{prelude}def twice
            yield
            yield
          end
          def first(flag)
            while flag
              twice { third(flag) { 1 } }
            end
            yield
            nil
          end
          def second(flag)
            while flag
              twice { first(flag) { 2 } }
            end
            yield
            nil
          end
          def third(flag)
            while flag
              twice { second(flag) { 3 } }
            end
            yield
            nil
          end
          third(true) { 4 }
        RUBY

        it { expect(copied_bodies).to eq([3, 7, 1, 1]) }
      end

      context "with two methods that each have one call of the cycle in a block" do
        let(:methods) { %i[first second] }
        let(:source) { <<~RUBY }
          #{prelude}def twice
            yield
            yield
          end
          def first(flag)
            while flag
              twice { second(flag) { 1 } }
            end
            yield
            nil
          end
          def second(flag)
            while flag
              twice { first(flag) { 2 } }
            end
            yield
            nil
          end
          first(true) { 3 }
        RUBY

        it { expect(copied_bodies).to eq([3, 7, 3]) }
      end
    end

    context "with a call that passes a block with &" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m(&nil)
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a lambda with &" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        m(&->(x) { x })
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a Symbol with &" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def succ = 2
        end
        def m = yield(1)
        m(&:succ)
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:statements) }
    end

    context "with a call that passes a Symbol with & to a method that also yields more values than the lambda takes" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def succ = 2
        end
        def m
          yield(1)
          yield(1, 2)
        end
        m(&:succ)
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that the compiler defines" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        proc { 1 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a receiver that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def m = yield
        end
        class NilClass
          def m = yield
        end
        def v(t) = t ? 1 : nil
        v(true).m { 2 }
      RUBY

      it { expect(statements.fetch(5)[:kind]).to eq(:call) }
    end

    context "with a call that passes an argument and a block to a receiver that may be nil and has no method for nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
        end
        class NoMethodError < Exception
        end
        class Integer
          def m(a) = yield(a)
        end
        def v(t) = t ? 1 : nil
        v(true).m(2) { |a| a }
      RUBY

      let(:writes) { children(statements.fetch(6), :body).first(2) }
      let(:failure_ids) { children(tree, :failures).map { it.fetch(:id) } }
      let(:callees) { writes.map { |write| children(write, :failures).map { it[:fields].fetch(:callee) } } }

      it { expect(callees).to match([[], failure_ids]) }
    end

    context "with a call that passes only a block to a receiver that may be nil and has no method for nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
        end
        class NoMethodError < Exception
        end
        class Integer
          def m = yield
        end
        def v(t) = t ? 1 : nil
        v(true).m { 2 }
      RUBY

      let(:receiver_write) { children(statements.fetch(6), :body).fetch(0) }
      let(:failure_ids) { children(tree, :failures).map { it.fetch(:id) } }

      it { expect(children(receiver_write, :failures).map { it[:fields].fetch(:callee) }).to match(failure_ids) }
    end

    context "with a safe navigation call that passes a block" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def m = yield
        end
        def v(t) = t ? 1 : nil
        v(true)&.m { 2 }
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:call) }
    end
    context "with a call that passes a block to a method that names its block parameter" do
      let(:source) { <<~RUBY }
        #{prelude}def m(&b) = yield
        m { 1 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that passes it on with &" do
      let(:source) { <<~RUBY }
        #{prelude}def g = yield
        def m(&) = g(&)
        m { 1 }
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that passes it on with & in a block" do
      let(:source) { <<~RUBY }
        #{prelude}def g = yield
        def m(&)
          g { g(&) }
        end
        m { 1 }
      RUBY

      let(:method_definition) { statements.fetch(3) }
      let(:parameter_node) { children(method_definition, :block_parameter).fetch(0) }
      let(:method_scope) { children(method_definition, :body).fetch(0) }
      let(:inlined) { children(method_scope, :body).fetch(0) }
      let(:block_argument_node) { nodes_of_kind(inlined, :block_argument).fetch(0) }
      let(:local_variable_read_node) { children(block_argument_node, :expression).fetch(0) }

      it do
        expect(statements.fetch(4)[:kind]).to eq(:call)
        expect(inlined[:kind]).to eq(:statements)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(parameter_node[:fields].fetch(:variable))
      end
    end

    context "with a call that passes a block to a method that forwards its arguments" do
      let(:source) { <<~RUBY }
        #{prelude}def m(...) = yield
        m { 1 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method without an argument it requires" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a) = yield
        m { 1 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method with more arguments than it takes" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m(1) { 2 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method without a keyword argument it requires" do
      let(:source) { <<~RUBY }
        #{prelude}def m(k:) = yield
        m { 1 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method with a keyword argument it does not take" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m(k: 1) { 2 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that returns with return" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          yield
          return 1
        end
        m { 1 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that writes an instance variable" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          @a = 1
          yield
        end
        m { 1 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that leaves out a parameter whose default value reads an instance variable" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a = @n) = yield(a)
        m { |x| x }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that leaves out a keyword parameter whose default value reads an instance variable" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a: @n) = yield(a)
        m { |x| x }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes an argument to a parameter whose default value reads an instance variable" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a = @n) = yield(a)
        m(1) { |x| x }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:statements) }
      it { expect(nodes_of_kind(statements.fetch(3), :instance_variable_read)).to be_empty }
    end

    context "with a call that passes a block to a method that calls super" do
      let(:source) { <<~RUBY }
        #{prelude}class BasicObject
          def m = 1
        end
        class Object
          def m
            super
            yield
          end
        end
        m { 1 }
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that creates an instance of its receiver" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          def self.make
            Primitive.new_instance
            yield
          end
        end
        Object.make { 1 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that calls its receiver as a Proc" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
        end
        class Proc
          def run
            Primitive.proc_call
            yield
          end
        end
        proc { 1 }.run { 2 }
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that reads an element of its receiver" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def first_each
            Primitive.array_element(0)
            yield
          end
        end
        [1].first_each { 2 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that asks whether a block is given" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :block_given?, returns: Bool, parameters: {}
        end
        def m
          block_given?
          yield
        end
        m { 1 }
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that yields in a block that it does not expand" do
      let(:source) { <<~RUBY }
        #{prelude}def keep(&b) = b
        def m = keep { yield }
        m { 1 }
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that returns in a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(x = (nil || (return 1))) = yield
        m { 2 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that yields in a block in a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def keep(&b) = b
        def m(x = keep { yield }) = 1
        m { 2 }
      RUBY

      it { expect(statements.fetch(4)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block and an argument to a method that returns in the default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(x = (nil || (return 1))) = yield
        m(2) { 3 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:statements) }
    end

    context "with a call that passes a block to a method that yields a keyword argument the block does not take" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1, k: 2)
        m { |x| 3 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that yields without a keyword the block requires" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        m { |x, k:| 3 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block with two parameters to a method that yields one argument" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        m { |x, y| 2 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block with a trailing comma to a method that yields one argument" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        m { |x,| 2 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block with two parameters to a method that yields one in a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a = yield(1)) = a
        m { |x, y| 2 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block to a method that yields a keyword it does not take in a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a = yield(1, k: 2)) = a
        m { |x| 3 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:call) }
    end

    context "with a call that passes a block with two parameters and an argument to a method with a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a = yield(1)) = a
        m(2) { |x, y| 3 }
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:statements) }
    end

    context "with a call that passes a block to a method that yields in default values" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a, b = yield(a), k: yield(b)) = yield(k)
        m(1) { |x| x }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:default_writes) { children(inlined, :body).slice(2, 2) }
      let(:default_targets) { default_writes.map { children(it, :target).fetch(0) } }
      let(:default_bodies) { default_writes.map { children(it, :value).fetch(0) } }
      let(:block_bodies) { [*default_bodies, children(inlined, :body).fetch(4)] }
      let(:block_writes) { block_bodies.map { children(it, :body).fetch(0) } }
      let(:block_targets) { block_writes.map { children(it, :target).fetch(0) } }
      let(:block_arguments) { block_writes.map { children(it, :value).fetch(0) } }
      let(:block_reads) { block_bodies.map { children(it, :body).fetch(1) } }
      let(:ids) { variable_definitions.drop(1).map { it.fetch(:id) } }

      it do
        expect(variable_definitions.drop(1).map { it[:fields].fetch(:name) }).to eq(%i[self a b k x x x])
        expect(children(inlined, :body).map { it[:kind] }).to eq(%i[write write write write statements])
        expect(nodes_of_kind(inlined, :yield)).to be_empty
        expect(default_targets.map { it[:fields].fetch(:variable) }).to eql(ids.values_at(2, 3))
        expect(block_bodies.map { it[:fields].fetch(:type) }).to all(eq(:Int32))
        expect(block_targets.map { it[:fields].fetch(:variable) }).to eql(ids.last(3))
        expect(block_arguments.map { it[:fields].fetch(:variable) }).to eql(ids.values_at(1, 2, 3))
        expect(block_reads.map { it[:fields].fetch(:variable) }).to eql(ids.last(3))
      end
    end

    context "with a call that passes a block to a method that yields in a default value and takes a block with &" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a = yield, &) = a
        m { 1 }
      RUBY

      let(:default_write) { children(statements.fetch(3), :body).fetch(1) }
      let(:block_body) { children(default_write, :value).fetch(0) }

      it do
        expect(block_body[:kind]).to eq(:statements)
        expect(children(block_body, :body).map { it[:fields].fetch(:value) }).to eq([1])
      end
    end

    context "with a call that passes a block with parameters to a method that yields as many arguments or more" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          yield(1, 2, 3)
          yield(4, 5)
        end
        m { |x, y| 6 }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:block_bodies) { children(inlined, :body).drop(1) }
      let(:block_statements) { block_bodies.map { children(it, :body) } }
      let(:writes) { block_statements.flat_map { it.first(2) } }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(block_statements.map { |body| body.map { it[:kind] } })
          .to eq([%i[write write integer integer], %i[write write integer]])
        expect(writes.map { children(it, :target).fetch(0)[:fields].fetch(:variable) })
          .to eql(inlined_definitions.drop(1).map { it.fetch(:id) })
        expect(writes.map { children(it, :value).fetch(0)[:fields].fetch(:value) }).to eq([1, 2, 4, 5])
        expect(block_statements.map { |body| body.drop(2).map { it[:fields].fetch(:value) } }).to eq([[3, 6], [6]])
        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self x y x y])
      end
    end

    context "with a call that passes a block with more parameters than a method yields arguments" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1, 2)
        m { |x, y, w, z = x, &b| 3 }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:block_statements) { children(children(inlined, :body).fetch(1), :body) }
      let(:writes) { block_statements.first(5) }
      let(:values) { writes.map { children(it, :value).fetch(0) } }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(block_statements.map { it[:kind] }).to eq(%i[write write write write write integer])
        expect(writes.map { children(it, :target).fetch(0)[:fields].fetch(:variable) })
          .to eql(inlined_definitions.drop(1).map { it.fetch(:id) })
        expect(values.map { it[:kind] }).to eq(%i[integer integer nil local_variable_read nil])
        expect(values.fetch(3)[:fields].fetch(:variable)).to eql(inlined_definitions.fetch(1).fetch(:id))
        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self x y w z b])
      end
    end

    context "with a call that passes a block that takes a parameter with a default value before one without" do
      let(:source) { <<~RUBY }
        #{prelude}def m = (yield(1, 2); yield(3, 4, 5))
        m { |x, y = 6, z| 7 }
      RUBY

      let(:block_bodies) { children(statements.fetch(3), :body).drop(1) }
      let(:writes) { block_bodies.flat_map { children(it, :body).first(3) } }
      let(:names) { variable_definitions.to_h { [it.fetch(:id), it[:fields].fetch(:name)] } }
      let(:written_names) { writes.map { names.fetch(children(it, :target).fetch(0)[:fields].fetch(:variable)) } }

      it do
        expect(written_names).to eq(%i[x z y x y z])
        expect(writes.map { children(it, :value).fetch(0)[:fields].fetch(:value) }).to eq([1, 2, 6, 3, 4, 5])
      end
    end

    context "with a call that passes a block with keyword parameters to a method that yields a keyword argument" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1, k: 2)
        m { |x, j: x, k:| 3 }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:block_statements) { children(children(inlined, :body).fetch(1), :body) }
      let(:writes) { block_statements.first(3) }
      let(:values) { writes.map { children(it, :value).fetch(0) } }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(block_statements.map { it[:kind] }).to eq(%i[write write write integer])
        expect(writes.map { children(it, :target).fetch(0)[:fields].fetch(:variable) })
          .to eql(inlined_definitions.values_at(1, 3, 2).map { it.fetch(:id) })
        expect(values.map { it[:kind] }).to eq(%i[integer integer local_variable_read])
        expect(values.fetch(2)[:fields].fetch(:variable)).to eql(inlined_definitions.fetch(1).fetch(:id))
        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self x j k])
      end
    end

    context "with a call that passes a block with a parameter named as a local variable outside it" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
        end
        def pair(a)
          yield(a, a + 1, 0, 9)
          yield(a, 2)
        end
        x = 10
        sum = 0
        pair(1) { |x, y, z = x| t = y + z; sum = sum + t }
      RUBY

      let(:inlined) { statements.fetch(6) }
      let(:block_statements) { children(inlined, :body).drop(2).map { children(it, :body) } }
      let(:first_writes) { block_statements.fetch(0).values_at(0, 1, 2, 4, 5) }
      let(:second_writes) { block_statements.fetch(1) }
      let(:second_default) { children(second_writes.fetch(2), :value).fetch(0) }
      let(:sum_reads) { block_statements.map { children(children(it.last, :value).fetch(0), :receiver).fetch(0) } }

      it do
        expect(block_statements.map { |body| body.map { it[:kind] } })
          .to eq([%i[write write write integer write write], %i[write write write write write]])
        expect(first_writes.map { children(it, :target).fetch(0)[:fields].fetch(:variable) })
          .to eql(variable_definitions.values_at(5, 6, 7, 8, 2).map { it.fetch(:id) })
        expect(second_writes.map { children(it, :target).fetch(0)[:fields].fetch(:variable) })
          .to eql(variable_definitions.values_at(9, 10, 11, 12, 2).map { it.fetch(:id) })
        expect(second_default[:fields].fetch(:variable)).to eql(variable_definitions.fetch(9).fetch(:id))
        expect(sum_reads.map { it[:fields].fetch(:variable) }).to all(eql(variable_definitions.fetch(2).fetch(:id)))

        expect(variable_definitions.map { it[:fields].fetch(:name) })
          .to eq(%i[self x sum self a x y z t x y z t])
      end
    end

    context "with a call that passes a block in a default value of a method" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        def d(x = m { a = 1; a }) = x
        d
      RUBY

      let(:method_definition) { statements.fetch(3) }
      let(:method_scope) { children(method_definition, :body).fetch(0) }
      let(:method_variables) { children(method_scope, :variables) }
      let(:parameter) { children(method_definition, :positional_parameters).fetch(0) }
      let(:inlined) { children(parameter, :value).fetch(0) }
      let(:targets) { nodes_of_kind(inlined, :local_variable_target) }

      it do
        expect(variable_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self])
        expect(method_variables.map { it[:fields].fetch(:name) }).to eq([:self, :x, nil, :self, :a])
        expect(targets.map { it[:fields].fetch(:variable) }).to eql(method_variables.last(2).map { it.fetch(:id) })
      end
    end

    context "with a call that passes a block in a default value of a block that it does not expand" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        def k = return(yield)
        k { |x = m { 1 }| x }
      RUBY

      let(:block_node) { children(statements.fetch(4), :block).fetch(0) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:block_variables) { children(block_scope, :variables) }
      let(:targets) { nodes_of_kind(block_node, :local_variable_target) }

      it do
        expect(variable_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self])
        expect(block_variables.map { it[:fields].fetch(:name) }).to eq([:x, nil, :self])
        expect(targets.map { it[:fields].fetch(:variable) }).to eql([block_variables.last.fetch(:id)])
      end
    end

    context "with a call that passes a block in a default value of a lambda" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def run = Primitive.proc_call
        end
        def m = yield
        ->(x = m { 1 }) { x }.run
      RUBY

      let(:lambda_node) { children(statements.fetch(4), :receiver).fetch(0) }
      let(:lambda_scope) { children(lambda_node, :body).fetch(0) }
      let(:lambda_variables) { children(lambda_scope, :variables) }
      let(:targets) { nodes_of_kind(lambda_node, :local_variable_target) }

      it do
        expect(variable_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self])
        expect(lambda_variables.map { it[:fields].fetch(:name) }).to eq([:x, nil, :self])
        expect(targets.map { it[:fields].fetch(:variable) }).to eql([lambda_variables.last.fetch(:id)])
      end
    end

    context "with a call that passes a block that reads self" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m { self }
      RUBY

      let(:block_body) { children(statements.fetch(3), :body).fetch(1) }
      let(:self_read) { children(block_body, :body).fetch(0) }

      it { expect(self_read[:fields].fetch(:variable)).to eql(self_definition.fetch(:id)) }
    end

    context "with a call that passes a block that may read a local variable of its own unassigned" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(1)
        m do |x|
          u = x
          t = u if u
          t
        end
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:block_statements) { children(children(inlined, :body).fetch(1), :body) }
      let(:nil_write) { block_statements.fetch(1) }
      let(:u_write) { block_statements.fetch(2) }
      let(:t_read) { block_statements.fetch(4) }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(block_statements.map { it[:kind] }).to eq(%i[write write write if local_variable_read])
        expect(children(nil_write, :target).fetch(0)[:fields].fetch(:variable))
          .to eql(inlined_definitions.fetch(3).fetch(:id))
        expect(children(nil_write, :value).map { it[:kind] }).to eq(%i[nil])
        expect(children(u_write, :value).fetch(0)[:fields].fetch(:variable))
          .to eql(inlined_definitions.fetch(1).fetch(:id))
        expect(t_read[:fields].fetch(:variable)).to eql(inlined_definitions.fetch(3).fetch(:id))

        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self x u t])
        expect(inlined_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Int32 Int32 Int32?])
      end
    end

    context "with a call that passes a block that assigns a local variable in a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m { |x = (t = nil; t = 5; 1)| t }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:block_statements) { children(children(inlined, :body).fetch(1), :body) }
      let(:writes) { block_statements.first(2) }
      let(:targets) { writes.map { children(it, :target).fetch(0) } }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self x t])
        expect(inlined_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Int32 Int32?])
        expect(block_statements.map { it[:kind] }).to eq(%i[write write local_variable_read])
        expect(targets.map { it[:fields].fetch(:variable) })
          .to eql(inlined_definitions.values_at(2, 1).map { it.fetch(:id) })
        expect(children(writes.fetch(0), :value).map { it[:kind] }).to eq(%i[nil])
      end
    end

    context "with a call that passes a block that may read its parameter before the default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield(true, 2)
        m { |c, b, x = (x = 1 if c; y = x; 5), &d| y }
      RUBY

      let(:block_statements) { children(children(statements.fetch(3), :body).fetch(1), :body) }
      let(:writes) { block_statements.select { it[:kind] == :write } }
      let(:targets) { writes.map { children(it, :target).fetch(0) } }
      let(:inlined_definitions) { variable_definitions.drop(1) }

      it do
        expect(inlined_definitions.map { it[:fields].fetch(:name) }).to eq(%i[self c b x y d])
        expect(targets.map { it[:fields].fetch(:variable) })
          .to eql(inlined_definitions.values_at(1, 2, 3, 4, 3, 5).map { it.fetch(:id) })
        expect(writes.values_at(2, 3).map { children(it, :value).fetch(0)[:kind] }).to eq(%i[nil nil])
      end
    end

    context "with a call that passes a block that breaks" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m { break 1 }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:block_body) { children(inlined, :body).fetch(1) }
      let(:break_node) { children(block_body, :body).fetch(0) }

      it do
        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:fields].fetch(:target)).to eql(inlined.fetch(:id))
        expect(children(break_node, :value).map { it[:fields].fetch(:value) }).to eq([1])
      end
    end

    context "with a call that passes a block that breaks to a method that yields in a default value" do
      let(:source) { <<~RUBY }
        #{prelude}def m(a = yield) = 2
        m { break 1 }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:break_node) { nodes_of_kind(inlined, :break).fetch(0) }

      it { expect(break_node[:fields].fetch(:target)).to eql(inlined.fetch(:id)) }
    end

    context "with a call that passes a block that breaks with a value of another type than its last value" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        t = true
        m { break nil if t; 1 }
      RUBY

      let(:inlined) { statements.fetch(4) }
      let(:block_body) { children(inlined, :body).fetch(1) }

      it { expect(inlined[:fields].fetch(:type)).to eq(:Int32?) }
      it { expect(block_body[:fields].fetch(:type)).to eq(:Int32) }
    end

    context "with a call that passes a block that breaks through ensures from yields in a loop" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
        end
        def m(t)
          i = 0
          while i < 2
            begin
              yield
              yield
            ensure
              5
            end
            i += 1
          end
        end
        t = true
        m(t) do
          begin
            break 1 if t
          ensure
            6
          end
        end
      RUBY

      let(:inlined) { statements.fetch(5) }
      let(:while_node) { nodes_of_kind(inlined, :while).fetch(0) }
      let(:callee_begin) { children(while_node, :statements).fetch(0) }
      let(:block_bodies) { children(callee_begin, :statements) }
      let(:break_targets) { block_bodies.map { nodes_of_kind(it, :break).fetch(0)[:fields].fetch(:target) } }
      let(:block_ensures) { block_bodies.map { nodes_of_kind(it, :ensure) } }
      let(:callee_ensures) { children(callee_begin, :ensure_clause) }
      let(:callee_breaks) { callee_ensures.select { it[:fields].fetch(:kind) == :break } }

      it do
        expect(block_bodies.map { it[:kind] }).to eq(%i[statements statements])
        expect(break_targets).to eql([inlined.fetch(:id)] * 2)
        expect(block_ensures.map { |nodes| nodes.map { it[:fields].fetch(:kind) } }).to eq([%i[break normal]] * 2)
        expect(block_ensures.map { it.fetch(0)[:fields].fetch(:target) }).to eql([inlined.fetch(:id)] * 2)
        expect(callee_breaks.map { it[:fields].fetch(:source) }).to eql(block_bodies.map { it.fetch(:id) })
        expect(callee_breaks.map { it[:fields].fetch(:target) }).to eql([inlined.fetch(:id)] * 2)
      end
    end

    context "with a call that passes a block that goes to its next run" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m { next 1 }
      RUBY

      let(:inlined) { statements.fetch(3) }
      let(:block_body) { children(inlined, :body).fetch(1) }
      let(:next_node) { children(block_body, :body).fetch(0) }

      it do
        expect(next_node[:kind]).to eq(:next)
        expect(next_node[:fields].fetch(:target)).to eql(block_body.fetch(:id))
        expect(children(next_node, :value).map { it[:fields].fetch(:value) }).to eq([1])
      end
    end

    context "with a call that passes a block that goes to its next run through an ensure from yields in a loop" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :<, function: :lt_int, returns: Bool, parameters: { other: Int }
          Primitive.native_def :+, function: :add_int, returns: Int, parameters: { other: Int }
        end
        def m
          i = 0
          while i < 2
            yield
            yield
            i += 1
          end
        end
        m do
          begin
            next 1
          ensure
            6
          end
        end
      RUBY

      let(:inlined) { statements.fetch(4) }
      let(:while_node) { nodes_of_kind(inlined, :while).fetch(0) }
      let(:block_bodies) { children(while_node, :statements).first(2) }
      let(:next_targets) { block_bodies.map { nodes_of_kind(it, :next).fetch(0)[:fields].fetch(:target) } }
      let(:ensures) { block_bodies.map { nodes_of_kind(it, :ensure) } }

      it do
        expect(block_bodies.map { it[:kind] }).to eq(%i[statements statements])
        expect(next_targets).to eql(block_bodies.map { it.fetch(:id) })
        expect(ensures.map { |nodes| nodes.map { it[:fields].values_at(:kind, :target) } })
          .to eql(block_bodies.map { [[:next, it.fetch(:id)]] })
      end
    end

    context "with a call that passes a block that breaks an inner expanded call and goes to its next run" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        def n = yield
        m do
          n { break 1 }
          next 2
        end
      RUBY

      let(:outer) { statements.fetch(4) }
      let(:outer_block_body) { children(outer, :body).fetch(1) }
      let(:inner) { children(outer_block_body, :body).fetch(0) }
      let(:inner_break) { nodes_of_kind(inner, :break).fetch(0) }
      let(:outer_next) { children(outer_block_body, :body).fetch(1) }

      it do
        expect(inner[:kind]).to eq(:statements)
        expect(inner_break[:fields].fetch(:target)).to eql(inner.fetch(:id))
        expect(outer_next[:kind]).to eq(:next)
        expect(outer_next[:fields].fetch(:target)).to eql(outer_block_body.fetch(:id))
      end
    end

    context "with a call in a method that passes a block that returns from the method" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        def c
          m { return 1 }
          2
        end
        c
      RUBY

      let(:method_definition) { statements.fetch(3) }
      let(:method_scope) { children(method_definition, :body).fetch(0) }
      let(:inlined) { children(method_scope, :body).fetch(0) }
      let(:return_node) { nodes_of_kind(inlined, :return).fetch(0) }

      it do
        expect(inlined[:kind]).to eq(:statements)
        expect(return_node[:fields].fetch(:target)).to eql(method_definition.fetch(:id))
        expect(children(return_node, :value).map { it[:fields].fetch(:value) }).to eq([1])
      end
    end

    context "with a call that passes a block that breaks a loop in it" do
      let(:source) { <<~RUBY }
        #{prelude}def m = yield
        m do
          while true
            break
          end
        end
      RUBY

      it { expect(statements.fetch(3)[:kind]).to eq(:statements) }
    end
    context "with expanded bodies that copy blocks passed to a method that is not expanded" do
      let(:source) { <<~RUBY }
        #{prelude}def held
          @h = 1
          yield
        end
        def twice
          held { 2 }
          yield
        end
        twice { 3 }
        def two
          yield
          yield
        end
        two { held { 4 } }
      RUBY

      let(:held_yield) { children(children(statements.fetch(2), :body).fetch(0), :body).fetch(1) }
      let(:twice_call) { children(children(statements.fetch(3), :body).fetch(0), :body).fetch(0) }
      let(:copied_twice_call) { children(statements.fetch(4), :body).fetch(1) }
      let(:two_block_bodies) { children(statements.fetch(6), :body).drop(1) }
      let(:copied_two_calls) { two_block_bodies.map { children(it, :body).fetch(0) } }
      let(:held_calls) { [twice_call, copied_twice_call, *copied_two_calls] }

      it do
        expect(held_calls.map { it[:kind] }).to all(eq(:call))
        expect(held_yield[:fields].fetch(:callees)).to eql(held_calls.map { children(it, :block).fetch(0).fetch(:id) })
      end
    end

    context "with methods that call each other with blocks and one that yields in a block" do
      let(:source) { <<~RUBY }
        #{prelude}def climb
          descend { yield }
        end
        def descend
          climb { 3 }
          yield
          2
        end
        descend { 1 }
      RUBY

      let(:climb_yields) { nodes_of_kind(statements.fetch(2), :yield) }
      let(:callees) { climb_yields.map { it[:fields].fetch(:callees) } }
      let(:block_ids) { nodes_of_kind(program, :block).map { it.fetch(:id) } }

      it { expect(callees).to have_attributes(size: 1).and(all(have_attributes(size: 3).and(match_array(block_ids)))) }
    end

    context "with a method that passes a block that yields to itself from an expanded block" do
      let(:source) { <<~RUBY }
        #{prelude}def two
          yield
          yield
          2
        end
        def climb
          yield
          two { climb { yield } }
          3
        end
        climb { 1 }
      RUBY

      let(:climb_yields) { nodes_of_kind(statements.fetch(3), :yield) }
      let(:callees) { climb_yields.map { it[:fields].fetch(:callees) } }
      let(:block_ids) { nodes_of_kind(program, :block).map { it.fetch(:id) } }

      it { expect(callees).to have_attributes(size: 3).and(all(have_attributes(size: 3).and(match_array(block_ids)))) }
    end

    context "with expanded blocks that return through ensure clauses whose block yields" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call = Primitive.proc_call
        end
        def closing
          begin
            begin
              yield
            ensure
              yield
            end
          ensure
            closing { yield }
          end
        end
        def two
          yield
          yield
        end
        two { -> { closing { return 1 } }.call }
      RUBY

      let(:closing_yields) { nodes_of_kind(statements.fetch(3), :yield) }
      let(:callees) { closing_yields.map { it[:fields].fetch(:callees) } }
      let(:block_ids) { nodes_of_kind(program, :block).map { it.fetch(:id) } }

      it { expect(callees).to have_attributes(size: 7).and(all(have_attributes(size: 6).and(match_array(block_ids)))) }
    end

    context "with an expanded block that has literals in a default value of a parameter" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call = Primitive.proc_call
        end
        def held(&b) = b.call
        def two
          yield
          yield
        end
        two { |a = held { 1 }, b: -> { 2 }.call| 3 }
      RUBY

      let(:callees) { nodes_of_kind(program, :proc_call).flat_map { it[:fields].fetch(:callees) } }
      let(:block_ids) { nodes_of_kind(program, :block).map { it.fetch(:id) } }
      let(:lambda_ids) { nodes_of_kind(program, :lambda).map { it.fetch(:id) } }

      it { expect(callees - lambda_ids).to have_attributes(size: 2).and(match_array(block_ids)) }
      it { expect(callees - block_ids).to have_attributes(size: 2).and(match_array(lambda_ids)) }
    end

    context "with an expanded block that has a literal in a default value that one of two yields does not evaluate" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call = Primitive.proc_call
        end
        def two
          yield
          yield 4
        end
        two { |a = -> { 1 }.call| 3 }
      RUBY

      let(:proc_call) { nodes_of_kind(program, :proc_call).fetch(0) }
      let(:lambda_ids) { nodes_of_kind(program, :lambda).map { it.fetch(:id) } }

      it { expect(proc_call[:fields].fetch(:callees)).to have_attributes(size: 1).and(eql(lambda_ids)) }
    end

    context "with expanded calls whose ensure clause passes a block and has a way out for each of their blocks" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call = Primitive.proc_call
        end
        def held(&b) = b.call
        def closing
          yield
        ensure
          held { 1 }
        end
        closing { break }
        closing { break }
      RUBY

      let(:callees) { nodes_of_kind(program, :proc_call).flat_map { it[:fields].fetch(:callees) } }
      let(:block_ids) { nodes_of_kind(program, :block).map { it.fetch(:id) } }

      it { expect(callees).to match_array(block_ids) }
    end

    context "with an expanded call that raises through an ensure around it" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        def f = Primitive.raise_exception(CleanupError)
        def m = yield
        begin
          m { f }
        ensure
          1
        end
      RUBY

      let(:begin_node) { statements.fetch(6) }
      let(:inlined) { children(begin_node, :statements).fetch(0) }
      let(:ensure_node) { children(begin_node, :ensure_clause).fetch(0) }

      it do
        expect(inlined[:kind]).to eq(:statements)
        expect(ensure_node[:fields].fetch(:kind)).to eq(:exception)
        expect(ensure_node[:fields].fetch(:source)).to eql(inlined.fetch(:id))
      end
    end

    context "with a call that passes a block that raises through an ensure around the yield" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        def f = Primitive.raise_exception(CleanupError)
        def n
          begin
            yield
          ensure
            1
          end
        end
        n { f }
      RUBY

      let(:begin_node) { children(statements.fetch(6), :body).fetch(1) }
      let(:block_body) { children(begin_node, :statements).fetch(0) }
      let(:ensure_node) { children(begin_node, :ensure_clause).fetch(0) }

      it do
        expect(block_body[:kind]).to eq(:statements)
        expect(ensure_node[:fields].fetch(:kind)).to eq(:exception)
        expect(ensure_node[:fields].fetch(:source)).to eql(block_body.fetch(:id))
      end
    end

    context "with an expanded block that passes a block that breaks through an ensure of an unexpanded method" do
      let(:source) { <<~RUBY }
        #{prelude}def held
          @h = 1
          begin
            yield
          ensure
            5
          end
        end
        def two
          yield
          yield
        end
        two { held { break 4 } }
      RUBY

      let(:held_begin) { children(children(statements.fetch(2), :body).fetch(0), :body).fetch(1) }
      let(:held_yield) { children(held_begin, :statements).fetch(0) }
      let(:held_ensures) { children(held_begin, :ensure_clause) }
      let(:block_bodies) { children(statements.fetch(4), :body).drop(1) }
      let(:held_blocks) { block_bodies.map { children(children(it, :body).fetch(0), :block).fetch(0) } }

      it do
        expect(held_ensures.map { it[:fields].fetch(:kind) }).to eq(%i[break break])
        expect(held_ensures.map { it[:fields].fetch(:source) }).to all(eql(held_yield.fetch(:id)))
        expect(held_ensures.map { it[:fields].fetch(:target) }).to eql(held_blocks.map { it.fetch(:id) })
        expect(held_ensures.map { children(it, :statements).map { it[:fields].fetch(:value) } }).to eq([[5], [5]])
      end
    end

    context "with expanded blocks that pass a block that breaks through an ensure whose clause passes a block" do
      let(:source) { <<~RUBY }
        #{prelude}def held
          @h = 1
          yield
        end
        def closing
          @h = 1
          begin
            yield
          ensure
            held { 5 }
          end
        end
        def two
          yield
          yield
        end
        two { closing { break 4 } }
      RUBY

      let(:held_yield) { children(children(statements.fetch(2), :body).fetch(0), :body).fetch(1) }
      let(:closing_begin) { children(children(statements.fetch(3), :body).fetch(0), :body).fetch(1) }
      let(:closing_blocks) { nodes_of_kind(closing_begin, :block) }

      it do
        expect(closing_blocks.size).to eq(2)
        expect(held_yield[:fields].fetch(:callees)).to match_array(closing_blocks.map { it.fetch(:id) })
      end
    end

    context "with expanded blocks that pass a block that breaks through an ensure whose clause yields in an ensure" do
      let(:source) { <<~RUBY }
        #{prelude}def closing
          @h = 1
          begin
            begin
              yield 1
            ensure
              yield 2
            end
          ensure
            5
          end
        end
        def two
          yield
          yield
        end
        two { closing { break 4 } }
      RUBY

      let(:outer_begin) { children(children(statements.fetch(2), :body).fetch(0), :body).fetch(1) }
      let(:inner_begin) { children(outer_begin, :statements).fetch(0) }
      let(:clause_yields) { nodes_of_kind(inner_begin, :yield).drop(1) }
      let(:closing_blocks) { nodes_of_kind(statements.last, :block) }
      let(:outer_ensures) { children(outer_begin, :ensure_clause) }
      let(:ways) { clause_yields.product(closing_blocks).map { |nodes| nodes.map { it.fetch(:id) } } }

      it do
        expect(clause_yields.size).to eq(2)
        expect(outer_ensures.map { it[:fields].values_at(:source, :target) }).to match_array(ways)
      end
    end

    context "with expanded blocks that pass a block that breaks through an ensure whose clause has inner ensures" do
      let(:source) { <<~RUBY }
        #{prelude}def closing
          @h = 1
          begin
            yield 1
          ensure
            begin
              begin
                yield 2
              ensure
                yield 3
              end
            ensure
              5
            end
          end
        end
        def two
          yield
          yield
        end
        two { closing { break 4 } }
      RUBY

      let(:closing_begin) { children(children(statements.fetch(2), :body).fetch(0), :body).fetch(1) }
      let(:closing_ensures) { children(closing_begin, :ensure_clause) }
      let(:outer_begins) { closing_ensures.map { children(it, :statements).fetch(0) } }
      let(:clause_yields) { outer_begins.map { nodes_of_kind(it, :yield).drop(1) } }
      let(:yield_ids) { clause_yields.map { |nodes| nodes.map { it.fetch(:id) } } }
      let(:block_ids) { nodes_of_kind(statements.last, :block).map { it.fetch(:id) } }
      let(:outer_ensures) { outer_begins.map { children(it, :ensure_clause) } }
      let(:ways) { outer_ensures.map { |nodes| nodes.map { it[:fields].values_at(:source, :target) } } }

      let(:first_ways) { yield_ids.fetch(0).product(block_ids) }
      let(:second_ways) { yield_ids.fetch(1).product(block_ids) }

      it { expect(ways).to match([match_array(first_ways), match_array(second_ways)]) }
    end

    context "with expanded blocks that pass a block that breaks through an ensure whose clause has a closure" do
      let(:source) { <<~RUBY }
        #{prelude}def held
          @h = 1
          yield
        end
        def once = yield(4)
        def closing
          @h = 1
          begin
            yield
          ensure
            once { |x| held { x } }
          end
        end
        def two
          yield
          yield
        end
        two { closing { break 4 } }
      RUBY

      let(:closing_scope) { children(statements.fetch(4), :body).fetch(0) }
      let(:definitions) { children(closing_scope, :variables).select { it[:fields].fetch(:name) == :x } }
      let(:environments) { nodes_of_kind(closing_scope, :environment) }

      it do
        expect(definitions.size).to eq(2)
        expect(environments.map { it[:fields].fetch(:variables) }).to match_array(definitions.map { [it.fetch(:id)] })
      end
    end

    context "with an expanded call whose block calls the method again and breaks through an ensure" do
      let(:source) { <<~RUBY }
        #{prelude}def two
          yield
          yield
        end
        def visit
          yield
          two do
            visit do
              begin
                yield
              ensure
                5
              end
              break 4
            end
          end
          6
        end
        visit { 3 }
      RUBY

      let(:definitions) { statements.values_at(3, 4) }
      let(:clause_yields) { nodes_of_kind(definitions.last, :yield).drop(1).map { it.fetch(:id) } }
      let(:block_ids) { definitions.flat_map { nodes_of_kind(it, :block) }.map { it.fetch(:id) } }
      let(:ensures) { nodes_of_kind(definitions.last, :ensure).select { it[:fields].fetch(:kind) == :break } }
      let(:ways) { ensures.map { it[:fields].values_at(:source, :target) } }

      it { expect(ways).to match_array(clause_yields.product(block_ids)) }
    end

    context "with an expanded call whose block makes a lambda that returns through an ensure" do
      let(:source) { <<~RUBY }
        #{prelude}def two
          yield
          yield
        end
        def held
          @h = 1
          yield
        end
        two do
          finish = -> do
            held { return 4 }
          ensure
            5
          end
          finish.call
        end
      RUBY

      let(:lambda_nodes) { nodes_of_kind(statements.last, :lambda) }
      let(:ensures) { lambda_nodes.map { |node| nodes_of_kind(node, :ensure) } }
      let(:returns) { ensures.map { |nodes| nodes.select { it[:fields].fetch(:kind) == :return } } }
      let(:targets) { returns.map { |nodes| nodes.map { it[:fields].fetch(:target) } } }

      it { expect(targets).to eq(lambda_nodes.map { [it.fetch(:id)] }) }
    end

    context "with an expanded method that passes a block that breaks through an ensure of an unexpanded method" do
      let(:source) { <<~RUBY }
        #{prelude}def held
          @h = 1
          begin
            yield
          ensure
            5
          end
        end
        def once
          yield
          held { break 4 }
        end
        once { 3 }
      RUBY

      let(:held_begin) { children(children(statements.fetch(2), :body).fetch(0), :body).fetch(1) }
      let(:held_ensures) { children(held_begin, :ensure_clause) }
      let(:held_blocks) { nodes_of_kind(scope, :block) }

      it do
        expect(held_blocks.size).to eq(2)
        expect(held_ensures.map { it[:fields].fetch(:kind) }).to eq(%i[break break])
        expect(held_ensures.map { it[:fields].fetch(:target) }).to match_array(held_blocks.map { it.fetch(:id) })
      end
    end

    context "with an expanded method that passes a block that breaks through an ensure in the block" do
      let(:source) { <<~RUBY }
        #{prelude}def held
          @h = 1
          yield
        end
        def once
          yield
          held do
            break 4
          ensure
            5
          end
        end
        once { 3 }
      RUBY

      let(:held_blocks) { nodes_of_kind(scope, :block) }
      let(:block_ensures) { held_blocks.map { nodes_of_kind(it, :ensure) } }

      it do
        expect(held_blocks.size).to eq(2)
        expect(block_ensures.map { |nodes| nodes.map { it[:fields].fetch(:target) } })
          .to eq(held_blocks.map { [it.fetch(:id)] })
      end
    end

    context "with an expanded call whose block breaks out of a method that an unexpanded call shares" do
      let(:source) { <<~RUBY }
        #{prelude}def closing
          yield
        ensure
          1
        end
        def pass(&block) = closing(&block)
        t = true
        closing do
          break 2 if t
          4
        end
        pass { 3 }
      RUBY

      let(:begin_node) { children(children(statements.fetch(2), :body).fetch(0), :body).fetch(0) }
      let(:ensures) { children(begin_node, :ensure_clause) }

      it { expect(ensures.map { it[:fields].fetch(:kind) }).to eq(%i[normal]) }
    end

    context "with expanded and unexpanded calls whose blocks break out of one method" do
      let(:source) { <<~RUBY }
        #{prelude}def closing
          yield
        ensure
          1
        end
        def pass(&block) = closing(&block)
        t = true
        closing do
          break 2 if t
          4
        end
        pass do
          break 3 if t
          4
        end
      RUBY

      let(:begin_node) { children(children(statements.fetch(2), :body).fetch(0), :body).fetch(0) }
      let(:ensures) { children(begin_node, :ensure_clause) }
      let(:breaks) { ensures.select { it[:fields].fetch(:kind) == :break } }
      let(:passed_block) { children(statements.last, :block).fetch(0) }

      it { expect(breaks.map { it[:fields].fetch(:target) }).to eq([passed_block.fetch(:id)]) }
    end

    context "with an expanded call whose block breaks in a clause that a later expansion removes" do
      let(:source) { <<~RUBY }
        #{prelude}def outer
          begin
            4
          ensure
            yield
          end
        ensure
          inner { break }
        end
        def inner
          yield
        ensure
          1
        end
        outer { outer { break } }
      RUBY

      let(:begin_node) { children(children(statements.fetch(4), :body).fetch(0), :body).fetch(0) }

      it { expect(children(begin_node, :ensure_clause)).to be_empty }
    end

    context "with an ensure clause that raises in another one and expanded calls whose blocks return" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        def boom = Primitive.raise_exception(CleanupError)
        def closing(t)
          begin
            yield
          ensure
            boom if t
          end
        ensure
          1
        end
        def first(t)
          closing(t) { return 2 if t }
          3
        end
        def second(t)
          closing(t) { return 4 if t }
          5
        end
        first(true)
        second(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :second }, :body).fetch(0) }
      let(:begin_node) { nodes_of_kind(method_scope, :begin).fetch(0) }
      let(:clauses) { children(begin_node, :ensure_clause) }
      let(:exception_way) { clauses.find { it[:fields].fetch(:kind) == :exception } }
      let(:source_id) { exception_way&.dig(:fields, :source) }
      let(:calls) { nodes_of_kind(begin_node, :call).select { it[:fields].fetch(:name) == :boom } }

      it { expect(calls.map { it.fetch(:id) }).to include(source_id) }
    end

    context "with an ensure clause that calls a method of nil in another one and expanded calls whose blocks return" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class NoMethodError < Exception
        end
        class NilClass
        end
        class Integer
          def value = 1
        end
        def one(t)
          1 if t
        end
        def closing(t)
          begin
            yield
          ensure
            one(t).value
          end
        ensure
          2
        end
        def first(t)
          closing(t) { return 3 if t }
          4
        end
        def second(t)
          closing(t) { return 5 if t }
          6
        end
        first(true)
        second(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :second }, :body).fetch(0) }
      let(:begin_node) { nodes_of_kind(method_scope, :begin).fetch(0) }
      let(:clauses) { children(begin_node, :ensure_clause) }
      let(:exception_way) { clauses.find { it[:fields].fetch(:kind) == :exception } }
      let(:source_id) { exception_way&.dig(:fields, :source) }
      let(:calls) { nodes_of_kind(begin_node, :call).select { it[:fields].fetch(:name) == :value } }

      it { expect(calls.map { it.fetch(:id) }).to include(source_id) }
    end

    context "with an ensure clause that calls a native method that raises in another one and expanded calls" do
      let(:source) { <<~RUBY }
        #{prelude}class Object
          Primitive.native_def :probe, function: :probe, returns: Int, parameters: {}, raises: [Fault]
        end
        class Exception
          def initialize = nil
        end
        class Fault < Exception
        end
        class Integer
        end
        def closing(t)
          begin
            yield
          ensure
            probe if t
          end
        ensure
          1
        end
        def first(t)
          closing(t) { return 2 if t }
          3
        end
        def second(t)
          closing(t) { return 4 if t }
          5
        end
        first(true)
        second(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :second }, :body).fetch(0) }
      let(:begin_node) { nodes_of_kind(method_scope, :begin).fetch(0) }
      let(:clauses) { children(begin_node, :ensure_clause) }

      it { expect(clauses.map { it[:fields].fetch(:kind) }).to eq(%i[exception normal return]) }
    end

    context "with an ensure clause that yields in another one and expanded calls whose blocks raise and do not raise" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        def boom = Primitive.raise_exception(CleanupError)
        def closing(t)
          begin
            yield 1
          ensure
            yield 2
          end
        ensure
          1
        end
        def first(t)
          closing(t) do |x|
            return x if t
            boom if t
            x
          end
        end
        def second(t) = closing(t) { |x| x }
        first(true)
        second(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :second }, :body).fetch(0) }
      let(:begin_node) { nodes_of_kind(method_scope, :begin).fetch(0) }
      let(:clauses) { children(begin_node, :ensure_clause) }

      it { expect(clauses.map { it[:fields].fetch(:kind) }).to eq(%i[normal]) }
    end

    context "with an expanded call whose block does not raise and a rescue clause for another exception of the class" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        def boom = Primitive.raise_exception(CleanupError)
        def closing(t)
          begin
            yield 1
          ensure
            yield 2
          end
          begin
            boom if t
          rescue CleanupError
            3
          end
        ensure
          1
        end
        def first(t)
          closing(t) do |x|
            return x if t
            boom if t
            x
          end
        end
        def second(t) = closing(t) { |x| x }
        first(true)
        second(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :second }, :body).fetch(0) }
      let(:begin_node) { nodes_of_kind(method_scope, :begin).fetch(0) }
      let(:clauses) { children(begin_node, :ensure_clause) }

      it { expect(clauses.map { it[:fields].fetch(:kind) }).to eq(%i[normal]) }
    end

    context "with an expanded call whose block does not raise and a rescue clause that raises another exception" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        class OtherError < Exception
        end
        def boom = Primitive.raise_exception(CleanupError)
        def closing(t)
          begin
            yield 1
          ensure
            yield 2
          end
          begin
            Primitive.raise_exception(OtherError) if t
          rescue OtherError
            boom if t
          end
        ensure
          1
        end
        def first(t)
          closing(t) do |x|
            return x if t
            boom if t
            x
          end
        end
        def second(t) = closing(t) { |x| x }
        first(true)
        second(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :second }, :body).fetch(0) }
      let(:begin_node) { nodes_of_kind(method_scope, :begin).fetch(0) }
      let(:clauses) { children(begin_node, :ensure_clause) }

      it { expect(clauses.map { it[:fields].fetch(:kind) }).to eq(%i[normal]) }
    end

    context "with an expanded call whose block does not raise and a call to a method that another block raises in" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        def boom = Primitive.raise_exception(CleanupError)
        def again(t)
          yield
          again(t) { 3 } if t
        end
        def closing(t)
          begin
            yield 1
          ensure
            yield 2
          end
          again(t) { 4 }
        ensure
          1
        end
        def first(t)
          closing(t) do |x|
            return x if t
            boom if t
            x
          end
        end
        def second(t) = closing(t) { |x| x }
        first(true)
        second(true)
        again(true) do
          boom if true
          5
        end
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :second }, :body).fetch(0) }
      let(:begin_node) { nodes_of_kind(method_scope, :begin).fetch(0) }
      let(:clauses) { children(begin_node, :ensure_clause) }

      it { expect(clauses.map { it[:fields].fetch(:kind) }).to eq(%i[normal]) }
    end

    context "with an ensure clause that raises in another one and an expanded block that passes a block that breaks" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class CleanupError < Exception
        end
        def boom = Primitive.raise_exception(CleanupError)
        def closing(t)
          begin
            yield
          ensure
            boom if t
          end
        ensure
          1
        end
        def twice
          yield
          yield
        end
        def second(t) = twice { closing(t) { break if t } }
        closing(true) { 2 }
        second(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :second }, :body).fetch(0) }
      let(:begin_node) { nodes_of_kind(method_scope, :begin).fetch(0) }
      let(:clauses) { children(begin_node, :ensure_clause) }

      it { expect(clauses.map { it[:fields].fetch(:kind) }).to eq(%i[break exception normal]) }
    end

    context "with expanded calls to a method whose copy other blocks that break and return share" do
      let(:source) { <<~RUBY }
        #{prelude}def m
          begin
            yield
          ensure
            1
          end
        end
        def c(t)
          m { 7 }
          m do
            return 5 if t
            6
          end
        end
        t = true
        m { 2 }
        m do
          break 3 if t
          4
        end
        c(t)
      RUBY

      let(:c_scope) { children(statements.fetch(3), :body).fetch(0) }
      let(:inlined_calls) { [statements.fetch(5), children(c_scope, :body).fetch(0)] }
      let(:begin_nodes) { inlined_calls.map { children(it, :body).fetch(1) } }
      let(:ensure_kinds) { begin_nodes.map { |node| children(node, :ensure_clause).map { it[:fields].fetch(:kind) } } }

      it do
        expect(inlined_calls.map { it[:kind] }).to all(eq(:statements))
        expect(ensure_kinds).to eq([%i[normal], %i[normal]])
      end
    end

    context "with expanded calls to a method whose block yields to blocks that return, break and do not jump" do
      let(:source) { <<~RUBY }
        #{prelude}def closing
          yield
        ensure
          1
        end
        def around = closing { yield }
        def leave(t)
          around { return 2 if t }
          around { break 3 if t }
          around { 4 }
        end
        leave(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :leave }, :body).fetch(0) }
      let(:clauses) { nodes_of_kind(method_scope, :begin).map { children(it, :ensure_clause) } }
      let(:ensure_kinds) { clauses.map { |nodes| nodes.map { it[:fields].fetch(:kind) }.sort } }

      it { expect(ensure_kinds).to eq([%i[normal return], %i[break normal], %i[normal]]) }
    end

    context "with expanded calls whose blocks call a method with a block that returns and with one that does not" do
      let(:source) { <<~RUBY }
        #{prelude}def closing
          yield
        ensure
          1
        end
        def once = yield
        def leave(t)
          closing { once { return 2 if t } }
          closing { once { 3 } }
        end
        leave(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :leave }, :body).fetch(0) }
      let(:clauses) { nodes_of_kind(method_scope, :begin).map { children(it, :ensure_clause) } }
      let(:ensure_kinds) { clauses.map { |nodes| nodes.map { it[:fields].fetch(:kind) }.sort } }

      it { expect(ensure_kinds).to eq([%i[normal return], %i[normal]]) }
    end

    context "with an expanded call whose block passes a block that breaks an expanded call in it" do
      let(:source) { <<~RUBY }
        #{prelude}def closing
          yield
        ensure
          1
        end
        def leave(t) = closing { closing { break 2 if t } }
        leave(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :leave }, :body).fetch(0) }
      let(:clauses) { nodes_of_kind(method_scope, :begin).map { children(it, :ensure_clause) } }
      let(:ensure_kinds) { clauses.map { |nodes| nodes.map { it[:fields].fetch(:kind) }.sort } }

      it { expect(ensure_kinds).to eq([%i[normal], %i[break normal]]) }
    end

    context "with an expanded call whose block calls a method that passes on a block that breaks" do
      let(:source) { <<~RUBY }
        #{prelude}class Proc
          def call(...) = Primitive.proc_call(...)
        end
        def closing
          yield
        ensure
          1
        end
        def held(&block) = block.call
        def around(&block) = closing { held(&block) }
        def leave(t) = closing { around { break 2 if t; 3 } }
        leave(true)
      RUBY

      let(:method_scope) { children(statements.find { it[:fields][:name] == :leave }, :body).fetch(0) }
      let(:clauses) { nodes_of_kind(method_scope, :begin).map { children(it, :ensure_clause) } }
      let(:ensure_kinds) { clauses.map { |nodes| nodes.map { it[:fields].fetch(:kind) }.sort } }

      it { expect(ensure_kinds).to eq([%i[exception normal]]) }
    end

    context "with calls that pass a block to a receiver that may be nil" do
      let(:source) { <<~RUBY }
        #{prelude}class NilClass
          Primitive.native_def :typed, function: :typed, returns: Int, parameters: { self: nil, size: Float }
        end
        class Integer
          def missing(size) = yield
          def typed(size) = yield
        end
        c = true
        y = c ? 1 : nil
        y.missing(1) { 2 }
        y.typed(1) { 3 }
      RUBY

      it { expect(statements.last(2).map { it[:kind] }).to eq(%i[statements call]) }
    end

    context "with an expanded call whose variables a closure can capture" do
      let(:closure_prelude) { <<~RUBY }
        #{prelude}class Object
          Primitive.builtin_def :proc, returns: Proc, parameters: {}
          def each_to(flag)
            while flag
              yield 1
            end
          end
        end
      RUBY
      let(:environments) { nodes_of_kind(program, :environment) }
      let(:environment_variables) { environments.map { it[:fields].fetch(:variables) } }
      let(:while_node) { nodes_of_kind(program, :while).last }
      let(:inlined_body) { children(while_node, :statements).fetch(0) }
      let(:variable_ids) { ->(name) { variable_definitions.select { it[:fields][:name] == name }.map { it[:id] } } }

      context "with a variable of the block" do
        let(:source) { <<~RUBY }
          #{closure_prelude}each_to(true) do |k|
            t = k
            $last = proc { t }
          end
        RUBY

        it { expect(children(inlined_body, :body).fetch(0)).to include(kind: :environment) }
        it { expect(environment_variables).to eq([variable_ids.call(:t)]) }
        it { expect(environments.fetch(0)[:fields]).to include(number: nil, outer: nil, regions: []) }
      end

      context "with a variable of the called method" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Object
            def keep
              count = 0
              $last = proc { count }
              yield
            end
          end
          keep { 1 }
        RUBY

        let(:inlined_call) { statements.last }

        it { expect(children(inlined_call, :body).fetch(0)).to include(kind: :environment) }
        it { expect(environment_variables).to eq([variable_ids.call(:count)]) }
      end

      context "with a variable of a method that an expanded method calls" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Object
            def keep(flag)
              count = 1 if flag
              $last = proc { count }
              yield
            end
            def run(flag)
              keep(flag) { 2 }
              yield
            end
          end
          run(true) { 3 }
        RUBY

        let(:writes) { nodes_of_kind(statements.last, :write) }
        let(:target_variables) { writes.map { children(it, :target).fetch(0)[:fields][:variable] } }

        it { expect(target_variables.count(variable_ids.call(:count).fetch(0))).to eq(2) }
      end

      context "with a variable of a method that a block of an expanded method calls" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Object
            def keep(flag)
              count = 1 if flag
              $last = proc { count }
              yield
            end
            def visit(flag)
              yield
              visit(flag) { keep(flag) { 2 } } if flag
            end
            def run(flag)
              visit(flag) { 3 }
              yield
            end
          end
          run(true) { 4 }
        RUBY

        let(:writes) { nodes_of_kind(statements.last, :write) }
        let(:target_variables) { writes.map { children(it, :target).fetch(0)[:fields][:variable] } }

        it { expect(target_variables.count(variable_ids.call(:count).fetch(0))).to eq(2) }
      end

      context "with a variable of a block that an expanded method calls" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Object
            def keep_each(flag)
              each_to(flag) do |k|
                t = k
                $last = proc { t }
              end
              yield
            end
          end
          keep_each(true) { 1 }
        RUBY

        let(:inlined_environments) { nodes_of_kind(statements.last, :environment) }

        it { expect(inlined_environments.map { it[:fields].fetch(:variables) }).to eq([variable_ids.call(:t)]) }
        it { expect(children(inlined_body, :body).fetch(0)).to eq(inlined_environments.fetch(0)) }
      end

      context "with a variable of a block that a default value calls a method with" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Object
            def evaluate = yield
            def keep(value = evaluate { count = 1; $last = -> { count }; 2 }) = yield(value)
          end
          keep { |value| value }
        RUBY

        let(:inlined_environments) { nodes_of_kind(statements.last, :environment) }
        let(:inlined_default) { nodes_of_kind(statements.last, :statements).fetch(1) }
        let(:inlined_block) { children(inlined_default, :body).last }

        it { expect(inlined_environments.map { it[:fields].fetch(:variables) }).to eq([variable_ids.call(:count)]) }
        it { expect(children(inlined_block, :body).fetch(0)).to eq(inlined_environments.fetch(0)) }
      end

      context "with a block that the expansion removes" do
        let(:source) { <<~RUBY }
          #{closure_prelude}class Object
            def run = yield
          end
          each_to(true) do |k|
            t = k
            run { t }
          end
        RUBY

        it { expect(environments).to be_empty }
      end

      context "with variables that no closure captures" do
        let(:source) { <<~RUBY }
          #{closure_prelude}each_to(true) do |k|
            t = k
            $last = proc { 1 }
          end
        RUBY

        it { expect(environments).to be_empty }
      end
    end
  end
end
