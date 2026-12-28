# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

# Long examples keep all checks for one input together so the compiler runs once per input.
RSpec.describe BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST do
  include BrastTree

  describe "#run" do
    subject(:tree) { described_class.new(bareruby_ast).run.result.to_tree }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }

    let(:bareruby_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }
    let(:self_definition) { variable_definitions.fetch(0) }

    context "with an if without syntax sugar" do
      let(:source) { <<~RUBY }
        if A
          1
        else
          2
        end
      RUBY

      let(:if_node) { statements.fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:integer_node2) { children(if_node, :subsequent).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(tree[:kind]).to eq(:root)
        expect(tree[:line]).to be_nil
        expect(tree[:fields].compact).to be_empty
        expect(children(tree, :programs).size).to eq(1)

        expect(program[:kind]).to eq(:program)
        expect(program[:line]).to eql(1)
        expect(program[:fields].compact.size).to eq(1)
        expect(program[:fields].fetch(:path)).to eq("main.rb")
        expect(children(program, :scope).size).to eq(1)

        expect(scope[:kind]).to eq(:scope)
        expect(scope[:line]).to eql(1)
        expect(scope[:fields].compact).to be_empty
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(1)
        expect(if_node[:fields].compact).to be_empty
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with an unless with else" do
      let(:source) { <<~RUBY }
        unless A
          1
        else
          2
        end
      RUBY

      let(:if_node) { statements.fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:integer_node2) { children(if_node, :subsequent).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(1)
        expect(if_node[:fields].compact).to be_empty
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(4)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with an unless without else" do
      let(:source) { <<~RUBY }
        unless A
          1
        end
      RUBY

      let(:if_node) { statements.fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :subsequent).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(1)
        expect(if_node[:fields].compact).to be_empty
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with an unless in the body of an unless" do
      let(:source) { <<~RUBY }
        unless A
          unless B
            1
          end
        end
      RUBY

      let(:if_node) { statements.fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:if_node2) { children(if_node, :subsequent).fetch(0) }
      let(:constant_read_node2) { children(if_node2, :predicate).fetch(0) }
      let(:integer_node) { children(if_node2, :subsequent).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(1)
        expect(if_node[:fields].compact).to be_empty
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(if_node2[:kind]).to eq(:if)
        expect(if_node2[:line]).to eql(2)
        expect(if_node2[:fields].compact).to be_empty
        expect(populated_blocks(if_node2).keys).to contain_exactly(:predicate, :subsequent)
        expect(if_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node2, :predicate).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(2)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(if_node2[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node2, :subsequent).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(3)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a modifier unless in a method body" do
      let(:source) { <<~RUBY }
        def m
          1 unless A
        end
      RUBY

      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(1) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:if_node) { children(m_method_scope, :body).fetch(0) }
      let(:constant_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :subsequent).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body)
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(2)
        expect(if_node[:fields].compact).to be_empty
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(2)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be_nil
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with a rescue modifier" do
      let(:source) { "1 rescue 2" }
      let(:begin_node) { statements.fetch(0) }
      let(:integer_node) { children(begin_node, :statements).fetch(0) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }
      let(:integer_node2) { children(rescue_node, :statements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(begin_node[:kind]).to eq(:begin)
        expect(begin_node[:line]).to eql(1)
        expect(begin_node[:fields].compact).to be_empty
        expect(populated_blocks(begin_node).keys).to contain_exactly(:statements, :rescue_clauses)
        expect(begin_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(begin_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(begin_node[:blocks][:rescue_clauses][:reachable]).to be_nil
        expect(children(begin_node, :rescue_clauses).size).to eq(1)

        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:line]).to eql(1)
        expect(rescue_node[:fields].compact).to be_empty
        expect(populated_blocks(rescue_node).keys).to contain_exactly(:statements)
        expect(rescue_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(rescue_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a rescue modifier whose rescue expression retries" do
      let(:source) { "1 rescue (2; retry)" }

      let(:begin_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id)) }
    end

    context "with a rescue modifier that retries in the rescue expression of another one that retries" do
      let(:source) { "1 rescue ((2 rescue retry); retry)" }

      let(:begin_nodes) { nodes_of_kind(tree, :begin) }
      let(:retry_nodes) { nodes_of_kind(tree, :retry) }
      let(:retry_targets) { retry_nodes.map { it[:fields].fetch(:target) } }

      it { expect(retry_targets).to match([begin_nodes.fetch(1).fetch(:id), begin_nodes.fetch(0).fetch(:id)]) }
    end

    context "with a rescue modifier whose rescue expression retries the begin of a rescue clause in it" do
      let(:source) { <<~RUBY }
        1 rescue begin
          2
        rescue
          retry
        end
      RUBY

      let(:inner_begin_node) { nodes_of_kind(tree, :begin).fetch(1) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(inner_begin_node.fetch(:id)) }
    end

    context "with a class with a superclass whose body reads a constant" do
      let(:source) { <<~RUBY }
        class A < B
          C
        end
      RUBY

      let(:class_node) { statements.fetch(0) }
      let(:constant_read_node) { children(class_node, :constant_path).fetch(0) }
      let(:scope_node) { children(class_node, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:call_node) { children(scope_node, :body).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:constant_read_node2) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node3) { children(scope_node, :body).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(class_node[:kind]).to eq(:class)
        expect(class_node[:line]).to eql(1)
        expect(class_node[:fields].compact).to be_empty
        expect(populated_blocks(class_node).keys).to contain_exactly(:constant_path, :body)
        expect(class_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(1)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(2)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:include)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(1)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:B)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(2)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
      end
    end

    context "with assignments to an attribute, to an index and to an attribute with safe navigation" do
      let(:source) { <<~RUBY }
        A.x = 1
        A[2] = 3
        A&.x = 4
      RUBY

      let(:x_call) { statements.fetch(0) }
      let(:operator_call) { statements.fetch(1) }
      let(:x_call2) { statements.fetch(2) }
      let(:constant_read_node) { children(x_call, :receiver).fetch(0) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:constant_read_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node3, :value).fetch(0) }
      let(:constant_read_node3) { children(x_call2, :receiver).fetch(0) }
      let(:argument_node4) { children(x_call2, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node4, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(1)
        expect(x_call[:fields].compact.size).to eq(4)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(x_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(2)
        expect(operator_call[:fields].compact.size).to eq(4)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(2)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(2)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(2)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(2)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(x_call2[:kind]).to eq(:call)
        expect(x_call2[:line]).to eql(3)
        expect(x_call2[:fields].compact.size).to eq(4)
        expect(x_call2[:fields].fetch(:name)).to eq(:x=)
        expect(x_call2[:fields].fetch(:safe_navigation)).to be(true)
        expect(x_call2[:fields].fetch(:forwarding)).to be(false)
        expect(x_call2[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(x_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call2, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(3)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(x_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(x_call2, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(3)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(3)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node4)).to be_empty
      end
    end

    context "with operator assignments to a local, an instance, a global, a class variable and constants" do
      let(:source) { <<~RUBY }
        a = 1
        a += 2
        @b -= 3
        $c *= 4
        @@d /= 5
        E %= 6
        F::G += 7
      RUBY

      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(0) }
      let(:write_a2) { statements.fetch(1) }
      let(:assignment) { statements.fetch(2) }
      let(:assignment2) { statements.fetch(3) }
      let(:assignment3) { statements.fetch(4) }
      let(:assignment4) { statements.fetch(5) }
      let(:assignment5) { statements.fetch(6) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:integer_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a2, :target).fetch(0) }
      let(:call_node) { children(write_a2, :value).fetch(0) }
      let(:local_variable_read_node) { children(call_node, :receiver).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node, :value).fetch(0) }
      let(:instance_variable_target_node) { children(assignment, :target).fetch(0) }
      let(:call_node2) { children(assignment, :value).fetch(0) }
      let(:instance_variable_read_node) { children(call_node2, :receiver).fetch(0) }
      let(:argument_node2) { children(call_node2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node2, :value).fetch(0) }
      let(:global_variable_target_node) { children(assignment2, :target).fetch(0) }
      let(:call_node3) { children(assignment2, :value).fetch(0) }
      let(:global_variable_read_node) { children(call_node3, :receiver).fetch(0) }
      let(:argument_node3) { children(call_node3, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node3, :value).fetch(0) }
      let(:class_variable_target_node) { children(assignment3, :target).fetch(0) }
      let(:call_node4) { children(assignment3, :value).fetch(0) }
      let(:class_variable_read_node) { children(call_node4, :receiver).fetch(0) }
      let(:argument_node4) { children(call_node4, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node4, :value).fetch(0) }
      let(:constant_target_node) { children(assignment4, :target).fetch(0) }
      let(:call_node5) { children(assignment4, :value).fetch(0) }
      let(:constant_read_node) { children(call_node5, :receiver).fetch(0) }
      let(:argument_node5) { children(call_node5, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node5, :value).fetch(0) }
      let(:constant_target_node2) { children(assignment5, :target).fetch(0) }
      let(:constant_read_node2) { children(constant_target_node2, :receiver).fetch(0) }
      let(:call_node6) { children(assignment5, :value).fetch(0) }
      let(:constant_read_node3) { children(call_node6, :receiver).fetch(0) }
      let(:constant_read_node4) { children(constant_read_node3, :receiver).fetch(0) }
      let(:argument_node6) { children(call_node6, :arguments).fetch(0) }
      let(:integer_node7) { children(argument_node6, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(1)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(7)

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(1)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_a2[:kind]).to eq(:write)
        expect(write_a2[:line]).to eql(2)
        expect(write_a2[:fields].compact).to be_empty
        expect(populated_blocks(write_a2).keys).to contain_exactly(:target, :value)
        expect(write_a2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a2, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(2)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:+)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(2)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(3)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node[:line]).to eql(3)
        expect(instance_variable_target_node[:fields].compact.size).to eq(1)
        expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@b)
        expect(populated_blocks(instance_variable_target_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(3)
        expect(call_node2[:fields].compact.size).to eq(4)
        expect(call_node2[:fields].fetch(:name)).to eq(:-)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(instance_variable_read_node[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node[:line]).to eql(3)
        expect(instance_variable_read_node[:fields].compact.size).to eq(1)
        expect(instance_variable_read_node[:fields].fetch(:name)).to eq(:@b)
        expect(populated_blocks(instance_variable_read_node)).to be_empty
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(3)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(4)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(global_variable_target_node[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node[:line]).to eql(4)
        expect(global_variable_target_node[:fields].compact.size).to eq(1)
        expect(global_variable_target_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_target_node)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(4)
        expect(call_node3[:fields].compact.size).to eq(4)
        expect(call_node3[:fields].fetch(:name)).to eq(:*)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node3, :receiver).size).to eq(1)

        expect(global_variable_read_node[:kind]).to eq(:global_variable_read)
        expect(global_variable_read_node[:line]).to eql(4)
        expect(global_variable_read_node[:fields].compact.size).to eq(1)
        expect(global_variable_read_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_read_node)).to be_empty
        expect(call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(4)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(4)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(assignment3[:kind]).to eq(:write)
        expect(assignment3[:line]).to eql(5)
        expect(assignment3[:fields].compact).to be_empty
        expect(populated_blocks(assignment3).keys).to contain_exactly(:target, :value)
        expect(assignment3[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment3, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(5)
        expect(class_variable_target_node[:fields].compact.size).to eq(1)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@d)
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(assignment3[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment3, :value).size).to eq(1)

        expect(call_node4[:kind]).to eq(:call)
        expect(call_node4[:line]).to eql(5)
        expect(call_node4[:fields].compact.size).to eq(4)
        expect(call_node4[:fields].fetch(:name)).to eq(:/)
        expect(call_node4[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node4[:fields].fetch(:forwarding)).to be(false)
        expect(call_node4[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node4).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node4, :receiver).size).to eq(1)

        expect(class_variable_read_node[:kind]).to eq(:class_variable_read)
        expect(class_variable_read_node[:line]).to eql(5)
        expect(class_variable_read_node[:fields].compact.size).to eq(1)
        expect(class_variable_read_node[:fields].fetch(:name)).to eq(:@@d)
        expect(populated_blocks(class_variable_read_node)).to be_empty
        expect(call_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node4, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(5)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(5)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(5)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(assignment4[:kind]).to eq(:write)
        expect(assignment4[:line]).to eql(6)
        expect(assignment4[:fields].compact).to be_empty
        expect(populated_blocks(assignment4).keys).to contain_exactly(:target, :value)
        expect(assignment4[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment4, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(6)
        expect(constant_target_node[:fields].compact.size).to eq(2)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:E)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(assignment4[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment4, :value).size).to eq(1)

        expect(call_node5[:kind]).to eq(:call)
        expect(call_node5[:line]).to eql(6)
        expect(call_node5[:fields].compact.size).to eq(4)
        expect(call_node5[:fields].fetch(:name)).to eq(:%)
        expect(call_node5[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node5[:fields].fetch(:forwarding)).to be(false)
        expect(call_node5[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node5).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node5, :receiver).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:E)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(call_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node5, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(6)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(6)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(6)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(assignment5[:kind]).to eq(:write)
        expect(assignment5[:line]).to eql(7)
        expect(assignment5[:fields].compact).to be_empty
        expect(populated_blocks(assignment5).keys).to contain_exactly(:target, :value)
        expect(assignment5[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment5, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(7)
        expect(constant_target_node2[:fields].compact.size).to eq(2)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:G)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_target_node2).keys).to contain_exactly(:receiver)
        expect(constant_target_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_target_node2, :receiver).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(7)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:F)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(assignment5, :value).size).to eq(1)

        expect(call_node6[:kind]).to eq(:call)
        expect(call_node6[:line]).to eql(7)
        expect(call_node6[:fields].compact.size).to eq(4)
        expect(call_node6[:fields].fetch(:name)).to eq(:+)
        expect(call_node6[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node6[:fields].fetch(:forwarding)).to be(false)
        expect(call_node6[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node6).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node6[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node6, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(7)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:G)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(true)
        expect(populated_blocks(constant_read_node3).keys).to contain_exactly(:receiver)
        expect(constant_read_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_read_node3, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(7)
        expect(constant_read_node4[:fields].compact.size).to eq(2)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:F)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node4)).to be_empty
        expect(call_node6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node6, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(7)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(7)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(7)
        expect(populated_blocks(integer_node7)).to be_empty
      end
    end

    context "with operator assignments to an attribute, to an attribute with safe navigation and to an index" do
      let(:source) { <<~RUBY }
        A.x += 1
        A&.y -= 2
        A[3] *= 4
      RUBY

      let(:return_value) { variable_definitions.fetch(1) }
      let(:return_value2) { variable_definitions.fetch(2) }
      let(:return_value3) { variable_definitions.fetch(3) }
      let(:return_value4) { variable_definitions.fetch(4) }
      let(:statements_node) { statements.fetch(0) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:x_call) { children(statements_node, :body).fetch(1) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:statements_node2) { statements.fetch(1) }
      let(:write_return_value2) { children(statements_node2, :body).fetch(0) }
      let(:y_call) { children(statements_node2, :body).fetch(1) }
      let(:argument_node2) { children(y_call, :arguments).fetch(0) }
      let(:statements_node3) { statements.fetch(2) }
      let(:write_return_value3) { children(statements_node3, :body).fetch(0) }
      let(:write_return_value4) { children(statements_node3, :body).fetch(1) }
      let(:operator_call) { children(statements_node3, :body).fetch(2) }
      let(:argument_node3) { children(operator_call, :arguments).fetch(0) }
      let(:argument_node4) { children(operator_call, :arguments).fetch(1) }
      let(:operator_call2) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_return_value, :target).fetch(0) }
      let(:constant_read_node) { children(write_return_value, :value).fetch(0) }
      let(:local_variable_read_node) { children(x_call, :receiver).fetch(0) }
      let(:call_node) { children(argument_node, :value).fetch(0) }
      let(:call_node2) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_read_node2) { children(call_node2, :receiver).fetch(0) }
      let(:argument_node5) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_return_value2, :target).fetch(0) }
      let(:constant_read_node2) { children(write_return_value2, :value).fetch(0) }
      let(:local_variable_read_node3) { children(y_call, :receiver).fetch(0) }
      let(:call_node3) { children(argument_node2, :value).fetch(0) }
      let(:call_node4) { children(call_node3, :receiver).fetch(0) }
      let(:local_variable_read_node4) { children(call_node4, :receiver).fetch(0) }
      let(:argument_node6) { children(call_node3, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_return_value3, :target).fetch(0) }
      let(:constant_read_node3) { children(write_return_value3, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_return_value4, :target).fetch(0) }
      let(:integer_node3) { children(write_return_value4, :value).fetch(0) }
      let(:local_variable_read_node5) { children(operator_call, :receiver).fetch(0) }
      let(:local_variable_read_node6) { children(argument_node3, :value).fetch(0) }
      let(:argument_node7) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node7, :value).fetch(0) }
      let(:call_node5) { children(operator_call2, :receiver).fetch(0) }
      let(:local_variable_read_node7) { children(call_node5, :receiver).fetch(0) }
      let(:argument_node8) { children(call_node5, :arguments).fetch(0) }
      let(:local_variable_read_node8) { children(argument_node8, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact).to be_empty
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact).to be_empty
        expect(populated_blocks(return_value4)).to be_empty
        expect(statements.size).to eq(3)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(1)
        expect(statements_node[:fields].compact).to be_empty
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(2)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(1)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(1)
        expect(x_call[:fields].compact.size).to eq(4)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:+)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(1)
        expect(call_node2[:fields].compact.size).to eq(4)
        expect(call_node2[:fields].fetch(:name)).to eq(:x)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(1)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(1)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(statements_node2[:kind]).to eq(:statements)
        expect(statements_node2[:line]).to eql(2)
        expect(statements_node2[:fields].compact).to be_empty
        expect(populated_blocks(statements_node2).keys).to contain_exactly(:body)
        expect(children(statements_node2, :body).size).to eq(2)

        expect(write_return_value2[:kind]).to eq(:write)
        expect(write_return_value2[:line]).to eql(2)
        expect(write_return_value2[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value2).keys).to contain_exactly(:target, :value)
        expect(write_return_value2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_return_value2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value2, :value).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(2)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty

        expect(y_call[:kind]).to eq(:call)
        expect(y_call[:line]).to eql(2)
        expect(y_call[:fields].compact.size).to eq(4)
        expect(y_call[:fields].fetch(:name)).to eq(:y=)
        expect(y_call[:fields].fetch(:safe_navigation)).to be(true)
        expect(y_call[:fields].fetch(:forwarding)).to be(false)
        expect(y_call[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(y_call).keys).to contain_exactly(:receiver, :arguments)
        expect(y_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(y_call, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(2)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(children(y_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(2)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(2)
        expect(call_node3[:fields].compact.size).to eq(4)
        expect(call_node3[:fields].fetch(:name)).to eq(:-)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node3, :receiver).size).to eq(1)

        expect(call_node4[:kind]).to eq(:call)
        expect(call_node4[:line]).to eql(2)
        expect(call_node4[:fields].compact.size).to eq(4)
        expect(call_node4[:fields].fetch(:name)).to eq(:y)
        expect(call_node4[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node4[:fields].fetch(:forwarding)).to be(false)
        expect(call_node4[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node4).keys).to contain_exactly(:receiver)
        expect(call_node4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node4, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(2)
        expect(local_variable_read_node4[:fields].compact.size).to eq(1)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node3, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(2)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(statements_node3[:kind]).to eq(:statements)
        expect(statements_node3[:line]).to eql(3)
        expect(statements_node3[:fields].compact).to be_empty
        expect(populated_blocks(statements_node3).keys).to contain_exactly(:body)
        expect(children(statements_node3, :body).size).to eq(3)

        expect(write_return_value3[:kind]).to eq(:write)
        expect(write_return_value3[:line]).to eql(3)
        expect(write_return_value3[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value3).keys).to contain_exactly(:target, :value)
        expect(write_return_value3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value3, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_return_value3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value3, :value).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(3)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty

        expect(write_return_value4[:kind]).to eq(:write)
        expect(write_return_value4[:line]).to eql(3)
        expect(write_return_value4[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value4).keys).to contain_exactly(:target, :value)
        expect(write_return_value4[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value4, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(3)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_return_value4[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value4, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(3)
        expect(operator_call[:fields].compact.size).to eq(4)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(3)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(3)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(3)
        expect(local_variable_read_node6[:fields].compact.size).to eq(1)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(3)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(children(argument_node4, :value).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(3)
        expect(operator_call2[:fields].compact.size).to eq(4)
        expect(operator_call2[:fields].fetch(:name)).to eq(:*)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:arguments, :receiver)
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(3)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(3)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(call_node5[:kind]).to eq(:call)
        expect(call_node5[:line]).to eql(3)
        expect(call_node5[:fields].compact.size).to eq(4)
        expect(call_node5[:fields].fetch(:name)).to eq(:[])
        expect(call_node5[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node5[:fields].fetch(:forwarding)).to be(false)
        expect(call_node5[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node5).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node5, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(3)
        expect(local_variable_read_node7[:fields].compact.size).to eq(1)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(call_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node5, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(3)
        expect(argument_node8[:fields].compact).to be_empty
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(3)
        expect(local_variable_read_node8[:fields].compact.size).to eq(1)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(local_variable_read_node8)).to be_empty
      end
    end

    context "with an operator assignment to an attribute in the default value of a parameter" do
      let(:source) { "def m(a = (A.x += 1)) = a\n" }
      let(:m_method) { statements.fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(2) }
      let(:a_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(3) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:statements_node) { children(parameter_node, :value).fetch(0) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:x_call) { children(statements_node, :body).fetch(1) }
      let(:argument_node) { children(x_call, :arguments).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_return_value, :target).fetch(0) }
      let(:constant_read_node) { children(write_return_value, :value).fetch(0) }
      let(:local_variable_read_node2) { children(x_call, :receiver).fetch(0) }
      let(:call_node) { children(argument_node, :value).fetch(0) }
      let(:call_node2) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_read_node3) { children(call_node2, :receiver).fetch(0) }
      let(:argument_node2) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(1)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:body, :positional_parameters)
        expect(m_method[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(1)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(1)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty
        expect(m_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(m_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(1)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node).keys).to contain_exactly(:value)
        expect(children(parameter_node, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(1)
        expect(statements_node[:fields].compact).to be_empty
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(2)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(1)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty

        expect(x_call[:kind]).to eq(:call)
        expect(x_call[:line]).to eql(1)
        expect(x_call[:fields].compact.size).to eq(4)
        expect(x_call[:fields].fetch(:name)).to eq(:x=)
        expect(x_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(x_call[:fields].fetch(:forwarding)).to be(false)
        expect(x_call[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(x_call).keys).to contain_exactly(:receiver, :arguments)
        expect(x_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(x_call, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(1)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(children(x_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:+)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(1)
        expect(call_node2[:fields].compact.size).to eq(4)
        expect(call_node2[:fields].fetch(:name)).to eq(:x)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(1)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(1)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
      end
    end

    context "with logical assignments to a local, an instance, a global, a class variable and a constant" do
      let(:source) { <<~RUBY }
        a ||= 1
        @b &&= 2
        $c ||= 3
        D ||= 4
        @@e &&= 5
      RUBY

      let(:a_definition) { variable_definitions.fetch(1) }
      let(:or_node) { statements.fetch(0) }
      let(:and_node) { statements.fetch(1) }
      let(:or_node2) { statements.fetch(2) }
      let(:or_write_node) { statements.fetch(3) }
      let(:and_write_node) { statements.fetch(4) }
      let(:local_variable_read_node) { children(or_node, :left).fetch(0) }
      let(:write_node) { children(or_node, :right).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:instance_variable_read_node) { children(and_node, :left).fetch(0) }
      let(:write_node2) { children(and_node, :right).fetch(0) }
      let(:instance_variable_target_node) { children(write_node2, :target).fetch(0) }
      let(:integer_node2) { children(write_node2, :value).fetch(0) }
      let(:global_variable_read_node) { children(or_node2, :left).fetch(0) }
      let(:write_node3) { children(or_node2, :right).fetch(0) }
      let(:global_variable_target_node) { children(write_node3, :target).fetch(0) }
      let(:integer_node3) { children(write_node3, :value).fetch(0) }
      let(:constant_target_node) { children(or_write_node, :target).fetch(0) }
      let(:integer_node4) { children(or_write_node, :value).fetch(0) }
      let(:class_variable_target_node) { children(and_write_node, :target).fetch(0) }
      let(:integer_node5) { children(and_write_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(1)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.size).to eq(5)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(1)
        expect(or_node[:fields].compact).to be_empty
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be_nil
        expect(children(or_node, :right).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(2)
        expect(and_node[:fields].compact).to be_empty
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(instance_variable_read_node[:kind]).to eq(:instance_variable_read)
        expect(instance_variable_read_node[:line]).to eql(2)
        expect(instance_variable_read_node[:fields].compact.size).to eq(1)
        expect(instance_variable_read_node[:fields].fetch(:name)).to eq(:@b)
        expect(populated_blocks(instance_variable_read_node)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be_nil
        expect(children(and_node, :right).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(2)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(instance_variable_target_node[:kind]).to eq(:instance_variable_target)
        expect(instance_variable_target_node[:line]).to eql(2)
        expect(instance_variable_target_node[:fields].compact.size).to eq(1)
        expect(instance_variable_target_node[:fields].fetch(:name)).to eq(:@b)
        expect(populated_blocks(instance_variable_target_node)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(or_node2[:kind]).to eq(:or)
        expect(or_node2[:line]).to eql(3)
        expect(or_node2[:fields].compact).to be_empty
        expect(populated_blocks(or_node2).keys).to contain_exactly(:left, :right)
        expect(or_node2[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node2, :left).size).to eq(1)

        expect(global_variable_read_node[:kind]).to eq(:global_variable_read)
        expect(global_variable_read_node[:line]).to eql(3)
        expect(global_variable_read_node[:fields].compact.size).to eq(1)
        expect(global_variable_read_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_read_node)).to be_empty
        expect(or_node2[:blocks][:right][:reachable]).to be_nil
        expect(children(or_node2, :right).size).to eq(1)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(3)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(global_variable_target_node[:kind]).to eq(:global_variable_target)
        expect(global_variable_target_node[:line]).to eql(3)
        expect(global_variable_target_node[:fields].compact.size).to eq(1)
        expect(global_variable_target_node[:fields].fetch(:name)).to eq(:$c)
        expect(populated_blocks(global_variable_target_node)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:line]).to eql(4)
        expect(or_write_node[:fields].compact).to be_empty
        expect(populated_blocks(or_write_node).keys).to contain_exactly(:target, :value)
        expect(or_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(4)
        expect(constant_target_node[:fields].compact.size).to eq(2)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:D)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(or_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(or_write_node, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(4)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(5)
        expect(and_write_node[:fields].compact).to be_empty
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(class_variable_target_node[:kind]).to eq(:class_variable_target)
        expect(class_variable_target_node[:line]).to eql(5)
        expect(class_variable_target_node[:fields].compact.size).to eq(1)
        expect(class_variable_target_node[:fields].fetch(:name)).to eq(:@@e)
        expect(populated_blocks(class_variable_target_node)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(5)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(5)
        expect(populated_blocks(integer_node5)).to be_empty
      end
    end

    context "with logical assignments to an attribute, to an attribute with safe navigation and to an index" do
      let(:source) { <<~RUBY }
        A.x ||= 1
        A&.y &&= 2
        A[3] ||= 4
      RUBY

      let(:return_value) { variable_definitions.fetch(1) }
      let(:return_value2) { variable_definitions.fetch(2) }
      let(:return_value3) { variable_definitions.fetch(3) }
      let(:return_value4) { variable_definitions.fetch(4) }
      let(:statements_node) { statements.fetch(0) }
      let(:write_return_value) { children(statements_node, :body).fetch(0) }
      let(:or_node) { children(statements_node, :body).fetch(1) }
      let(:statements_node2) { statements.fetch(1) }
      let(:write_return_value2) { children(statements_node2, :body).fetch(0) }
      let(:and_node) { children(statements_node2, :body).fetch(1) }
      let(:statements_node3) { statements.fetch(2) }
      let(:write_return_value3) { children(statements_node3, :body).fetch(0) }
      let(:write_return_value4) { children(statements_node3, :body).fetch(1) }
      let(:or_node2) { children(statements_node3, :body).fetch(2) }
      let(:local_variable_target_node) { children(write_return_value, :target).fetch(0) }
      let(:constant_read_node) { children(write_return_value, :value).fetch(0) }
      let(:call_node) { children(or_node, :left).fetch(0) }
      let(:local_variable_read_node) { children(call_node, :receiver).fetch(0) }
      let(:call_node2) { children(or_node, :right).fetch(0) }
      let(:local_variable_read_node2) { children(call_node2, :receiver).fetch(0) }
      let(:argument_node) { children(call_node2, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_return_value2, :target).fetch(0) }
      let(:constant_read_node2) { children(write_return_value2, :value).fetch(0) }
      let(:call_node3) { children(and_node, :left).fetch(0) }
      let(:local_variable_read_node3) { children(call_node3, :receiver).fetch(0) }
      let(:call_node4) { children(and_node, :right).fetch(0) }
      let(:local_variable_read_node4) { children(call_node4, :receiver).fetch(0) }
      let(:argument_node2) { children(call_node4, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_return_value3, :target).fetch(0) }
      let(:constant_read_node3) { children(write_return_value3, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_return_value4, :target).fetch(0) }
      let(:integer_node3) { children(write_return_value4, :value).fetch(0) }
      let(:call_node5) { children(or_node2, :left).fetch(0) }
      let(:local_variable_read_node5) { children(call_node5, :receiver).fetch(0) }
      let(:argument_node3) { children(call_node5, :arguments).fetch(0) }
      let(:local_variable_read_node6) { children(argument_node3, :value).fetch(0) }
      let(:call_node6) { children(or_node2, :right).fetch(0) }
      let(:local_variable_read_node7) { children(call_node6, :receiver).fetch(0) }
      let(:argument_node4) { children(call_node6, :arguments).fetch(0) }
      let(:local_variable_read_node8) { children(argument_node4, :value).fetch(0) }
      let(:argument_node5) { children(call_node6, :arguments).fetch(1) }
      let(:integer_node4) { children(argument_node5, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact).to be_empty
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact).to be_empty
        expect(populated_blocks(return_value2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact).to be_empty
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact).to be_empty
        expect(populated_blocks(return_value4)).to be_empty
        expect(statements.size).to eq(3)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(1)
        expect(statements_node[:fields].compact).to be_empty
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(children(statements_node, :body).size).to eq(2)

        expect(write_return_value[:kind]).to eq(:write)
        expect(write_return_value[:line]).to eql(1)
        expect(write_return_value[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value).keys).to contain_exactly(:target, :value)
        expect(write_return_value[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_return_value[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value, :value).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(1)
        expect(or_node[:fields].compact).to be_empty
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(1)
        expect(call_node[:fields].compact.size).to eq(4)
        expect(call_node[:fields].fetch(:name)).to eq(:x)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(or_node, :right).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(1)
        expect(call_node2[:fields].compact.size).to eq(4)
        expect(call_node2[:fields].fetch(:name)).to eq(:x=)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(1)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(1)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(statements_node2[:kind]).to eq(:statements)
        expect(statements_node2[:line]).to eql(2)
        expect(statements_node2[:fields].compact).to be_empty
        expect(populated_blocks(statements_node2).keys).to contain_exactly(:body)
        expect(children(statements_node2, :body).size).to eq(2)

        expect(write_return_value2[:kind]).to eq(:write)
        expect(write_return_value2[:line]).to eql(2)
        expect(write_return_value2[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value2).keys).to contain_exactly(:target, :value)
        expect(write_return_value2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_return_value2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value2, :value).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(2)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(2)
        expect(and_node[:fields].compact).to be_empty
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(call_node3[:kind]).to eq(:call)
        expect(call_node3[:line]).to eql(2)
        expect(call_node3[:fields].compact.size).to eq(4)
        expect(call_node3[:fields].fetch(:name)).to eq(:y)
        expect(call_node3[:fields].fetch(:safe_navigation)).to be(true)
        expect(call_node3[:fields].fetch(:forwarding)).to be(false)
        expect(call_node3[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node3).keys).to contain_exactly(:receiver)
        expect(call_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node3, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(2)
        expect(local_variable_read_node3[:fields].compact.size).to eq(1)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(children(and_node, :right).size).to eq(1)

        expect(call_node4[:kind]).to eq(:call)
        expect(call_node4[:line]).to eql(2)
        expect(call_node4[:fields].compact.size).to eq(4)
        expect(call_node4[:fields].fetch(:name)).to eq(:y=)
        expect(call_node4[:fields].fetch(:safe_navigation)).to be(true)
        expect(call_node4[:fields].fetch(:forwarding)).to be(false)
        expect(call_node4[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(call_node4).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node4, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(2)
        expect(local_variable_read_node4[:fields].compact.size).to eq(1)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(call_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node4, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(2)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(statements_node3[:kind]).to eq(:statements)
        expect(statements_node3[:line]).to eql(3)
        expect(statements_node3[:fields].compact).to be_empty
        expect(populated_blocks(statements_node3).keys).to contain_exactly(:body)
        expect(children(statements_node3, :body).size).to eq(3)

        expect(write_return_value3[:kind]).to eq(:write)
        expect(write_return_value3[:line]).to eql(3)
        expect(write_return_value3[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value3).keys).to contain_exactly(:target, :value)
        expect(write_return_value3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value3, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_return_value3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value3, :value).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(3)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty

        expect(write_return_value4[:kind]).to eq(:write)
        expect(write_return_value4[:line]).to eql(3)
        expect(write_return_value4[:fields].compact).to be_empty
        expect(populated_blocks(write_return_value4).keys).to contain_exactly(:target, :value)
        expect(write_return_value4[:blocks][:target][:reachable]).to be_nil
        expect(children(write_return_value4, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(3)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_return_value4[:blocks][:value][:reachable]).to be_nil
        expect(children(write_return_value4, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(or_node2[:kind]).to eq(:or)
        expect(or_node2[:line]).to eql(3)
        expect(or_node2[:fields].compact).to be_empty
        expect(populated_blocks(or_node2).keys).to contain_exactly(:left, :right)
        expect(or_node2[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node2, :left).size).to eq(1)

        expect(call_node5[:kind]).to eq(:call)
        expect(call_node5[:line]).to eql(3)
        expect(call_node5[:fields].compact.size).to eq(4)
        expect(call_node5[:fields].fetch(:name)).to eq(:[])
        expect(call_node5[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node5[:fields].fetch(:forwarding)).to be(false)
        expect(call_node5[:fields].fetch(:attribute_write)).to be(false)
        expect(populated_blocks(call_node5).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node5, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(3)
        expect(local_variable_read_node5[:fields].compact.size).to eq(1)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(call_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node5, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(3)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(3)
        expect(local_variable_read_node6[:fields].compact.size).to eq(1)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(children(or_node2, :right).size).to eq(1)

        expect(call_node6[:kind]).to eq(:call)
        expect(call_node6[:line]).to eql(3)
        expect(call_node6[:fields].compact.size).to eq(4)
        expect(call_node6[:fields].fetch(:name)).to eq(:[]=)
        expect(call_node6[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node6[:fields].fetch(:forwarding)).to be(false)
        expect(call_node6[:fields].fetch(:attribute_write)).to be(true)
        expect(populated_blocks(call_node6).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node6[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node6, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(3)
        expect(local_variable_read_node7[:fields].compact.size).to eq(1)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(call_node6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node6, :arguments).size).to eq(2)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(3)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(3)
        expect(local_variable_read_node8[:fields].compact.size).to eq(1)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(local_variable_read_node8)).to be_empty

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(3)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(3)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(4)
        expect(populated_blocks(integer_node4)).to be_empty
      end
    end

    context "with a class without a superclass" do
      let(:source) { <<~RUBY }
        class A
          C
        end
      RUBY

      let(:class_node) { statements.fetch(0) }
      let(:constant_read_node) { children(class_node, :constant_path).fetch(0) }
      let(:scope_node) { children(class_node, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_read_node2) { children(scope_node, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(1)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.size).to eq(1)

        expect(class_node[:kind]).to eq(:class)
        expect(class_node[:line]).to eql(1)
        expect(class_node[:fields].compact).to be_empty
        expect(populated_blocks(class_node).keys).to contain_exactly(:constant_path, :body)
        expect(class_node[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(class_node, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:A)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(class_node[:blocks][:body][:reachable]).to be_nil
        expect(children(class_node, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(1)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables, :body)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(1)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(scope_node[:blocks][:body][:reachable]).to be_nil
        expect(children(scope_node, :body).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(2)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
      end
    end
  end
end
