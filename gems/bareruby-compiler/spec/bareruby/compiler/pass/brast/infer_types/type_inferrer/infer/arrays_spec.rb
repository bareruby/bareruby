# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../../../../support/brast_tree"

# Long examples keep all checks for one input together so the compiler runs once per input.
RSpec.describe BareRuby::Compiler::Pass::BRAST::InferTypes::TypeInferrer do
  include BrastTree

  describe "#infer" do
    subject(:tree) { bareruby_ast.to_tree }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    before { File.write("main.rb", source) }
    before { described_class.new(root, definitions).infer }

    let(:created_ast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new("main.rb").run.result }
    let(:bareruby_ast) { BareRuby::Compiler::Pass::BRAST::DesugarBareRubyAST.new(created_ast).run.result }
    let(:root) { bareruby_ast.root }
    let(:definitions) { BareRuby::Compiler::Pass::BRAST::InferTypes::DefinitionCollector.new(root).collect }

    let(:prelude) { "class BasicObject\nend\nclass Object < BasicObject\nend\n" }
    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }
    let(:variable_definitions) { children(scope, :variables) }
    let(:self_definition) { variable_definitions.fetch(0) }

    let(:true_kind) { true.to_s.to_sym }
    let(:false_kind) { false.to_s.to_sym }

    context "with array literals of integers, an integer and nil, no elements, words and an array" do
      let(:source) { <<~RUBY }
        a = [1, 2]
        b = [1, nil]
        c = []
        d = %w[x y]
        e = [d]
      RUBY

      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:d_definition) { variable_definitions.fetch(4) }
      let(:e_definition) { variable_definitions.fetch(5) }
      let(:write_a) { statements.fetch(0) }
      let(:write_b) { statements.fetch(1) }
      let(:write_c) { statements.fetch(2) }
      let(:write_d) { statements.fetch(3) }
      let(:write_e) { statements.fetch(4) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:array_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(array_node, :elements).fetch(0) }
      let(:integer_node2) { children(array_node, :elements).fetch(1) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:array_node2) { children(write_b, :value).fetch(0) }
      let(:integer_node3) { children(array_node2, :elements).fetch(0) }
      let(:nil_node) { children(array_node2, :elements).fetch(1) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:array_node3) { children(write_c, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_d, :target).fetch(0) }
      let(:array_node4) { children(write_d, :value).fetch(0) }
      let(:string_node) { children(array_node4, :elements).fetch(0) }
      let(:string_node2) { children(array_node4, :elements).fetch(1) }
      let(:local_variable_target_node5) { children(write_e, :target).fetch(0) }
      let(:array_node5) { children(write_e, :value).fetch(0) }
      let(:local_variable_read_node) { children(array_node5, :elements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(6)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:"Array[never]")
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:"Array[String]")
        expect(populated_blocks(d_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:"Array[Array[String]]")
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.size).to eq(5)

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

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(1)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(2)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(2)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(array_node2[:kind]).to eq(:array)
        expect(array_node2[:line]).to eql(2)
        expect(array_node2[:fields].compact.size).to eq(1)
        expect(array_node2[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(array_node2).keys).to contain_exactly(:elements)
        expect(array_node2[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node2, :elements).size).to eq(2)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(2)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(2)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(3)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(array_node3[:kind]).to eq(:array)
        expect(array_node3[:line]).to eql(3)
        expect(array_node3[:fields].compact.size).to eq(1)
        expect(array_node3[:fields].fetch(:type)).to eq(:"Array[never]")
        expect(populated_blocks(array_node3)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(4)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_d[:blocks][:value][:reachable]).to be_nil
        expect(children(write_d, :value).size).to eq(1)

        expect(array_node4[:kind]).to eq(:array)
        expect(array_node4[:line]).to eql(4)
        expect(array_node4[:fields].compact.size).to eq(1)
        expect(array_node4[:fields].fetch(:type)).to eq(:"Array[String]")
        expect(populated_blocks(array_node4).keys).to contain_exactly(:elements)
        expect(array_node4[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node4, :elements).size).to eq(2)

        expect(string_node[:kind]).to eq(:string)
        expect(string_node[:line]).to eql(4)
        expect(string_node[:fields].compact.size).to eq(1)
        expect(string_node[:fields].fetch(:value)).to eq("x")
        expect(populated_blocks(string_node)).to be_empty

        expect(string_node2[:kind]).to eq(:string)
        expect(string_node2[:line]).to eql(4)
        expect(string_node2[:fields].compact.size).to eq(1)
        expect(string_node2[:fields].fetch(:value)).to eq("y")
        expect(populated_blocks(string_node2)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(5)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(5)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_e[:blocks][:value][:reachable]).to be_nil
        expect(children(write_e, :value).size).to eq(1)

        expect(array_node5[:kind]).to eq(:array)
        expect(array_node5[:line]).to eql(5)
        expect(array_node5[:fields].compact.size).to eq(1)
        expect(array_node5[:fields].fetch(:type)).to eq(:"Array[Array[String]]")
        expect(populated_blocks(array_node5).keys).to contain_exactly(:elements)
        expect(array_node5[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node5, :elements).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:"Array[String]")
        expect(populated_blocks(local_variable_read_node)).to be_empty
      end
    end

    context "with an array literal whose element returns from the method" do
      let(:source) { <<~RUBY }
        #{prelude}def f
          r = [(nil || (return 1))]
          3
        end
        a = f
      RUBY

      let(:f_method) { statements.fetch(2) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(2) }
      let(:r_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:write_a) { statements.fetch(3) }
      let(:variable_definition_node) { children(f_method_scope, :variables).fetch(0) }
      let(:write_node) { children(f_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:array_node) { children(write_node, :value).fetch(0) }
      let(:statements_node) { children(array_node, :elements).fetch(0) }
      let(:or_node) { children(statements_node, :body).fetch(0) }
      let(:nil_node) { children(or_node, :left).fetch(0) }
      let(:return_node) { children(or_node, :right).fetch(0) }
      let(:integer_node) { children(return_node, :value).fetch(0) }
      let(:integer_node2) { children(f_method_scope, :body).fetch(1) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(5)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:body)
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(5)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:"Array[nil]")
        expect(populated_blocks(r_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(f_method_scope, :body).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(6)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(6)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[nil]")
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(6)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(statements_node, :body).size).to eq(1)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(6)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(6)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(6)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(f_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(7)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(9)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(9)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(9)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:f)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node)).to be_empty
      end
    end

    context "with arrays of an integer and of nil that one variable may hold and an array of arrays" do
      let(:source) { <<~RUBY }
        a = [1]
        b = [nil]
        c = [3]
        t = true
        x = t ? a : b
        e = [[1], []]
      RUBY

      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:t_definition) { variable_definitions.fetch(4) }
      let(:x_definition) { variable_definitions.fetch(5) }
      let(:e_definition) { variable_definitions.fetch(6) }
      let(:write_a) { statements.fetch(0) }
      let(:write_b) { statements.fetch(1) }
      let(:write_c) { statements.fetch(2) }
      let(:write_t) { statements.fetch(3) }
      let(:write_x) { statements.fetch(4) }
      let(:write_e) { statements.fetch(5) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:array_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(array_node, :elements).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:array_node2) { children(write_b, :value).fetch(0) }
      let(:nil_node) { children(array_node2, :elements).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:array_node3) { children(write_c, :value).fetch(0) }
      let(:integer_node2) { children(array_node3, :elements).fetch(0) }
      let(:local_variable_target_node4) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_x, :target).fetch(0) }
      let(:if_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:local_variable_read_node2) { children(if_node, :statements).fetch(0) }
      let(:local_variable_read_node3) { children(if_node, :subsequent).fetch(0) }
      let(:local_variable_target_node6) { children(write_e, :target).fetch(0) }
      let(:array_node4) { children(write_e, :value).fetch(0) }
      let(:array_node5) { children(array_node4, :elements).fetch(0) }
      let(:integer_node3) { children(array_node5, :elements).fetch(0) }
      let(:array_node6) { children(array_node4, :elements).fetch(1) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(7)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(c_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(x_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:"Array[Array[Int32]]")
        expect(populated_blocks(e_definition)).to be_empty
        expect(statements.size).to eq(6)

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

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(1)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(2)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(array_node2[:kind]).to eq(:array)
        expect(array_node2[:line]).to eql(2)
        expect(array_node2[:fields].compact.size).to eq(1)
        expect(array_node2[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(array_node2).keys).to contain_exactly(:elements)
        expect(array_node2[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node2, :elements).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(2)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(3)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(array_node3[:kind]).to eq(:array)
        expect(array_node3[:line]).to eql(3)
        expect(array_node3[:fields].compact.size).to eq(1)
        expect(array_node3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node3).keys).to contain_exactly(:elements)
        expect(array_node3[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node3, :elements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(3)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(4)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(4)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(5)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(5)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_x, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(5)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(5)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(5)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(5)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(6)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(6)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_e[:blocks][:value][:reachable]).to be_nil
        expect(children(write_e, :value).size).to eq(1)

        expect(array_node4[:kind]).to eq(:array)
        expect(array_node4[:line]).to eql(6)
        expect(array_node4[:fields].compact.size).to eq(1)
        expect(array_node4[:fields].fetch(:type)).to eq(:"Array[Array[Int32]]")
        expect(populated_blocks(array_node4).keys).to contain_exactly(:elements)
        expect(array_node4[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node4, :elements).size).to eq(2)

        expect(array_node5[:kind]).to eq(:array)
        expect(array_node5[:line]).to eql(6)
        expect(array_node5[:fields].compact.size).to eq(1)
        expect(array_node5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node5).keys).to contain_exactly(:elements)
        expect(array_node5[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node5, :elements).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(6)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(array_node6[:kind]).to eq(:array)
        expect(array_node6[:line]).to eql(6)
        expect(array_node6[:fields].compact.size).to eq(1)
        expect(array_node6[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node6)).to be_empty
      end
    end

    context "with reads, writes and the length of an array through two variables and a read of an empty array" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def length = Primitive.array_length
          def [](index) = Primitive.array_element(index)
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        a = [1]
        b = a
        b[1] = nil
        c = a[0]
        d = a.length
        e = (b[2] = 7)
        f = [][0]
      RUBY

      let(:array_class) { statements.fetch(2) }
      let(:array_class_scope) { children(array_class, :body).fetch(0) }
      let(:length_method) { children(array_class_scope, :body).fetch(0) }
      let(:length_method_scope) { children(length_method, :body).fetch(0) }
      let(:return_value) { children(length_method_scope, :variables).fetch(1) }
      let(:operator_method) { children(array_class_scope, :body).fetch(1) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value2) { children(operator_method_scope, :variables).fetch(2) }
      let(:index_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(array_class_scope, :body).fetch(2) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value3) { children(operator_method2_scope, :variables).fetch(2) }
      let(:index_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:operator_method3) { children(array_class_scope, :body).fetch(3) }
      let(:operator_method3_scope) { children(operator_method3, :body).fetch(0) }
      let(:return_value4) { children(operator_method3_scope, :variables).fetch(3) }
      let(:index_definition3) { children(operator_method3_scope, :variables).fetch(1) }
      let(:value_definition) { children(operator_method3_scope, :variables).fetch(2) }
      let(:operator_method4) { children(array_class_scope, :body).fetch(4) }
      let(:operator_method4_scope) { children(operator_method4, :body).fetch(0) }
      let(:return_value5) { children(operator_method4_scope, :variables).fetch(3) }
      let(:index_definition4) { children(operator_method4_scope, :variables).fetch(1) }
      let(:value_definition2) { children(operator_method4_scope, :variables).fetch(2) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:d_definition) { variable_definitions.fetch(4) }
      let(:e_definition) { variable_definitions.fetch(5) }
      let(:f_definition) { variable_definitions.fetch(6) }
      let(:write_a) { statements.fetch(3) }
      let(:write_b) { statements.fetch(4) }
      let(:operator_call) { statements.fetch(5) }
      let(:write_c) { statements.fetch(6) }
      let(:operator_call2) { children(write_c, :value).fetch(0) }
      let(:write_d) { statements.fetch(7) }
      let(:write_e) { statements.fetch(8) }
      let(:operator_call3) { children(write_e, :value).fetch(0) }
      let(:write_f) { statements.fetch(9) }
      let(:constant_read_node) { children(array_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(array_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(length_method_scope, :variables).fetch(0) }
      let(:primitive_call_node) { children(length_method_scope, :body).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method_scope, :variables).fetch(0) }
      let(:primitive_call_node2) { children(operator_method_scope, :body).fetch(0) }
      let(:argument_node) { children(primitive_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node4) { children(operator_method2_scope, :variables).fetch(0) }
      let(:primitive_call_node3) { children(operator_method2_scope, :body).fetch(0) }
      let(:argument_node2) { children(primitive_call_node3, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:parameter_node3) { children(operator_method3, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(operator_method3, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(operator_method3_scope, :variables).fetch(0) }
      let(:primitive_call_node4) { children(operator_method3_scope, :body).fetch(0) }
      let(:argument_node3) { children(primitive_call_node4, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(primitive_call_node4, :arguments).fetch(1) }
      let(:local_variable_read_node4) { children(argument_node4, :value).fetch(0) }
      let(:parameter_node5) { children(operator_method4, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(operator_method4, :positional_parameters).fetch(1) }
      let(:variable_definition_node6) { children(operator_method4_scope, :variables).fetch(0) }
      let(:primitive_call_node5) { children(operator_method4_scope, :body).fetch(0) }
      let(:argument_node5) { children(primitive_call_node5, :arguments).fetch(0) }
      let(:local_variable_read_node5) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(primitive_call_node5, :arguments).fetch(1) }
      let(:local_variable_read_node6) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:array_node) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(array_node, :elements).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:local_variable_read_node7) { children(write_b, :value).fetch(0) }
      let(:local_variable_read_node8) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node7) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node7, :value).fetch(0) }
      let(:argument_node8) { children(operator_call, :arguments).fetch(1) }
      let(:nil_node) { children(argument_node8, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:local_variable_read_node9) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node9) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node9, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_d, :target).fetch(0) }
      let(:call_node) { children(write_d, :value).fetch(0) }
      let(:local_variable_read_node10) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node5) { children(write_e, :target).fetch(0) }
      let(:local_variable_read_node11) { children(operator_call3, :receiver).fetch(0) }
      let(:argument_node10) { children(operator_call3, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node10, :value).fetch(0) }
      let(:argument_node11) { children(operator_call3, :arguments).fetch(1) }
      let(:integer_node5) { children(argument_node11, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_f, :target).fetch(0) }
      let(:call_node2) { children(write_f, :value).fetch(0) }
      let(:array_node2) { children(call_node2, :receiver).fetch(0) }
      let(:argument_node12) { children(call_node2, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node12, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(7)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(d_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(e_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(f_definition)).to be_empty
        expect(statements.drop(2).size).to eq(8)

        expect(array_class[:kind]).to eq(:class)
        expect(array_class[:line]).to eql(5)
        expect(array_class[:fields].compact.size).to eq(1)
        expect(array_class[:fields].fetch(:ancestors)).to eq(%i[Array Object BasicObject])
        expect(populated_blocks(array_class).keys).to contain_exactly(:constant_path, :body)
        expect(array_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(array_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Array)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(array_class, :body).size).to eq(1)

        expect(array_class_scope[:kind]).to eq(:scope)
        expect(array_class_scope[:line]).to eql(5)
        expect(array_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(array_class_scope).keys).to contain_exactly(:variables, :body)
        expect(array_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(array_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Array>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(array_class_scope, :body).size).to eq(5)

        expect(length_method[:kind]).to eq(:method_definition)
        expect(length_method[:line]).to eql(6)
        expect(length_method[:fields].compact.size).to eq(4)
        expect(length_method[:fields].fetch(:name)).to eq(:length)
        expect(length_method[:fields].fetch(:kind)).to eq(:def)
        expect(length_method[:fields].fetch(:forwarding)).to be(false)
        expect(length_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(length_method).keys).to contain_exactly(:body)
        expect(length_method[:blocks][:body][:reachable]).to be_nil
        expect(children(length_method, :body).size).to eq(1)

        expect(length_method_scope[:kind]).to eq(:scope)
        expect(length_method_scope[:line]).to eql(6)
        expect(length_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(length_method_scope).keys).to contain_exactly(:variables, :body)
        expect(length_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(length_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(length_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(length_method_scope, :body).size).to eq(1)

        expect(primitive_call_node[:kind]).to eq(:primitive_call)
        expect(primitive_call_node[:line]).to eql(6)
        expect(primitive_call_node[:fields].compact.size).to eq(1)
        expect(primitive_call_node[:fields].fetch(:name)).to eq(:array_length)
        expect(populated_blocks(primitive_call_node)).to be_empty

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(7)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[])
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(7)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(index_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(7)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(index_definition[:kind]).to eq(:variable_definition)
        expect(index_definition[:line]).to be_nil
        expect(index_definition[:fields].compact.size).to eq(2)
        expect(index_definition[:fields].fetch(:name)).to eq(:index)
        expect(index_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value2)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(primitive_call_node2[:kind]).to eq(:primitive_call)
        expect(primitive_call_node2[:line]).to eql(7)
        expect(primitive_call_node2[:fields].compact.size).to eq(1)
        expect(primitive_call_node2[:fields].fetch(:name)).to eq(:array_element)
        expect(populated_blocks(primitive_call_node2).keys).to contain_exactly(:arguments)
        expect(primitive_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node2, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(7)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(index_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(4)
        expect(operator_method2[:fields].fetch(:name)).to eq(:[])
        expect(operator_method2[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(index_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Array[never]")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(index_definition2[:kind]).to eq(:variable_definition)
        expect(index_definition2[:line]).to be_nil
        expect(index_definition2[:fields].compact.size).to eq(2)
        expect(index_definition2[:fields].fetch(:name)).to eq(:index)
        expect(index_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value3)).to be_empty
        expect(operator_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2_scope, :body).size).to eq(1)

        expect(primitive_call_node3[:kind]).to eq(:primitive_call)
        expect(primitive_call_node3[:line]).to eql(7)
        expect(primitive_call_node3[:fields].compact.size).to eq(1)
        expect(primitive_call_node3[:fields].fetch(:name)).to eq(:array_element)
        expect(populated_blocks(primitive_call_node3).keys).to contain_exactly(:arguments)
        expect(primitive_call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node3, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(7)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(7)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(index_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(operator_method3[:kind]).to eq(:method_definition)
        expect(operator_method3[:line]).to eql(8)
        expect(operator_method3[:fields].compact.size).to eq(4)
        expect(operator_method3[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method3[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method3[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(operator_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method3, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(8)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(index_definition3.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(8)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(operator_method3, :body).size).to eq(1)

        expect(operator_method3_scope[:kind]).to eq(:scope)
        expect(operator_method3_scope[:line]).to eql(8)
        expect(operator_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method3_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(index_definition3[:kind]).to eq(:variable_definition)
        expect(index_definition3[:line]).to be_nil
        expect(index_definition3[:fields].compact.size).to eq(2)
        expect(index_definition3[:fields].fetch(:name)).to eq(:index)
        expect(index_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition3)).to be_empty

        expect(value_definition[:kind]).to eq(:variable_definition)
        expect(value_definition[:line]).to be_nil
        expect(value_definition[:fields].compact.size).to eq(2)
        expect(value_definition[:fields].fetch(:name)).to eq(:value)
        expect(value_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(value_definition)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(operator_method3_scope, :body).size).to eq(1)

        expect(primitive_call_node4[:kind]).to eq(:primitive_call)
        expect(primitive_call_node4[:line]).to eql(9)
        expect(primitive_call_node4[:fields].compact.size).to eq(1)
        expect(primitive_call_node4[:fields].fetch(:name)).to eq(:array_store)
        expect(populated_blocks(primitive_call_node4).keys).to contain_exactly(:arguments)
        expect(primitive_call_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node4, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(index_definition3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(operator_method4[:kind]).to eq(:method_definition)
        expect(operator_method4[:line]).to eql(8)
        expect(operator_method4[:fields].compact.size).to eq(4)
        expect(operator_method4[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method4[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method4[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method4[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(operator_method4).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method4, :positional_parameters).size).to eq(2)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(8)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(index_definition4.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(8)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(value_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(operator_method4, :body).size).to eq(1)

        expect(operator_method4_scope[:kind]).to eq(:scope)
        expect(operator_method4_scope[:line]).to eql(8)
        expect(operator_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method4_scope, :variables).size).to eq(4)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(index_definition4[:kind]).to eq(:variable_definition)
        expect(index_definition4[:line]).to be_nil
        expect(index_definition4[:fields].compact.size).to eq(2)
        expect(index_definition4[:fields].fetch(:name)).to eq(:index)
        expect(index_definition4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition4)).to be_empty

        expect(value_definition2[:kind]).to eq(:variable_definition)
        expect(value_definition2[:line]).to be_nil
        expect(value_definition2[:fields].compact.size).to eq(2)
        expect(value_definition2[:fields].fetch(:name)).to eq(:value)
        expect(value_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(value_definition2)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value5)).to be_empty
        expect(children(operator_method4_scope, :body).size).to eq(1)

        expect(primitive_call_node5[:kind]).to eq(:primitive_call)
        expect(primitive_call_node5[:line]).to eql(9)
        expect(primitive_call_node5[:fields].compact.size).to eq(1)
        expect(primitive_call_node5[:fields].fetch(:name)).to eq(:array_store)
        expect(populated_blocks(primitive_call_node5).keys).to contain_exactly(:arguments)
        expect(primitive_call_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node5, :arguments).size).to eq(2)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(index_definition4.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(9)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(9)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(value_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(12)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(12)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(12)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(12)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(13)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(13)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(14)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method3.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(14)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(14)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(index_definition3.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(14)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(14)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(14)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(15)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(15)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(15)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:[])
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(15)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(15)
        expect(argument_node9[:fields].compact.size).to eq(1)
        expect(argument_node9[:fields].fetch(:parameter)).to eql(index_definition.fetch(:id))
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(15)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(16)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(16)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_d, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(16)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:length)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(length_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(16)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(local_variable_read_node10)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(17)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(17)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_e, :value).size).to eq(1)

        expect(operator_call3[:kind]).to eq(:call)
        expect(operator_call3[:line]).to eql(17)
        expect(operator_call3[:fields].compact.size).to eq(6)
        expect(operator_call3[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call3[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call3[:fields].fetch(:callee)).to eql(operator_method4.fetch(:id))
        expect(operator_call3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node11[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node11[:line]).to eql(17)
        expect(local_variable_read_node11[:fields].compact.size).to eq(2)
        expect(local_variable_read_node11[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node11[:fields].fetch(:type)).to eq(:"Array[Int32?]")
        expect(populated_blocks(local_variable_read_node11)).to be_empty
        expect(operator_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call3, :arguments).size).to eq(2)

        expect(argument_node10[:kind]).to eq(:argument)
        expect(argument_node10[:line]).to eql(17)
        expect(argument_node10[:fields].compact.size).to eq(1)
        expect(argument_node10[:fields].fetch(:parameter)).to eql(index_definition4.fetch(:id))
        expect(populated_blocks(argument_node10).keys).to contain_exactly(:value)
        expect(argument_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node10, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(17)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(argument_node11[:kind]).to eq(:argument)
        expect(argument_node11[:line]).to eql(17)
        expect(argument_node11[:fields].compact.size).to eq(1)
        expect(argument_node11[:fields].fetch(:parameter)).to eql(value_definition2.fetch(:id))
        expect(populated_blocks(argument_node11).keys).to contain_exactly(:value)
        expect(argument_node11[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node11, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(17)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(7)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(18)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(18)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(18)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:[])
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver, :arguments)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(array_node2[:kind]).to eq(:array)
        expect(array_node2[:line]).to eql(18)
        expect(array_node2[:fields].compact.size).to eq(1)
        expect(array_node2[:fields].fetch(:type)).to eq(:"Array[never]")
        expect(populated_blocks(array_node2)).to be_empty
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node12[:kind]).to eq(:argument)
        expect(argument_node12[:line]).to eql(18)
        expect(argument_node12[:fields].compact.size).to eq(1)
        expect(argument_node12[:fields].fetch(:parameter)).to eql(index_definition2.fetch(:id))
        expect(populated_blocks(argument_node12).keys).to contain_exactly(:value)
        expect(argument_node12[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node12, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(18)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node6)).to be_empty
      end
    end

    context "with arrays that copies of one method make for an integer and a float and their lengths" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def length = Primitive.array_length
          def []=(index, value)
            Primitive.array_store(index, value)
          end
        end
        def mk(x) = []
        a = mk(1)
        b = mk(1.5)
        a.length
        b.length
        a[0] = 1
        b[0] = 1.5
      RUBY

      let(:array_class) { statements.fetch(2) }
      let(:array_class_scope) { children(array_class, :body).fetch(0) }
      let(:length_method) { children(array_class_scope, :body).fetch(0) }
      let(:length_method_scope) { children(length_method, :body).fetch(0) }
      let(:return_value) { children(length_method_scope, :variables).fetch(1) }
      let(:length_method2) { children(array_class_scope, :body).fetch(1) }
      let(:length_method2_scope) { children(length_method2, :body).fetch(0) }
      let(:return_value2) { children(length_method2_scope, :variables).fetch(1) }
      let(:operator_method) { children(array_class_scope, :body).fetch(2) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value3) { children(operator_method_scope, :variables).fetch(3) }
      let(:index_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:value_definition) { children(operator_method_scope, :variables).fetch(2) }
      let(:operator_method2) { children(array_class_scope, :body).fetch(3) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value4) { children(operator_method2_scope, :variables).fetch(3) }
      let(:index_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:value_definition2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:mk_method) { statements.fetch(3) }
      let(:mk_method_scope) { children(mk_method, :body).fetch(0) }
      let(:return_value5) { children(mk_method_scope, :variables).fetch(2) }
      let(:x_definition) { children(mk_method_scope, :variables).fetch(1) }
      let(:mk_method2) { statements.fetch(4) }
      let(:mk_method2_scope) { children(mk_method2, :body).fetch(0) }
      let(:return_value6) { children(mk_method2_scope, :variables).fetch(2) }
      let(:x_definition2) { children(mk_method2_scope, :variables).fetch(1) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:write_a) { statements.fetch(5) }
      let(:write_b) { statements.fetch(6) }
      let(:length_call) { statements.fetch(7) }
      let(:length_call2) { statements.fetch(8) }
      let(:operator_call) { statements.fetch(9) }
      let(:operator_call2) { statements.fetch(10) }
      let(:constant_read_node) { children(array_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(array_class_scope, :variables).fetch(0) }
      let(:variable_definition_node2) { children(length_method_scope, :variables).fetch(0) }
      let(:primitive_call_node) { children(length_method_scope, :body).fetch(0) }
      let(:variable_definition_node3) { children(length_method2_scope, :variables).fetch(0) }
      let(:primitive_call_node2) { children(length_method2_scope, :body).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:parameter_node2) { children(operator_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node4) { children(operator_method_scope, :variables).fetch(0) }
      let(:primitive_call_node3) { children(operator_method_scope, :body).fetch(0) }
      let(:argument_node) { children(primitive_call_node3, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(primitive_call_node3, :arguments).fetch(1) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:parameter_node3) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(operator_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(operator_method2_scope, :variables).fetch(0) }
      let(:primitive_call_node4) { children(operator_method2_scope, :body).fetch(0) }
      let(:argument_node3) { children(primitive_call_node4, :arguments).fetch(0) }
      let(:local_variable_read_node3) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(primitive_call_node4, :arguments).fetch(1) }
      let(:local_variable_read_node4) { children(argument_node4, :value).fetch(0) }
      let(:parameter_node5) { children(mk_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node6) { children(mk_method_scope, :variables).fetch(0) }
      let(:array_node) { children(mk_method_scope, :body).fetch(0) }
      let(:parameter_node6) { children(mk_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node7) { children(mk_method2_scope, :variables).fetch(0) }
      let(:array_node2) { children(mk_method2_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:call_node) { children(write_a, :value).fetch(0) }
      let(:argument_node5) { children(call_node, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node5, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:call_node2) { children(write_b, :value).fetch(0) }
      let(:argument_node6) { children(call_node2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_read_node5) { children(length_call, :receiver).fetch(0) }
      let(:local_variable_read_node6) { children(length_call2, :receiver).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node7) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node2) { children(argument_node7, :value).fetch(0) }
      let(:argument_node8) { children(operator_call, :arguments).fetch(1) }
      let(:integer_node3) { children(argument_node8, :value).fetch(0) }
      let(:local_variable_read_node8) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node9) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node9, :value).fetch(0) }
      let(:argument_node10) { children(operator_call2, :arguments).fetch(1) }
      let(:float_node2) { children(argument_node10, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(3)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(b_definition)).to be_empty
        expect(statements.drop(2).size).to eq(9)

        expect(array_class[:kind]).to eq(:class)
        expect(array_class[:line]).to eql(5)
        expect(array_class[:fields].compact.size).to eq(1)
        expect(array_class[:fields].fetch(:ancestors)).to eq(%i[Array Object BasicObject])
        expect(populated_blocks(array_class).keys).to contain_exactly(:constant_path, :body)
        expect(array_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(array_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Array)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(array_class, :body).size).to eq(1)

        expect(array_class_scope[:kind]).to eq(:scope)
        expect(array_class_scope[:line]).to eql(5)
        expect(array_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(array_class_scope).keys).to contain_exactly(:variables, :body)
        expect(array_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(array_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Array>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(array_class_scope, :body).size).to eq(4)

        expect(length_method[:kind]).to eq(:method_definition)
        expect(length_method[:line]).to eql(6)
        expect(length_method[:fields].compact.size).to eq(4)
        expect(length_method[:fields].fetch(:name)).to eq(:length)
        expect(length_method[:fields].fetch(:kind)).to eq(:def)
        expect(length_method[:fields].fetch(:forwarding)).to be(false)
        expect(length_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(length_method).keys).to contain_exactly(:body)
        expect(length_method[:blocks][:body][:reachable]).to be_nil
        expect(children(length_method, :body).size).to eq(1)

        expect(length_method_scope[:kind]).to eq(:scope)
        expect(length_method_scope[:line]).to eql(6)
        expect(length_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(length_method_scope).keys).to contain_exactly(:variables, :body)
        expect(length_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(length_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(length_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(length_method_scope, :body).size).to eq(1)

        expect(primitive_call_node[:kind]).to eq(:primitive_call)
        expect(primitive_call_node[:line]).to eql(6)
        expect(primitive_call_node[:fields].compact.size).to eq(1)
        expect(primitive_call_node[:fields].fetch(:name)).to eq(:array_length)
        expect(populated_blocks(primitive_call_node)).to be_empty

        expect(length_method2[:kind]).to eq(:method_definition)
        expect(length_method2[:line]).to eql(6)
        expect(length_method2[:fields].compact.size).to eq(4)
        expect(length_method2[:fields].fetch(:name)).to eq(:length)
        expect(length_method2[:fields].fetch(:kind)).to eq(:def)
        expect(length_method2[:fields].fetch(:forwarding)).to be(false)
        expect(length_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(length_method2).keys).to contain_exactly(:body)
        expect(length_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(length_method2, :body).size).to eq(1)

        expect(length_method2_scope[:kind]).to eq(:scope)
        expect(length_method2_scope[:line]).to eql(6)
        expect(length_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(length_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(length_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(length_method2_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(length_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(length_method2_scope, :body).size).to eq(1)

        expect(primitive_call_node2[:kind]).to eq(:primitive_call)
        expect(primitive_call_node2[:line]).to eql(6)
        expect(primitive_call_node2[:fields].compact.size).to eq(1)
        expect(primitive_call_node2[:fields].fetch(:name)).to eq(:array_length)
        expect(populated_blocks(primitive_call_node2)).to be_empty

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(7)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(2)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(7)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(index_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(7)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(index_definition[:kind]).to eq(:variable_definition)
        expect(index_definition[:line]).to be_nil
        expect(index_definition[:fields].compact.size).to eq(2)
        expect(index_definition[:fields].fetch(:name)).to eq(:index)
        expect(index_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition)).to be_empty

        expect(value_definition[:kind]).to eq(:variable_definition)
        expect(value_definition[:line]).to be_nil
        expect(value_definition[:fields].compact.size).to eq(2)
        expect(value_definition[:fields].fetch(:name)).to eq(:value)
        expect(value_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(value_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value3)).to be_empty
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(primitive_call_node3[:kind]).to eq(:primitive_call)
        expect(primitive_call_node3[:line]).to eql(8)
        expect(primitive_call_node3[:fields].compact.size).to eq(1)
        expect(primitive_call_node3[:fields].fetch(:name)).to eq(:array_store)
        expect(populated_blocks(primitive_call_node3).keys).to contain_exactly(:arguments)
        expect(primitive_call_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node3, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(8)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(8)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(index_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(8)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(8)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(value_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(4)
        expect(operator_method2[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(7)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(index_definition2.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(7)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(value_definition2.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(index_definition2[:kind]).to eq(:variable_definition)
        expect(index_definition2[:line]).to be_nil
        expect(index_definition2[:fields].compact.size).to eq(2)
        expect(index_definition2[:fields].fetch(:name)).to eq(:index)
        expect(index_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition2)).to be_empty

        expect(value_definition2[:kind]).to eq(:variable_definition)
        expect(value_definition2[:line]).to be_nil
        expect(value_definition2[:fields].compact.size).to eq(2)
        expect(value_definition2[:fields].fetch(:name)).to eq(:value)
        expect(value_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(value_definition2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(operator_method2_scope, :body).size).to eq(1)

        expect(primitive_call_node4[:kind]).to eq(:primitive_call)
        expect(primitive_call_node4[:line]).to eql(8)
        expect(primitive_call_node4[:fields].compact.size).to eq(1)
        expect(primitive_call_node4[:fields].fetch(:name)).to eq(:array_store)
        expect(populated_blocks(primitive_call_node4).keys).to contain_exactly(:arguments)
        expect(primitive_call_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node4, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(8)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(8)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(index_definition2.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(8)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(8)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(value_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(mk_method[:kind]).to eq(:method_definition)
        expect(mk_method[:line]).to eql(11)
        expect(mk_method[:fields].compact.size).to eq(4)
        expect(mk_method[:fields].fetch(:name)).to eq(:mk)
        expect(mk_method[:fields].fetch(:kind)).to eq(:def)
        expect(mk_method[:fields].fetch(:forwarding)).to be(false)
        expect(mk_method[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(mk_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(mk_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(mk_method, :positional_parameters).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(11)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(mk_method[:blocks][:body][:reachable]).to be_nil
        expect(children(mk_method, :body).size).to eq(1)

        expect(mk_method_scope[:kind]).to eq(:scope)
        expect(mk_method_scope[:line]).to eql(11)
        expect(mk_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(mk_method_scope).keys).to contain_exactly(:variables, :body)
        expect(mk_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(mk_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(mk_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(mk_method_scope, :body).size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(11)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node)).to be_empty

        expect(mk_method2[:kind]).to eq(:method_definition)
        expect(mk_method2[:line]).to eql(11)
        expect(mk_method2[:fields].compact.size).to eq(4)
        expect(mk_method2[:fields].fetch(:name)).to eq(:mk)
        expect(mk_method2[:fields].fetch(:kind)).to eq(:def)
        expect(mk_method2[:fields].fetch(:forwarding)).to be(false)
        expect(mk_method2[:fields].fetch(:return_variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(mk_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(mk_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(mk_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(11)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(mk_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(mk_method2, :body).size).to eq(1)

        expect(mk_method2_scope[:kind]).to eq(:scope)
        expect(mk_method2_scope[:line]).to eql(11)
        expect(mk_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(mk_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(mk_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(mk_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(return_value6)).to be_empty
        expect(mk_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(mk_method2_scope, :body).size).to eq(1)

        expect(array_node2[:kind]).to eq(:array)
        expect(array_node2[:line]).to eql(11)
        expect(array_node2[:fields].compact.size).to eq(1)
        expect(array_node2[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(array_node2)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(12)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(12)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(12)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:mk)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(mk_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(12)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(12)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(13)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(13)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(13)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:mk)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(mk_method2.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(call_node2).keys).to contain_exactly(:arguments)
        expect(call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node2, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(13)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(13)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(length_call[:kind]).to eq(:call)
        expect(length_call[:line]).to eql(14)
        expect(length_call[:fields].compact.size).to eq(6)
        expect(length_call[:fields].fetch(:name)).to eq(:length)
        expect(length_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(length_call[:fields].fetch(:forwarding)).to be(false)
        expect(length_call[:fields].fetch(:attribute_write)).to be(false)
        expect(length_call[:fields].fetch(:callee)).to eql(length_method.fetch(:id))
        expect(length_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(length_call).keys).to contain_exactly(:receiver)
        expect(length_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(length_call, :receiver).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(14)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(length_call2[:kind]).to eq(:call)
        expect(length_call2[:line]).to eql(15)
        expect(length_call2[:fields].compact.size).to eq(6)
        expect(length_call2[:fields].fetch(:name)).to eq(:length)
        expect(length_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(length_call2[:fields].fetch(:forwarding)).to be(false)
        expect(length_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(length_call2[:fields].fetch(:callee)).to eql(length_method2.fetch(:id))
        expect(length_call2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(length_call2).keys).to contain_exactly(:receiver)
        expect(length_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(length_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(15)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(16)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(16)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(2)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(16)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(index_definition.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(16)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(16)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(value_definition.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(16)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(17)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:[]=)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(true)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(17)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(2)

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(17)
        expect(argument_node9[:fields].compact.size).to eq(1)
        expect(argument_node9[:fields].fetch(:parameter)).to eql(index_definition2.fetch(:id))
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(17)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(argument_node10[:kind]).to eq(:argument)
        expect(argument_node10[:line]).to eql(17)
        expect(argument_node10[:fields].compact.size).to eq(1)
        expect(argument_node10[:fields].fetch(:parameter)).to eql(value_definition2.fetch(:id))
        expect(populated_blocks(argument_node10).keys).to contain_exactly(:value)
        expect(argument_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node10, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(17)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node2)).to be_empty
      end
    end

    context "with reads of arrays that copies of one method make from integers and from floats" do
      let(:source) { <<~RUBY }
        #{prelude}class Array
          def [](index) = Primitive.array_element(index)
        end
        def pair(x, y) = [x, y]
        p = pair(1, 2)
        q = pair(1.5, 2.5)
        r = p[0]
        s = q[0]
      RUBY

      let(:array_class) { statements.fetch(2) }
      let(:array_class_scope) { children(array_class, :body).fetch(0) }
      let(:operator_method) { children(array_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:index_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(array_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:index_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:pair_method) { statements.fetch(3) }
      let(:pair_method_scope) { children(pair_method, :body).fetch(0) }
      let(:return_value3) { children(pair_method_scope, :variables).fetch(3) }
      let(:x_definition) { children(pair_method_scope, :variables).fetch(1) }
      let(:y_definition) { children(pair_method_scope, :variables).fetch(2) }
      let(:pair_method2) { statements.fetch(4) }
      let(:pair_method2_scope) { children(pair_method2, :body).fetch(0) }
      let(:return_value4) { children(pair_method2_scope, :variables).fetch(3) }
      let(:x_definition2) { children(pair_method2_scope, :variables).fetch(1) }
      let(:y_definition2) { children(pair_method2_scope, :variables).fetch(2) }
      let(:p_definition) { variable_definitions.fetch(1) }
      let(:q_definition) { variable_definitions.fetch(2) }
      let(:r_definition) { variable_definitions.fetch(3) }
      let(:s_definition) { variable_definitions.fetch(4) }
      let(:write_p) { statements.fetch(5) }
      let(:pair_call) { children(write_p, :value).fetch(0) }
      let(:write_q) { statements.fetch(6) }
      let(:pair_call2) { children(write_q, :value).fetch(0) }
      let(:write_r) { statements.fetch(7) }
      let(:operator_call) { children(write_r, :value).fetch(0) }
      let(:write_s) { statements.fetch(8) }
      let(:operator_call2) { children(write_s, :value).fetch(0) }
      let(:constant_read_node) { children(array_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(array_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:primitive_call_node) { children(operator_method_scope, :body).fetch(0) }
      let(:argument_node) { children(primitive_call_node, :arguments).fetch(0) }
      let(:local_variable_read_node) { children(argument_node, :value).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:variable_definition_node3) { children(operator_method2_scope, :variables).fetch(0) }
      let(:primitive_call_node2) { children(operator_method2_scope, :body).fetch(0) }
      let(:argument_node2) { children(primitive_call_node2, :arguments).fetch(0) }
      let(:local_variable_read_node2) { children(argument_node2, :value).fetch(0) }
      let(:parameter_node3) { children(pair_method, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(pair_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node4) { children(pair_method_scope, :variables).fetch(0) }
      let(:array_node) { children(pair_method_scope, :body).fetch(0) }
      let(:local_variable_read_node3) { children(array_node, :elements).fetch(0) }
      let(:local_variable_read_node4) { children(array_node, :elements).fetch(1) }
      let(:parameter_node5) { children(pair_method2, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(pair_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(pair_method2_scope, :variables).fetch(0) }
      let(:array_node2) { children(pair_method2_scope, :body).fetch(0) }
      let(:local_variable_read_node5) { children(array_node2, :elements).fetch(0) }
      let(:local_variable_read_node6) { children(array_node2, :elements).fetch(1) }
      let(:local_variable_target_node) { children(write_p, :target).fetch(0) }
      let(:argument_node3) { children(pair_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(pair_call, :arguments).fetch(1) }
      let(:integer_node2) { children(argument_node4, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_q, :target).fetch(0) }
      let(:argument_node5) { children(pair_call2, :arguments).fetch(0) }
      let(:float_node) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(pair_call2, :arguments).fetch(1) }
      let(:float_node2) { children(argument_node6, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_r, :target).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node7) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node7, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_s, :target).fetch(0) }
      let(:local_variable_read_node8) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node8) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node8, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(p_definition[:kind]).to eq(:variable_definition)
        expect(p_definition[:line]).to be_nil
        expect(p_definition[:fields].compact.size).to eq(2)
        expect(p_definition[:fields].fetch(:name)).to eq(:p)
        expect(p_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(p_definition)).to be_empty

        expect(q_definition[:kind]).to eq(:variable_definition)
        expect(q_definition[:line]).to be_nil
        expect(q_definition[:fields].compact.size).to eq(2)
        expect(q_definition[:fields].fetch(:name)).to eq(:q)
        expect(q_definition[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(q_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(r_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(7)

        expect(array_class[:kind]).to eq(:class)
        expect(array_class[:line]).to eql(5)
        expect(array_class[:fields].compact.size).to eq(1)
        expect(array_class[:fields].fetch(:ancestors)).to eq(%i[Array Object BasicObject])
        expect(populated_blocks(array_class).keys).to contain_exactly(:constant_path, :body)
        expect(array_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(array_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Array)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(array_class, :body).size).to eq(1)

        expect(array_class_scope[:kind]).to eq(:scope)
        expect(array_class_scope[:line]).to eql(5)
        expect(array_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(array_class_scope).keys).to contain_exactly(:variables, :body)
        expect(array_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(array_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Array>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(array_class_scope, :body).size).to eq(2)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:[])
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(index_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(index_definition[:kind]).to eq(:variable_definition)
        expect(index_definition[:line]).to be_nil
        expect(index_definition[:fields].compact.size).to eq(2)
        expect(index_definition[:fields].fetch(:name)).to eq(:index)
        expect(index_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(primitive_call_node[:kind]).to eq(:primitive_call)
        expect(primitive_call_node[:line]).to eql(6)
        expect(primitive_call_node[:fields].compact.size).to eq(1)
        expect(primitive_call_node[:fields].fetch(:name)).to eq(:array_element)
        expect(populated_blocks(primitive_call_node).keys).to contain_exactly(:arguments)
        expect(primitive_call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(6)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(index_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(6)
        expect(operator_method2[:fields].compact.size).to eq(4)
        expect(operator_method2[:fields].fetch(:name)).to eq(:[])
        expect(operator_method2[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(6)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(index_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(6)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(index_definition2[:kind]).to eq(:variable_definition)
        expect(index_definition2[:line]).to be_nil
        expect(index_definition2[:fields].compact.size).to eq(2)
        expect(index_definition2[:fields].fetch(:name)).to eq(:index)
        expect(index_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(index_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(return_value2)).to be_empty
        expect(operator_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2_scope, :body).size).to eq(1)

        expect(primitive_call_node2[:kind]).to eq(:primitive_call)
        expect(primitive_call_node2[:line]).to eql(6)
        expect(primitive_call_node2[:fields].compact.size).to eq(1)
        expect(primitive_call_node2[:fields].fetch(:name)).to eq(:array_element)
        expect(populated_blocks(primitive_call_node2).keys).to contain_exactly(:arguments)
        expect(primitive_call_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(primitive_call_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(6)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(index_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(pair_method[:kind]).to eq(:method_definition)
        expect(pair_method[:line]).to eql(8)
        expect(pair_method[:fields].compact.size).to eq(4)
        expect(pair_method[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method[:fields].fetch(:kind)).to eq(:def)
        expect(pair_method[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(pair_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(pair_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(pair_method, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(8)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(8)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(pair_method, :body).size).to eq(1)

        expect(pair_method_scope[:kind]).to eq(:scope)
        expect(pair_method_scope[:line]).to eql(8)
        expect(pair_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method_scope).keys).to contain_exactly(:variables, :body)
        expect(pair_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value3)).to be_empty
        expect(pair_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(pair_method_scope, :body).size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(8)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(2)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(8)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(8)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(pair_method2[:kind]).to eq(:method_definition)
        expect(pair_method2[:line]).to eql(8)
        expect(pair_method2[:fields].compact.size).to eq(4)
        expect(pair_method2[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method2[:fields].fetch(:kind)).to eq(:def)
        expect(pair_method2[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(pair_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(pair_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(pair_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(8)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(8)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(y_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(pair_method2, :body).size).to eq(1)

        expect(pair_method2_scope[:kind]).to eq(:scope)
        expect(pair_method2_scope[:line]).to eql(8)
        expect(pair_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(pair_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(x_definition2[:kind]).to eq(:variable_definition)
        expect(x_definition2[:line]).to be_nil
        expect(x_definition2[:fields].compact.size).to eq(2)
        expect(x_definition2[:fields].fetch(:name)).to eq(:x)
        expect(x_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition2)).to be_empty

        expect(y_definition2[:kind]).to eq(:variable_definition)
        expect(y_definition2[:line]).to be_nil
        expect(y_definition2[:fields].compact.size).to eq(2)
        expect(y_definition2[:fields].fetch(:name)).to eq(:y)
        expect(y_definition2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(y_definition2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(pair_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(pair_method2_scope, :body).size).to eq(1)

        expect(array_node2[:kind]).to eq(:array)
        expect(array_node2[:line]).to eql(8)
        expect(array_node2[:fields].compact.size).to eq(1)
        expect(array_node2[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(array_node2).keys).to contain_exactly(:elements)
        expect(array_node2[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node2, :elements).size).to eq(2)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(8)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(x_definition2.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(8)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(y_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(write_p[:kind]).to eq(:write)
        expect(write_p[:line]).to eql(9)
        expect(write_p[:fields].compact).to be_empty
        expect(populated_blocks(write_p).keys).to contain_exactly(:target, :value)
        expect(write_p[:blocks][:target][:reachable]).to be_nil
        expect(children(write_p, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(9)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_p, :value).size).to eq(1)

        expect(pair_call[:kind]).to eq(:call)
        expect(pair_call[:line]).to eql(9)
        expect(pair_call[:fields].compact.size).to eq(6)
        expect(pair_call[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call[:fields].fetch(:callee)).to eql(pair_method.fetch(:id))
        expect(pair_call[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(pair_call).keys).to contain_exactly(:arguments)
        expect(pair_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(pair_call, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_q[:kind]).to eq(:write)
        expect(write_q[:line]).to eql(10)
        expect(write_q[:fields].compact).to be_empty
        expect(populated_blocks(write_q).keys).to contain_exactly(:target, :value)
        expect(write_q[:blocks][:target][:reachable]).to be_nil
        expect(children(write_q, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(10)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_q, :value).size).to eq(1)

        expect(pair_call2[:kind]).to eq(:call)
        expect(pair_call2[:line]).to eql(10)
        expect(pair_call2[:fields].compact.size).to eq(6)
        expect(pair_call2[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call2[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call2[:fields].fetch(:callee)).to eql(pair_method2.fetch(:id))
        expect(pair_call2[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(pair_call2).keys).to contain_exactly(:arguments)
        expect(pair_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(pair_call2, :arguments).size).to eq(2)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(10)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(x_definition2.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(10)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(10)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(y_definition2.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(10)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node2)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(11)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(11)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(11)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:[])
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(11)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(11)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(index_definition.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(11)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(12)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(12)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(12)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:[])
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(12)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:"Array[Float]")
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(12)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(index_definition2.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(12)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node4)).to be_empty
      end
    end

    context "with a method that calls itself with an array it makes" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          def ==(other) = true
          def -(other) = self
        end
        def r(n, a) = n == 0 ? a : r(n - 1, [1])
        x = r(3, [2])
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:operator_method2) { children(integer_class_scope, :body).fetch(1) }
      let(:operator_method2_scope) { children(operator_method2, :body).fetch(0) }
      let(:return_value2) { children(operator_method2_scope, :variables).fetch(2) }
      let(:other_definition2) { children(operator_method2_scope, :variables).fetch(1) }
      let(:self_definition2) { children(operator_method2_scope, :variables).fetch(0) }
      let(:r_method) { statements.fetch(3) }
      let(:r_method_scope) { children(r_method, :body).fetch(0) }
      let(:return_value3) { children(r_method_scope, :variables).fetch(3) }
      let(:n_definition) { children(r_method_scope, :variables).fetch(1) }
      let(:a_definition) { children(r_method_scope, :variables).fetch(2) }
      let(:r_method2) { statements.fetch(4) }
      let(:r_method2_scope) { children(r_method2, :body).fetch(0) }
      let(:n_definition2) { children(r_method2_scope, :variables).fetch(1) }
      let(:a_definition2) { children(r_method2_scope, :variables).fetch(2) }
      let(:return_value4) { children(r_method2_scope, :variables).fetch(3) }
      let(:r_method3) { statements.fetch(5) }
      let(:r_method3_scope) { children(r_method3, :body).fetch(0) }
      let(:n_definition3) { children(r_method3_scope, :variables).fetch(1) }
      let(:a_definition3) { children(r_method3_scope, :variables).fetch(2) }
      let(:return_value5) { children(r_method3_scope, :variables).fetch(3) }
      let(:x_definition) { variable_definitions.fetch(1) }
      let(:conditional) { children(r_method_scope, :body).fetch(0) }
      let(:r_call) { children(conditional, :subsequent).fetch(0) }
      let(:argument_node) { children(r_call, :arguments).fetch(0) }
      let(:operator_call) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(r_call, :arguments).fetch(1) }
      let(:operator_call2) { children(conditional, :predicate).fetch(0) }
      let(:conditional2) { children(r_method2_scope, :body).fetch(0) }
      let(:r_call2) { children(conditional2, :subsequent).fetch(0) }
      let(:argument_node3) { children(r_call2, :arguments).fetch(0) }
      let(:operator_call3) { children(argument_node3, :value).fetch(0) }
      let(:argument_node4) { children(r_call2, :arguments).fetch(1) }
      let(:operator_call4) { children(conditional2, :predicate).fetch(0) }
      let(:conditional3) { children(r_method3_scope, :body).fetch(0) }
      let(:r_call3) { children(conditional3, :subsequent).fetch(0) }
      let(:argument_node5) { children(r_call3, :arguments).fetch(0) }
      let(:operator_call5) { children(argument_node5, :value).fetch(0) }
      let(:argument_node6) { children(r_call3, :arguments).fetch(1) }
      let(:operator_call6) { children(conditional3, :predicate).fetch(0) }
      let(:write_x) { statements.fetch(6) }
      let(:r_call4) { children(write_x, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:true_kind_node) { children(operator_method_scope, :body).fetch(0) }
      let(:parameter_node2) { children(operator_method2, :positional_parameters).fetch(0) }
      let(:local_variable_read_node) { children(operator_method2_scope, :body).fetch(0) }
      let(:parameter_node3) { children(r_method, :positional_parameters).fetch(0) }
      let(:parameter_node4) { children(r_method, :positional_parameters).fetch(1) }
      let(:variable_definition_node3) { children(r_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(conditional, :statements).fetch(0) }
      let(:local_variable_read_node3) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node7) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node) { children(argument_node7, :value).fetch(0) }
      let(:array_node) { children(argument_node2, :value).fetch(0) }
      let(:integer_node2) { children(array_node, :elements).fetch(0) }
      let(:local_variable_read_node4) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node8) { children(operator_call2, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node8, :value).fetch(0) }
      let(:parameter_node5) { children(r_method2, :positional_parameters).fetch(0) }
      let(:parameter_node6) { children(r_method2, :positional_parameters).fetch(1) }
      let(:variable_definition_node4) { children(r_method2_scope, :variables).fetch(0) }
      let(:local_variable_read_node5) { children(conditional2, :statements).fetch(0) }
      let(:local_variable_read_node6) { children(operator_call3, :receiver).fetch(0) }
      let(:argument_node9) { children(operator_call3, :arguments).fetch(0) }
      let(:integer_node4) { children(argument_node9, :value).fetch(0) }
      let(:array_node2) { children(argument_node4, :value).fetch(0) }
      let(:integer_node5) { children(array_node2, :elements).fetch(0) }
      let(:local_variable_read_node7) { children(operator_call4, :receiver).fetch(0) }
      let(:argument_node10) { children(operator_call4, :arguments).fetch(0) }
      let(:integer_node6) { children(argument_node10, :value).fetch(0) }
      let(:parameter_node7) { children(r_method3, :positional_parameters).fetch(0) }
      let(:parameter_node8) { children(r_method3, :positional_parameters).fetch(1) }
      let(:variable_definition_node5) { children(r_method3_scope, :variables).fetch(0) }
      let(:local_variable_read_node8) { children(conditional3, :statements).fetch(0) }
      let(:local_variable_read_node9) { children(operator_call5, :receiver).fetch(0) }
      let(:argument_node11) { children(operator_call5, :arguments).fetch(0) }
      let(:integer_node7) { children(argument_node11, :value).fetch(0) }
      let(:array_node3) { children(argument_node6, :value).fetch(0) }
      let(:integer_node8) { children(array_node3, :elements).fetch(0) }
      let(:local_variable_read_node10) { children(operator_call6, :receiver).fetch(0) }
      let(:argument_node12) { children(operator_call6, :arguments).fetch(0) }
      let(:integer_node9) { children(argument_node12, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:argument_node13) { children(r_call4, :arguments).fetch(0) }
      let(:integer_node10) { children(argument_node13, :value).fetch(0) }
      let(:argument_node14) { children(r_call4, :arguments).fetch(1) }
      let(:array_node4) { children(argument_node14, :value).fetch(0) }
      let(:integer_node11) { children(array_node4, :elements).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(x_definition)).to be_empty
        expect(statements.drop(2).size).to eq(5)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(5)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object BasicObject])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(5)
        expect(integer_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(integer_class_scope).keys).to contain_exactly(:variables, :body)
        expect(integer_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(integer_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Integer>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(integer_class_scope, :body).size).to eq(2)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:==)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(6)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(6)
        expect(operator_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(other_definition[:kind]).to eq(:variable_definition)
        expect(other_definition[:line]).to be_nil
        expect(other_definition[:fields].compact.size).to eq(2)
        expect(other_definition[:fields].fetch(:name)).to eq(:other)
        expect(other_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(return_value)).to be_empty
        expect(operator_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method_scope, :body).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(6)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(operator_method2[:kind]).to eq(:method_definition)
        expect(operator_method2[:line]).to eql(7)
        expect(operator_method2[:fields].compact.size).to eq(4)
        expect(operator_method2[:fields].fetch(:name)).to eq(:-)
        expect(operator_method2[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method2[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(operator_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method2, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(7)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(operator_method2[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2, :body).size).to eq(1)

        expect(operator_method2_scope[:kind]).to eq(:scope)
        expect(operator_method2_scope[:line]).to eql(7)
        expect(operator_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(operator_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(operator_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(operator_method2_scope, :variables).size).to eq(3)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(self_definition2)).to be_empty

        expect(other_definition2[:kind]).to eq(:variable_definition)
        expect(other_definition2[:line]).to be_nil
        expect(other_definition2[:fields].compact.size).to eq(2)
        expect(other_definition2[:fields].fetch(:name)).to eq(:other)
        expect(other_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(other_definition2)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(operator_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method2_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(r_method[:kind]).to eq(:method_definition)
        expect(r_method[:line]).to eql(9)
        expect(r_method[:fields].compact.size).to eq(4)
        expect(r_method[:fields].fetch(:name)).to eq(:r)
        expect(r_method[:fields].fetch(:kind)).to eq(:def)
        expect(r_method[:fields].fetch(:forwarding)).to be(false)
        expect(r_method[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(r_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(r_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(r_method, :positional_parameters).size).to eq(2)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to eql(9)
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to eql(9)
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(r_method, :body).size).to eq(1)

        expect(r_method_scope[:kind]).to eq(:scope)
        expect(r_method_scope[:line]).to eql(9)
        expect(r_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(n_definition[:kind]).to eq(:variable_definition)
        expect(n_definition[:line]).to be_nil
        expect(n_definition[:fields].compact.size).to eq(2)
        expect(n_definition[:fields].fetch(:name)).to eq(:n)
        expect(n_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(n_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(a_definition)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value3)).to be_empty
        expect(children(r_method_scope, :body).size).to eq(1)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(9)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(conditional).keys).to contain_exactly(:statements, :subsequent, :predicate)
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(r_call[:kind]).to eq(:call)
        expect(r_call[:line]).to eql(9)
        expect(r_call[:fields].compact.size).to eq(6)
        expect(r_call[:fields].fetch(:name)).to eq(:r)
        expect(r_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(r_call[:fields].fetch(:forwarding)).to be(false)
        expect(r_call[:fields].fetch(:attribute_write)).to be(false)
        expect(r_call[:fields].fetch(:callee)).to eql(r_method2.fetch(:id))
        expect(r_call[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(r_call).keys).to contain_exactly(:arguments)
        expect(children(r_call, :arguments).size).to eq(2)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(n_definition2.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(children(argument_node, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(9)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:-)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(9)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(9)
        expect(argument_node7[:fields].compact.size).to eq(1)
        expect(argument_node7[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(9)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(9)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(9)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(children(conditional, :predicate).size).to eq(1)

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(9)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:==)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(9)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(9)
        expect(argument_node8[:fields].compact.size).to eq(1)
        expect(argument_node8[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(9)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(r_method2[:kind]).to eq(:method_definition)
        expect(r_method2[:line]).to eql(9)
        expect(r_method2[:fields].compact.size).to eq(4)
        expect(r_method2[:fields].fetch(:name)).to eq(:r)
        expect(r_method2[:fields].fetch(:kind)).to eq(:def)
        expect(r_method2[:fields].fetch(:forwarding)).to be(false)
        expect(r_method2[:fields].fetch(:return_variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(r_method2).keys).to contain_exactly(:positional_parameters, :body)
        expect(r_method2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(r_method2, :positional_parameters).size).to eq(2)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to eql(9)
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(n_definition2.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to eql(9)
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(r_method2, :body).size).to eq(1)

        expect(r_method2_scope[:kind]).to eq(:scope)
        expect(r_method2_scope[:line]).to eql(9)
        expect(r_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(r_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(r_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r_method2_scope, :variables).size).to eq(4)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(n_definition2[:kind]).to eq(:variable_definition)
        expect(n_definition2[:line]).to be_nil
        expect(n_definition2[:fields].compact.size).to eq(2)
        expect(n_definition2[:fields].fetch(:name)).to eq(:n)
        expect(n_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(n_definition2)).to be_empty

        expect(a_definition2[:kind]).to eq(:variable_definition)
        expect(a_definition2[:line]).to be_nil
        expect(a_definition2[:fields].compact.size).to eq(2)
        expect(a_definition2[:fields].fetch(:name)).to eq(:a)
        expect(a_definition2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(a_definition2)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(children(r_method2_scope, :body).size).to eq(1)

        expect(conditional2[:kind]).to eq(:if)
        expect(conditional2[:line]).to eql(9)
        expect(conditional2[:fields].compact.size).to eq(1)
        expect(conditional2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(conditional2).keys).to contain_exactly(:statements, :subsequent, :predicate)
        expect(conditional2[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional2, :statements).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(9)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(a_definition2.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(conditional2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional2, :subsequent).size).to eq(1)

        expect(r_call2[:kind]).to eq(:call)
        expect(r_call2[:line]).to eql(9)
        expect(r_call2[:fields].compact.size).to eq(6)
        expect(r_call2[:fields].fetch(:name)).to eq(:r)
        expect(r_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(r_call2[:fields].fetch(:forwarding)).to be(false)
        expect(r_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(r_call2[:fields].fetch(:callee)).to eql(r_method3.fetch(:id))
        expect(r_call2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(r_call2).keys).to contain_exactly(:arguments)
        expect(children(r_call2, :arguments).size).to eq(2)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(9)
        expect(argument_node3[:fields].compact.size).to eq(1)
        expect(argument_node3[:fields].fetch(:parameter)).to eql(n_definition3.fetch(:id))
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(children(argument_node3, :value).size).to eq(1)

        expect(operator_call3[:kind]).to eq(:call)
        expect(operator_call3[:line]).to eql(9)
        expect(operator_call3[:fields].compact.size).to eq(6)
        expect(operator_call3[:fields].fetch(:name)).to eq(:-)
        expect(operator_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call3[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call3[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call3).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call3, :receiver).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(9)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(n_definition2.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
        expect(operator_call3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call3, :arguments).size).to eq(1)

        expect(argument_node9[:kind]).to eq(:argument)
        expect(argument_node9[:line]).to eql(9)
        expect(argument_node9[:fields].compact.size).to eq(1)
        expect(argument_node9[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node9).keys).to contain_exactly(:value)
        expect(argument_node9[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node9, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(9)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(9)
        expect(argument_node4[:fields].compact.size).to eq(1)
        expect(argument_node4[:fields].fetch(:parameter)).to eql(a_definition3.fetch(:id))
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(array_node2[:kind]).to eq(:array)
        expect(array_node2[:line]).to eql(9)
        expect(array_node2[:fields].compact.size).to eq(1)
        expect(array_node2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node2).keys).to contain_exactly(:elements)
        expect(array_node2[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node2, :elements).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(9)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty
        expect(children(conditional2, :predicate).size).to eq(1)

        expect(operator_call4[:kind]).to eq(:call)
        expect(operator_call4[:line]).to eql(9)
        expect(operator_call4[:fields].compact.size).to eq(6)
        expect(operator_call4[:fields].fetch(:name)).to eq(:==)
        expect(operator_call4[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call4[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call4[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call4[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call4[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call4).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call4[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call4, :receiver).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(9)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(n_definition2.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node7)).to be_empty
        expect(operator_call4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call4, :arguments).size).to eq(1)

        expect(argument_node10[:kind]).to eq(:argument)
        expect(argument_node10[:line]).to eql(9)
        expect(argument_node10[:fields].compact.size).to eq(1)
        expect(argument_node10[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node10).keys).to contain_exactly(:value)
        expect(argument_node10[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node10, :value).size).to eq(1)

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(9)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(r_method3[:kind]).to eq(:method_definition)
        expect(r_method3[:line]).to eql(9)
        expect(r_method3[:fields].compact.size).to eq(4)
        expect(r_method3[:fields].fetch(:name)).to eq(:r)
        expect(r_method3[:fields].fetch(:kind)).to eq(:def)
        expect(r_method3[:fields].fetch(:forwarding)).to be(false)
        expect(r_method3[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(r_method3).keys).to contain_exactly(:positional_parameters, :body)
        expect(r_method3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(r_method3, :positional_parameters).size).to eq(2)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to eql(9)
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(n_definition3.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(9)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(a_definition3.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty
        expect(children(r_method3, :body).size).to eq(1)

        expect(r_method3_scope[:kind]).to eq(:scope)
        expect(r_method3_scope[:line]).to eql(9)
        expect(r_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(r_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(r_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r_method3_scope, :variables).size).to eq(4)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(n_definition3[:kind]).to eq(:variable_definition)
        expect(n_definition3[:line]).to be_nil
        expect(n_definition3[:fields].compact.size).to eq(2)
        expect(n_definition3[:fields].fetch(:name)).to eq(:n)
        expect(n_definition3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(n_definition3)).to be_empty

        expect(a_definition3[:kind]).to eq(:variable_definition)
        expect(a_definition3[:line]).to be_nil
        expect(a_definition3[:fields].compact.size).to eq(2)
        expect(a_definition3[:fields].fetch(:name)).to eq(:a)
        expect(a_definition3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(a_definition3)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value5)).to be_empty
        expect(children(r_method3_scope, :body).size).to eq(1)

        expect(conditional3[:kind]).to eq(:if)
        expect(conditional3[:line]).to eql(9)
        expect(conditional3[:fields].compact.size).to eq(1)
        expect(conditional3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(conditional3).keys).to contain_exactly(:statements, :subsequent, :predicate)
        expect(conditional3[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional3, :statements).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(9)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(a_definition3.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node8)).to be_empty
        expect(conditional3[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional3, :subsequent).size).to eq(1)

        expect(r_call3[:kind]).to eq(:call)
        expect(r_call3[:line]).to eql(9)
        expect(r_call3[:fields].compact.size).to eq(6)
        expect(r_call3[:fields].fetch(:name)).to eq(:r)
        expect(r_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(r_call3[:fields].fetch(:forwarding)).to be(false)
        expect(r_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(r_call3[:fields].fetch(:callee)).to eql(r_method3.fetch(:id))
        expect(r_call3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(r_call3).keys).to contain_exactly(:arguments)
        expect(children(r_call3, :arguments).size).to eq(2)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(9)
        expect(argument_node5[:fields].compact.size).to eq(1)
        expect(argument_node5[:fields].fetch(:parameter)).to eql(n_definition3.fetch(:id))
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(children(argument_node5, :value).size).to eq(1)

        expect(operator_call5[:kind]).to eq(:call)
        expect(operator_call5[:line]).to eql(9)
        expect(operator_call5[:fields].compact.size).to eq(6)
        expect(operator_call5[:fields].fetch(:name)).to eq(:-)
        expect(operator_call5[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call5[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call5[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call5[:fields].fetch(:callee)).to eql(operator_method2.fetch(:id))
        expect(operator_call5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call5).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call5, :receiver).size).to eq(1)

        expect(local_variable_read_node9[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node9[:line]).to eql(9)
        expect(local_variable_read_node9[:fields].compact.size).to eq(2)
        expect(local_variable_read_node9[:fields].fetch(:variable)).to eql(n_definition3.fetch(:id))
        expect(local_variable_read_node9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node9)).to be_empty
        expect(operator_call5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call5, :arguments).size).to eq(1)

        expect(argument_node11[:kind]).to eq(:argument)
        expect(argument_node11[:line]).to eql(9)
        expect(argument_node11[:fields].compact.size).to eq(1)
        expect(argument_node11[:fields].fetch(:parameter)).to eql(other_definition2.fetch(:id))
        expect(populated_blocks(argument_node11).keys).to contain_exactly(:value)
        expect(argument_node11[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node11, :value).size).to eq(1)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(9)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(9)
        expect(argument_node6[:fields].compact.size).to eq(1)
        expect(argument_node6[:fields].fetch(:parameter)).to eql(a_definition3.fetch(:id))
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(array_node3[:kind]).to eq(:array)
        expect(array_node3[:line]).to eql(9)
        expect(array_node3[:fields].compact.size).to eq(1)
        expect(array_node3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node3).keys).to contain_exactly(:elements)
        expect(array_node3[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node3, :elements).size).to eq(1)

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(9)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node8)).to be_empty
        expect(children(conditional3, :predicate).size).to eq(1)

        expect(operator_call6[:kind]).to eq(:call)
        expect(operator_call6[:line]).to eql(9)
        expect(operator_call6[:fields].compact.size).to eq(6)
        expect(operator_call6[:fields].fetch(:name)).to eq(:==)
        expect(operator_call6[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call6[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call6[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call6[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call6[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call6).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call6[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call6, :receiver).size).to eq(1)

        expect(local_variable_read_node10[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node10[:line]).to eql(9)
        expect(local_variable_read_node10[:fields].compact.size).to eq(2)
        expect(local_variable_read_node10[:fields].fetch(:variable)).to eql(n_definition3.fetch(:id))
        expect(local_variable_read_node10[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node10)).to be_empty
        expect(operator_call6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call6, :arguments).size).to eq(1)

        expect(argument_node12[:kind]).to eq(:argument)
        expect(argument_node12[:line]).to eql(9)
        expect(argument_node12[:fields].compact.size).to eq(1)
        expect(argument_node12[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node12).keys).to contain_exactly(:value)
        expect(argument_node12[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node12, :value).size).to eq(1)

        expect(integer_node9[:kind]).to eq(:integer)
        expect(integer_node9[:line]).to eql(9)
        expect(integer_node9[:fields].compact.size).to eq(1)
        expect(integer_node9[:fields].fetch(:value)).to eql(0)
        expect(populated_blocks(integer_node9)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(10)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(10)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_x, :value).size).to eq(1)

        expect(r_call4[:kind]).to eq(:call)
        expect(r_call4[:line]).to eql(10)
        expect(r_call4[:fields].compact.size).to eq(6)
        expect(r_call4[:fields].fetch(:name)).to eq(:r)
        expect(r_call4[:fields].fetch(:safe_navigation)).to be(false)
        expect(r_call4[:fields].fetch(:forwarding)).to be(false)
        expect(r_call4[:fields].fetch(:attribute_write)).to be(false)
        expect(r_call4[:fields].fetch(:callee)).to eql(r_method.fetch(:id))
        expect(r_call4[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(r_call4).keys).to contain_exactly(:arguments)
        expect(r_call4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(r_call4, :arguments).size).to eq(2)

        expect(argument_node13[:kind]).to eq(:argument)
        expect(argument_node13[:line]).to eql(10)
        expect(argument_node13[:fields].compact.size).to eq(1)
        expect(argument_node13[:fields].fetch(:parameter)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(argument_node13).keys).to contain_exactly(:value)
        expect(argument_node13[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node13, :value).size).to eq(1)

        expect(integer_node10[:kind]).to eq(:integer)
        expect(integer_node10[:line]).to eql(10)
        expect(integer_node10[:fields].compact.size).to eq(1)
        expect(integer_node10[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node10)).to be_empty

        expect(argument_node14[:kind]).to eq(:argument)
        expect(argument_node14[:line]).to eql(10)
        expect(argument_node14[:fields].compact.size).to eq(1)
        expect(argument_node14[:fields].fetch(:parameter)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(argument_node14).keys).to contain_exactly(:value)
        expect(argument_node14[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node14, :value).size).to eq(1)

        expect(array_node4[:kind]).to eq(:array)
        expect(array_node4[:line]).to eql(10)
        expect(array_node4[:fields].compact.size).to eq(1)
        expect(array_node4[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node4).keys).to contain_exactly(:elements)
        expect(array_node4[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node4, :elements).size).to eq(1)

        expect(integer_node11[:kind]).to eq(:integer)
        expect(integer_node11[:line]).to eql(10)
        expect(integer_node11[:fields].compact.size).to eq(1)
        expect(integer_node11[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node11)).to be_empty
      end
    end

    context "with yields of an array to blocks that take two, one, a comma, defaults and a keyword" do
      let(:source) { <<~RUBY }
        #{prelude}def pair = yield([1, 2])
        def maybe = yield(([3] if false))
        def two = yield([1, 2], 3)
        a = pair { |p, q| q }
        b = pair { |p| p }
        c = pair { |p,| p }
        d = pair { |p, q = 9| q }
        e = pair { |p = 5| p }
        f = pair { |p, k: 1| p }
        g = maybe { |p, q| p }
        h = two { |p, q| p }
      RUBY

      let(:pair_method) { statements.fetch(2) }
      let(:pair_method_scope) { children(pair_method, :body).fetch(0) }
      let(:return_value) { children(pair_method_scope, :variables).fetch(1) }
      let(:return_value2) { children(pair_method_scope, :variables).fetch(2) }
      let(:write_f) { statements.fetch(14) }
      let(:pair_call) { children(write_f, :value).fetch(0) }
      let(:block_node) { children(pair_call, :block).fetch(0) }
      let(:pair_method2) { statements.fetch(3) }
      let(:pair_method2_scope) { children(pair_method2, :body).fetch(0) }
      let(:return_value3) { children(pair_method2_scope, :variables).fetch(1) }
      let(:return_value4) { children(pair_method2_scope, :variables).fetch(2) }
      let(:write_a) { statements.fetch(9) }
      let(:pair_call2) { children(write_a, :value).fetch(0) }
      let(:block_node2) { children(pair_call2, :block).fetch(0) }
      let(:pair_method3) { statements.fetch(4) }
      let(:pair_method3_scope) { children(pair_method3, :body).fetch(0) }
      let(:return_value5) { children(pair_method3_scope, :variables).fetch(1) }
      let(:return_value6) { children(pair_method3_scope, :variables).fetch(2) }
      let(:write_b) { statements.fetch(10) }
      let(:pair_call3) { children(write_b, :value).fetch(0) }
      let(:block_node3) { children(pair_call3, :block).fetch(0) }
      let(:write_e) { statements.fetch(13) }
      let(:pair_call4) { children(write_e, :value).fetch(0) }
      let(:block_node4) { children(pair_call4, :block).fetch(0) }
      let(:pair_method4) { statements.fetch(5) }
      let(:pair_method4_scope) { children(pair_method4, :body).fetch(0) }
      let(:return_value7) { children(pair_method4_scope, :variables).fetch(1) }
      let(:return_value8) { children(pair_method4_scope, :variables).fetch(2) }
      let(:write_c) { statements.fetch(11) }
      let(:pair_call5) { children(write_c, :value).fetch(0) }
      let(:block_node5) { children(pair_call5, :block).fetch(0) }
      let(:pair_method5) { statements.fetch(6) }
      let(:pair_method5_scope) { children(pair_method5, :body).fetch(0) }
      let(:return_value9) { children(pair_method5_scope, :variables).fetch(1) }
      let(:return_value10) { children(pair_method5_scope, :variables).fetch(2) }
      let(:write_d) { statements.fetch(12) }
      let(:pair_call6) { children(write_d, :value).fetch(0) }
      let(:block_node6) { children(pair_call6, :block).fetch(0) }
      let(:maybe_method) { statements.fetch(7) }
      let(:maybe_method_scope) { children(maybe_method, :body).fetch(0) }
      let(:return_value11) { children(maybe_method_scope, :variables).fetch(1) }
      let(:return_value12) { children(maybe_method_scope, :variables).fetch(2) }
      let(:write_g) { statements.fetch(15) }
      let(:maybe_call) { children(write_g, :value).fetch(0) }
      let(:block_node7) { children(maybe_call, :block).fetch(0) }
      let(:two_method) { statements.fetch(8) }
      let(:two_method_scope) { children(two_method, :body).fetch(0) }
      let(:return_value13) { children(two_method_scope, :variables).fetch(1) }
      let(:return_value14) { children(two_method_scope, :variables).fetch(2) }
      let(:write_h) { statements.fetch(16) }
      let(:two_call) { children(write_h, :value).fetch(0) }
      let(:block_node8) { children(two_call, :block).fetch(0) }
      let(:a_definition) { variable_definitions.fetch(1) }
      let(:block_node2_scope) { children(block_node2, :body).fetch(0) }
      let(:return_value15) { children(block_node2_scope, :variables).fetch(2) }
      let(:p_definition) { children(block_node2_scope, :variables).fetch(0) }
      let(:q_definition) { children(block_node2_scope, :variables).fetch(1) }
      let(:b_definition) { variable_definitions.fetch(2) }
      let(:block_node3_scope) { children(block_node3, :body).fetch(0) }
      let(:return_value16) { children(block_node3_scope, :variables).fetch(1) }
      let(:p_definition2) { children(block_node3_scope, :variables).fetch(0) }
      let(:c_definition) { variable_definitions.fetch(3) }
      let(:block_node5_scope) { children(block_node5, :body).fetch(0) }
      let(:return_value17) { children(block_node5_scope, :variables).fetch(1) }
      let(:p_definition3) { children(block_node5_scope, :variables).fetch(0) }
      let(:d_definition) { variable_definitions.fetch(4) }
      let(:block_node6_scope) { children(block_node6, :body).fetch(0) }
      let(:return_value18) { children(block_node6_scope, :variables).fetch(2) }
      let(:p_definition4) { children(block_node6_scope, :variables).fetch(0) }
      let(:q_definition2) { children(block_node6_scope, :variables).fetch(1) }
      let(:e_definition) { variable_definitions.fetch(5) }
      let(:block_node4_scope) { children(block_node4, :body).fetch(0) }
      let(:return_value19) { children(block_node4_scope, :variables).fetch(1) }
      let(:p_definition5) { children(block_node4_scope, :variables).fetch(0) }
      let(:f_definition) { variable_definitions.fetch(6) }
      let(:block_scope) { children(block_node, :body).fetch(0) }
      let(:return_value20) { children(block_scope, :variables).fetch(2) }
      let(:p_definition6) { children(block_scope, :variables).fetch(0) }
      let(:k_definition) { children(block_scope, :variables).fetch(1) }
      let(:g_definition) { variable_definitions.fetch(7) }
      let(:block_node7_scope) { children(block_node7, :body).fetch(0) }
      let(:return_value21) { children(block_node7_scope, :variables).fetch(2) }
      let(:p_definition7) { children(block_node7_scope, :variables).fetch(0) }
      let(:q_definition3) { children(block_node7_scope, :variables).fetch(1) }
      let(:h_definition) { variable_definitions.fetch(8) }
      let(:block_node8_scope) { children(block_node8, :body).fetch(0) }
      let(:return_value22) { children(block_node8_scope, :variables).fetch(2) }
      let(:p_definition8) { children(block_node8_scope, :variables).fetch(0) }
      let(:q_definition4) { children(block_node8_scope, :variables).fetch(1) }
      let(:parameter_node) { children(pair_method, :block_parameter).fetch(0) }
      let(:variable_definition_node) { children(pair_method_scope, :variables).fetch(0) }
      let(:yield_node) { children(pair_method_scope, :body).fetch(0) }
      let(:argument_node) { children(yield_node, :arguments).fetch(0) }
      let(:array_node) { children(argument_node, :value).fetch(0) }
      let(:integer_node) { children(array_node, :elements).fetch(0) }
      let(:integer_node2) { children(array_node, :elements).fetch(1) }
      let(:parameter_node2) { children(pair_method2, :block_parameter).fetch(0) }
      let(:variable_definition_node2) { children(pair_method2_scope, :variables).fetch(0) }
      let(:yield_node2) { children(pair_method2_scope, :body).fetch(0) }
      let(:argument_node2) { children(yield_node2, :arguments).fetch(0) }
      let(:array_node2) { children(argument_node2, :value).fetch(0) }
      let(:integer_node3) { children(array_node2, :elements).fetch(0) }
      let(:integer_node4) { children(array_node2, :elements).fetch(1) }
      let(:parameter_node3) { children(pair_method3, :block_parameter).fetch(0) }
      let(:variable_definition_node3) { children(pair_method3_scope, :variables).fetch(0) }
      let(:yield_node3) { children(pair_method3_scope, :body).fetch(0) }
      let(:argument_node3) { children(yield_node3, :arguments).fetch(0) }
      let(:array_node3) { children(argument_node3, :value).fetch(0) }
      let(:integer_node5) { children(array_node3, :elements).fetch(0) }
      let(:integer_node6) { children(array_node3, :elements).fetch(1) }
      let(:parameter_node4) { children(pair_method4, :block_parameter).fetch(0) }
      let(:variable_definition_node4) { children(pair_method4_scope, :variables).fetch(0) }
      let(:yield_node4) { children(pair_method4_scope, :body).fetch(0) }
      let(:argument_node4) { children(yield_node4, :arguments).fetch(0) }
      let(:array_node4) { children(argument_node4, :value).fetch(0) }
      let(:integer_node7) { children(array_node4, :elements).fetch(0) }
      let(:integer_node8) { children(array_node4, :elements).fetch(1) }
      let(:parameter_node5) { children(pair_method5, :block_parameter).fetch(0) }
      let(:variable_definition_node5) { children(pair_method5_scope, :variables).fetch(0) }
      let(:yield_node5) { children(pair_method5_scope, :body).fetch(0) }
      let(:argument_node5) { children(yield_node5, :arguments).fetch(0) }
      let(:array_node5) { children(argument_node5, :value).fetch(0) }
      let(:integer_node9) { children(array_node5, :elements).fetch(0) }
      let(:integer_node10) { children(array_node5, :elements).fetch(1) }
      let(:parameter_node6) { children(maybe_method, :block_parameter).fetch(0) }
      let(:variable_definition_node6) { children(maybe_method_scope, :variables).fetch(0) }
      let(:yield_node6) { children(maybe_method_scope, :body).fetch(0) }
      let(:argument_node6) { children(yield_node6, :arguments).fetch(0) }
      let(:statements_node) { children(argument_node6, :value).fetch(0) }
      let(:if_node) { children(statements_node, :body).fetch(0) }
      let(:false_kind_node) { children(if_node, :predicate).fetch(0) }
      let(:array_node6) { children(if_node, :statements).fetch(0) }
      let(:integer_node11) { children(array_node6, :elements).fetch(0) }
      let(:parameter_node7) { children(two_method, :block_parameter).fetch(0) }
      let(:variable_definition_node7) { children(two_method_scope, :variables).fetch(0) }
      let(:yield_node7) { children(two_method_scope, :body).fetch(0) }
      let(:argument_node7) { children(yield_node7, :arguments).fetch(0) }
      let(:array_node7) { children(argument_node7, :value).fetch(0) }
      let(:integer_node12) { children(array_node7, :elements).fetch(0) }
      let(:integer_node13) { children(array_node7, :elements).fetch(1) }
      let(:argument_node8) { children(yield_node7, :arguments).fetch(1) }
      let(:integer_node14) { children(argument_node8, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:parameter_node8) { children(block_node2, :positional_parameters).fetch(0) }
      let(:parameter_node9) { children(block_node2, :positional_parameters).fetch(1) }
      let(:local_variable_read_node) { children(block_node2_scope, :body).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:parameter_node10) { children(block_node3, :positional_parameters).fetch(0) }
      let(:local_variable_read_node2) { children(block_node3_scope, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_c, :target).fetch(0) }
      let(:parameter_node11) { children(block_node5, :positional_parameters).fetch(0) }
      let(:local_variable_read_node3) { children(block_node5_scope, :body).fetch(0) }
      let(:local_variable_target_node4) { children(write_d, :target).fetch(0) }
      let(:parameter_node12) { children(block_node6, :positional_parameters).fetch(0) }
      let(:parameter_node13) { children(block_node6, :positional_parameters).fetch(1) }
      let(:integer_node15) { children(parameter_node13, :value).fetch(0) }
      let(:local_variable_read_node4) { children(block_node6_scope, :body).fetch(0) }
      let(:local_variable_target_node5) { children(write_e, :target).fetch(0) }
      let(:parameter_node14) { children(block_node4, :positional_parameters).fetch(0) }
      let(:integer_node16) { children(parameter_node14, :value).fetch(0) }
      let(:local_variable_read_node5) { children(block_node4_scope, :body).fetch(0) }
      let(:local_variable_target_node6) { children(write_f, :target).fetch(0) }
      let(:block_node_block_names) { %i[positional_parameters keyword_parameters body] }
      let(:parameter_node15) { children(block_node, :positional_parameters).fetch(0) }
      let(:parameter_node16) { children(block_node, :keyword_parameters).fetch(0) }
      let(:integer_node17) { children(parameter_node16, :value).fetch(0) }
      let(:local_variable_read_node6) { children(block_scope, :body).fetch(0) }
      let(:local_variable_target_node7) { children(write_g, :target).fetch(0) }
      let(:parameter_node17) { children(block_node7, :positional_parameters).fetch(0) }
      let(:parameter_node18) { children(block_node7, :positional_parameters).fetch(1) }
      let(:local_variable_read_node7) { children(block_node7_scope, :body).fetch(0) }
      let(:local_variable_target_node8) { children(write_h, :target).fetch(0) }
      let(:parameter_node19) { children(block_node8, :positional_parameters).fetch(0) }
      let(:parameter_node20) { children(block_node8, :positional_parameters).fetch(1) }
      let(:local_variable_read_node8) { children(block_node8_scope, :body).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(9)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(d_definition)).to be_empty

        expect(e_definition[:kind]).to eq(:variable_definition)
        expect(e_definition[:line]).to be_nil
        expect(e_definition[:fields].compact.size).to eq(2)
        expect(e_definition[:fields].fetch(:name)).to eq(:e)
        expect(e_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(e_definition)).to be_empty

        expect(f_definition[:kind]).to eq(:variable_definition)
        expect(f_definition[:line]).to be_nil
        expect(f_definition[:fields].compact.size).to eq(2)
        expect(f_definition[:fields].fetch(:name)).to eq(:f)
        expect(f_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(f_definition)).to be_empty

        expect(g_definition[:kind]).to eq(:variable_definition)
        expect(g_definition[:line]).to be_nil
        expect(g_definition[:fields].compact.size).to eq(2)
        expect(g_definition[:fields].fetch(:name)).to eq(:g)
        expect(g_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(g_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(h_definition)).to be_empty
        expect(statements.drop(2).size).to eq(15)

        expect(pair_method[:kind]).to eq(:method_definition)
        expect(pair_method[:line]).to eql(5)
        expect(pair_method[:fields].compact.size).to eq(4)
        expect(pair_method[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method[:fields].fetch(:kind)).to eq(:def)
        expect(pair_method[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(pair_method).keys).to contain_exactly(:block_parameter, :body)
        expect(pair_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(pair_method, :block_parameter).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to be_nil
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(pair_method, :body).size).to eq(1)

        expect(pair_method_scope[:kind]).to eq(:scope)
        expect(pair_method_scope[:line]).to eql(5)
        expect(pair_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method_scope).keys).to contain_exactly(:variables, :body)
        expect(pair_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:"Proc[(Array[Int32], k: Int32) -> Array[Int32]]")
        expect(populated_blocks(return_value2)).to be_empty
        expect(pair_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(pair_method_scope, :body).size).to eq(1)

        expect(yield_node[:kind]).to eq(:yield)
        expect(yield_node[:line]).to eql(5)
        expect(yield_node[:fields].compact.size).to eq(3)
        expect(yield_node[:fields].fetch(:block_parameter)).to eql(return_value2.fetch(:id))
        expect(yield_node[:fields].fetch(:callees)).to match([eql(block_node.fetch(:id))])
        expect(yield_node[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(yield_node).keys).to contain_exactly(:arguments)
        expect(yield_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(5)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(array_node[:kind]).to eq(:array)
        expect(array_node[:line]).to eql(5)
        expect(array_node[:fields].compact.size).to eq(1)
        expect(array_node[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node).keys).to contain_exactly(:elements)
        expect(array_node[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node, :elements).size).to eq(2)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(5)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(pair_method2[:kind]).to eq(:method_definition)
        expect(pair_method2[:line]).to eql(5)
        expect(pair_method2[:fields].compact.size).to eq(4)
        expect(pair_method2[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method2[:fields].fetch(:kind)).to eq(:def)
        expect(pair_method2[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method2[:fields].fetch(:return_variable)).to eql(return_value3.fetch(:id))
        expect(populated_blocks(pair_method2).keys).to contain_exactly(:block_parameter, :body)
        expect(pair_method2[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(pair_method2, :block_parameter).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to be_nil
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(return_value4.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(pair_method2, :body).size).to eq(1)

        expect(pair_method2_scope[:kind]).to eq(:scope)
        expect(pair_method2_scope[:line]).to eql(5)
        expect(pair_method2_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method2_scope).keys).to contain_exactly(:variables, :body)
        expect(pair_method2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method2_scope, :variables).size).to eq(3)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value3[:kind]).to eq(:variable_definition)
        expect(return_value3[:line]).to be_nil
        expect(return_value3[:fields].compact.size).to eq(1)
        expect(return_value3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value3)).to be_empty

        expect(return_value4[:kind]).to eq(:variable_definition)
        expect(return_value4[:line]).to be_nil
        expect(return_value4[:fields].compact.size).to eq(1)
        expect(return_value4[:fields].fetch(:type)).to eq(:"Proc[(Int32?, Int32?) -> Int32?]")
        expect(populated_blocks(return_value4)).to be_empty
        expect(pair_method2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(pair_method2_scope, :body).size).to eq(1)

        expect(yield_node2[:kind]).to eq(:yield)
        expect(yield_node2[:line]).to eql(5)
        expect(yield_node2[:fields].compact.size).to eq(3)
        expect(yield_node2[:fields].fetch(:block_parameter)).to eql(return_value4.fetch(:id))
        expect(yield_node2[:fields].fetch(:callees)).to match([eql(block_node2.fetch(:id))])
        expect(yield_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(yield_node2).keys).to contain_exactly(:arguments)
        expect(yield_node2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(5)
        expect(argument_node2[:fields].compact).to be_empty
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(array_node2[:kind]).to eq(:array)
        expect(array_node2[:line]).to eql(5)
        expect(array_node2[:fields].compact.size).to eq(1)
        expect(array_node2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node2).keys).to contain_exactly(:elements)
        expect(array_node2[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node2, :elements).size).to eq(2)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(5)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(5)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(pair_method3[:kind]).to eq(:method_definition)
        expect(pair_method3[:line]).to eql(5)
        expect(pair_method3[:fields].compact.size).to eq(4)
        expect(pair_method3[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method3[:fields].fetch(:kind)).to eq(:def)
        expect(pair_method3[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method3[:fields].fetch(:return_variable)).to eql(return_value5.fetch(:id))
        expect(populated_blocks(pair_method3).keys).to contain_exactly(:block_parameter, :body)
        expect(pair_method3[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(pair_method3, :block_parameter).size).to eq(1)

        expect(parameter_node3[:kind]).to eq(:parameter)
        expect(parameter_node3[:line]).to be_nil
        expect(parameter_node3[:fields].compact.size).to eq(1)
        expect(parameter_node3[:fields].fetch(:variable)).to eql(return_value6.fetch(:id))
        expect(populated_blocks(parameter_node3)).to be_empty
        expect(children(pair_method3, :body).size).to eq(1)

        expect(pair_method3_scope[:kind]).to eq(:scope)
        expect(pair_method3_scope[:line]).to eql(5)
        expect(pair_method3_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method3_scope).keys).to contain_exactly(:variables, :body)
        expect(pair_method3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method3_scope, :variables).size).to eq(3)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value5[:kind]).to eq(:variable_definition)
        expect(return_value5[:line]).to be_nil
        expect(return_value5[:fields].compact.size).to eq(1)
        expect(return_value5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value5)).to be_empty

        expect(return_value6[:kind]).to eq(:variable_definition)
        expect(return_value6[:line]).to be_nil
        expect(return_value6[:fields].compact.size).to eq(1)
        expect(return_value6[:fields].fetch(:type)).to eq(:"Proc[(Array[Int32]) -> Array[Int32]]")
        expect(populated_blocks(return_value6)).to be_empty
        expect(children(pair_method3_scope, :body).size).to eq(1)

        expect(yield_node3[:kind]).to eq(:yield)
        expect(yield_node3[:line]).to eql(5)
        expect(yield_node3[:fields].compact.size).to eq(3)
        expect(yield_node3[:fields].fetch(:block_parameter)).to eql(return_value6.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees).size).to eq(2)
        expect(yield_node3[:fields].fetch(:callees).fetch(0)).to eql(block_node3.fetch(:id))
        expect(yield_node3[:fields].fetch(:callees).fetch(1)).to eql(block_node4.fetch(:id))
        expect(yield_node3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(yield_node3).keys).to contain_exactly(:arguments)
        expect(yield_node3[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node3, :arguments).size).to eq(1)

        expect(argument_node3[:kind]).to eq(:argument)
        expect(argument_node3[:line]).to eql(5)
        expect(argument_node3[:fields].compact).to be_empty
        expect(populated_blocks(argument_node3).keys).to contain_exactly(:value)
        expect(argument_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node3, :value).size).to eq(1)

        expect(array_node3[:kind]).to eq(:array)
        expect(array_node3[:line]).to eql(5)
        expect(array_node3[:fields].compact.size).to eq(1)
        expect(array_node3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node3).keys).to contain_exactly(:elements)
        expect(array_node3[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node3, :elements).size).to eq(2)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(5)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(integer_node6[:kind]).to eq(:integer)
        expect(integer_node6[:line]).to eql(5)
        expect(integer_node6[:fields].compact.size).to eq(1)
        expect(integer_node6[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node6)).to be_empty

        expect(pair_method4[:kind]).to eq(:method_definition)
        expect(pair_method4[:line]).to eql(5)
        expect(pair_method4[:fields].compact.size).to eq(4)
        expect(pair_method4[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method4[:fields].fetch(:kind)).to eq(:def)
        expect(pair_method4[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method4[:fields].fetch(:return_variable)).to eql(return_value7.fetch(:id))
        expect(populated_blocks(pair_method4).keys).to contain_exactly(:block_parameter, :body)
        expect(pair_method4[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(pair_method4, :block_parameter).size).to eq(1)

        expect(parameter_node4[:kind]).to eq(:parameter)
        expect(parameter_node4[:line]).to be_nil
        expect(parameter_node4[:fields].compact.size).to eq(1)
        expect(parameter_node4[:fields].fetch(:variable)).to eql(return_value8.fetch(:id))
        expect(populated_blocks(parameter_node4)).to be_empty
        expect(children(pair_method4, :body).size).to eq(1)

        expect(pair_method4_scope[:kind]).to eq(:scope)
        expect(pair_method4_scope[:line]).to eql(5)
        expect(pair_method4_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method4_scope).keys).to contain_exactly(:variables, :body)
        expect(pair_method4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method4_scope, :variables).size).to eq(3)

        expect(variable_definition_node4[:kind]).to eq(:variable_definition)
        expect(variable_definition_node4[:line]).to be_nil
        expect(variable_definition_node4[:fields].compact.size).to eq(2)
        expect(variable_definition_node4[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node4[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node4)).to be_empty

        expect(return_value7[:kind]).to eq(:variable_definition)
        expect(return_value7[:line]).to be_nil
        expect(return_value7[:fields].compact.size).to eq(1)
        expect(return_value7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value7)).to be_empty

        expect(return_value8[:kind]).to eq(:variable_definition)
        expect(return_value8[:line]).to be_nil
        expect(return_value8[:fields].compact.size).to eq(1)
        expect(return_value8[:fields].fetch(:type)).to eq(:"Proc[(Int32?) -> Int32?]")
        expect(populated_blocks(return_value8)).to be_empty
        expect(pair_method4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(pair_method4_scope, :body).size).to eq(1)

        expect(yield_node4[:kind]).to eq(:yield)
        expect(yield_node4[:line]).to eql(5)
        expect(yield_node4[:fields].compact.size).to eq(3)
        expect(yield_node4[:fields].fetch(:block_parameter)).to eql(return_value8.fetch(:id))
        expect(yield_node4[:fields].fetch(:callees)).to match([eql(block_node5.fetch(:id))])
        expect(yield_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(yield_node4).keys).to contain_exactly(:arguments)
        expect(yield_node4[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node4, :arguments).size).to eq(1)

        expect(argument_node4[:kind]).to eq(:argument)
        expect(argument_node4[:line]).to eql(5)
        expect(argument_node4[:fields].compact).to be_empty
        expect(populated_blocks(argument_node4).keys).to contain_exactly(:value)
        expect(argument_node4[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node4, :value).size).to eq(1)

        expect(array_node4[:kind]).to eq(:array)
        expect(array_node4[:line]).to eql(5)
        expect(array_node4[:fields].compact.size).to eq(1)
        expect(array_node4[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node4).keys).to contain_exactly(:elements)
        expect(array_node4[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node4, :elements).size).to eq(2)

        expect(integer_node7[:kind]).to eq(:integer)
        expect(integer_node7[:line]).to eql(5)
        expect(integer_node7[:fields].compact.size).to eq(1)
        expect(integer_node7[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node7)).to be_empty

        expect(integer_node8[:kind]).to eq(:integer)
        expect(integer_node8[:line]).to eql(5)
        expect(integer_node8[:fields].compact.size).to eq(1)
        expect(integer_node8[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node8)).to be_empty

        expect(pair_method5[:kind]).to eq(:method_definition)
        expect(pair_method5[:line]).to eql(5)
        expect(pair_method5[:fields].compact.size).to eq(4)
        expect(pair_method5[:fields].fetch(:name)).to eq(:pair)
        expect(pair_method5[:fields].fetch(:kind)).to eq(:def)
        expect(pair_method5[:fields].fetch(:forwarding)).to be(false)
        expect(pair_method5[:fields].fetch(:return_variable)).to eql(return_value9.fetch(:id))
        expect(populated_blocks(pair_method5).keys).to contain_exactly(:block_parameter, :body)
        expect(pair_method5[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(pair_method5, :block_parameter).size).to eq(1)

        expect(parameter_node5[:kind]).to eq(:parameter)
        expect(parameter_node5[:line]).to be_nil
        expect(parameter_node5[:fields].compact.size).to eq(1)
        expect(parameter_node5[:fields].fetch(:variable)).to eql(return_value10.fetch(:id))
        expect(populated_blocks(parameter_node5)).to be_empty
        expect(children(pair_method5, :body).size).to eq(1)

        expect(pair_method5_scope[:kind]).to eq(:scope)
        expect(pair_method5_scope[:line]).to eql(5)
        expect(pair_method5_scope[:fields].compact).to be_empty
        expect(populated_blocks(pair_method5_scope).keys).to contain_exactly(:variables, :body)
        expect(pair_method5_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(pair_method5_scope, :variables).size).to eq(3)

        expect(variable_definition_node5[:kind]).to eq(:variable_definition)
        expect(variable_definition_node5[:line]).to be_nil
        expect(variable_definition_node5[:fields].compact.size).to eq(2)
        expect(variable_definition_node5[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node5[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node5)).to be_empty

        expect(return_value9[:kind]).to eq(:variable_definition)
        expect(return_value9[:line]).to be_nil
        expect(return_value9[:fields].compact.size).to eq(1)
        expect(return_value9[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value9)).to be_empty

        expect(return_value10[:kind]).to eq(:variable_definition)
        expect(return_value10[:line]).to be_nil
        expect(return_value10[:fields].compact.size).to eq(1)
        expect(return_value10[:fields].fetch(:type)).to eq(:"Proc[(Int32?, Int32) -> Int32]")
        expect(populated_blocks(return_value10)).to be_empty
        expect(pair_method5_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(pair_method5_scope, :body).size).to eq(1)

        expect(yield_node5[:kind]).to eq(:yield)
        expect(yield_node5[:line]).to eql(5)
        expect(yield_node5[:fields].compact.size).to eq(3)
        expect(yield_node5[:fields].fetch(:block_parameter)).to eql(return_value10.fetch(:id))
        expect(yield_node5[:fields].fetch(:callees)).to match([eql(block_node6.fetch(:id))])
        expect(yield_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(yield_node5).keys).to contain_exactly(:arguments)
        expect(yield_node5[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node5, :arguments).size).to eq(1)

        expect(argument_node5[:kind]).to eq(:argument)
        expect(argument_node5[:line]).to eql(5)
        expect(argument_node5[:fields].compact).to be_empty
        expect(populated_blocks(argument_node5).keys).to contain_exactly(:value)
        expect(argument_node5[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node5, :value).size).to eq(1)

        expect(array_node5[:kind]).to eq(:array)
        expect(array_node5[:line]).to eql(5)
        expect(array_node5[:fields].compact.size).to eq(1)
        expect(array_node5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node5).keys).to contain_exactly(:elements)
        expect(array_node5[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node5, :elements).size).to eq(2)

        expect(integer_node9[:kind]).to eq(:integer)
        expect(integer_node9[:line]).to eql(5)
        expect(integer_node9[:fields].compact.size).to eq(1)
        expect(integer_node9[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node9)).to be_empty

        expect(integer_node10[:kind]).to eq(:integer)
        expect(integer_node10[:line]).to eql(5)
        expect(integer_node10[:fields].compact.size).to eq(1)
        expect(integer_node10[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node10)).to be_empty

        expect(maybe_method[:kind]).to eq(:method_definition)
        expect(maybe_method[:line]).to eql(6)
        expect(maybe_method[:fields].compact.size).to eq(4)
        expect(maybe_method[:fields].fetch(:name)).to eq(:maybe)
        expect(maybe_method[:fields].fetch(:kind)).to eq(:def)
        expect(maybe_method[:fields].fetch(:forwarding)).to be(false)
        expect(maybe_method[:fields].fetch(:return_variable)).to eql(return_value11.fetch(:id))
        expect(populated_blocks(maybe_method).keys).to contain_exactly(:block_parameter, :body)
        expect(maybe_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(maybe_method, :block_parameter).size).to eq(1)

        expect(parameter_node6[:kind]).to eq(:parameter)
        expect(parameter_node6[:line]).to be_nil
        expect(parameter_node6[:fields].compact.size).to eq(1)
        expect(parameter_node6[:fields].fetch(:variable)).to eql(return_value12.fetch(:id))
        expect(populated_blocks(parameter_node6)).to be_empty
        expect(children(maybe_method, :body).size).to eq(1)

        expect(maybe_method_scope[:kind]).to eq(:scope)
        expect(maybe_method_scope[:line]).to eql(6)
        expect(maybe_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(maybe_method_scope).keys).to contain_exactly(:variables, :body)
        expect(maybe_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(maybe_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node6[:kind]).to eq(:variable_definition)
        expect(variable_definition_node6[:line]).to be_nil
        expect(variable_definition_node6[:fields].compact.size).to eq(2)
        expect(variable_definition_node6[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node6[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node6)).to be_empty

        expect(return_value11[:kind]).to eq(:variable_definition)
        expect(return_value11[:line]).to be_nil
        expect(return_value11[:fields].compact.size).to eq(1)
        expect(return_value11[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value11)).to be_empty

        expect(return_value12[:kind]).to eq(:variable_definition)
        expect(return_value12[:line]).to be_nil
        expect(return_value12[:fields].compact.size).to eq(1)
        expect(return_value12[:fields].fetch(:type)).to eq(:"Proc[(Int32?, Int32?) -> Int32?]")
        expect(populated_blocks(return_value12)).to be_empty
        expect(children(maybe_method_scope, :body).size).to eq(1)

        expect(yield_node6[:kind]).to eq(:yield)
        expect(yield_node6[:line]).to eql(6)
        expect(yield_node6[:fields].compact.size).to eq(3)
        expect(yield_node6[:fields].fetch(:block_parameter)).to eql(return_value12.fetch(:id))
        expect(yield_node6[:fields].fetch(:callees)).to match([eql(block_node7.fetch(:id))])
        expect(yield_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(yield_node6).keys).to contain_exactly(:arguments)
        expect(yield_node6[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node6, :arguments).size).to eq(1)

        expect(argument_node6[:kind]).to eq(:argument)
        expect(argument_node6[:line]).to eql(6)
        expect(argument_node6[:fields].compact).to be_empty
        expect(populated_blocks(argument_node6).keys).to contain_exactly(:value)
        expect(argument_node6[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node6, :value).size).to eq(1)

        expect(statements_node[:kind]).to eq(:statements)
        expect(statements_node[:line]).to eql(6)
        expect(statements_node[:fields].compact.size).to eq(1)
        expect(statements_node[:fields].fetch(:type)).to eq(:"Array[Int32]?")
        expect(populated_blocks(statements_node).keys).to contain_exactly(:body)
        expect(statements_node[:blocks][:body][:reachable]).to be_nil
        expect(children(statements_node, :body).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(6)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:"Array[Int32]?")
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(false_kind_node[:kind]).to eq(false_kind)
        expect(false_kind_node[:line]).to eql(6)
        expect(false_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(false_kind_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(if_node, :statements).size).to eq(1)

        expect(array_node6[:kind]).to eq(:array)
        expect(array_node6[:line]).to eql(6)
        expect(array_node6[:fields].compact.size).to eq(1)
        expect(array_node6[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node6).keys).to contain_exactly(:elements)
        expect(array_node6[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node6, :elements).size).to eq(1)

        expect(integer_node11[:kind]).to eq(:integer)
        expect(integer_node11[:line]).to eql(6)
        expect(integer_node11[:fields].compact.size).to eq(1)
        expect(integer_node11[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node11)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(0)

        expect(two_method[:kind]).to eq(:method_definition)
        expect(two_method[:line]).to eql(7)
        expect(two_method[:fields].compact.size).to eq(4)
        expect(two_method[:fields].fetch(:name)).to eq(:two)
        expect(two_method[:fields].fetch(:kind)).to eq(:def)
        expect(two_method[:fields].fetch(:forwarding)).to be(false)
        expect(two_method[:fields].fetch(:return_variable)).to eql(return_value13.fetch(:id))
        expect(populated_blocks(two_method).keys).to contain_exactly(:block_parameter, :body)
        expect(two_method[:blocks][:block_parameter][:reachable]).to be_nil
        expect(children(two_method, :block_parameter).size).to eq(1)

        expect(parameter_node7[:kind]).to eq(:parameter)
        expect(parameter_node7[:line]).to be_nil
        expect(parameter_node7[:fields].compact.size).to eq(1)
        expect(parameter_node7[:fields].fetch(:variable)).to eql(return_value14.fetch(:id))
        expect(populated_blocks(parameter_node7)).to be_empty
        expect(children(two_method, :body).size).to eq(1)

        expect(two_method_scope[:kind]).to eq(:scope)
        expect(two_method_scope[:line]).to eql(7)
        expect(two_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(two_method_scope).keys).to contain_exactly(:variables, :body)
        expect(two_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(two_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node7[:kind]).to eq(:variable_definition)
        expect(variable_definition_node7[:line]).to be_nil
        expect(variable_definition_node7[:fields].compact.size).to eq(2)
        expect(variable_definition_node7[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node7[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node7)).to be_empty

        expect(return_value13[:kind]).to eq(:variable_definition)
        expect(return_value13[:line]).to be_nil
        expect(return_value13[:fields].compact.size).to eq(1)
        expect(return_value13[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value13)).to be_empty

        expect(return_value14[:kind]).to eq(:variable_definition)
        expect(return_value14[:line]).to be_nil
        expect(return_value14[:fields].compact.size).to eq(1)
        expect(return_value14[:fields].fetch(:type)).to eq(:"Proc[(Array[Int32], Int32) -> Array[Int32]]")
        expect(populated_blocks(return_value14)).to be_empty
        expect(children(two_method_scope, :body).size).to eq(1)

        expect(yield_node7[:kind]).to eq(:yield)
        expect(yield_node7[:line]).to eql(7)
        expect(yield_node7[:fields].compact.size).to eq(3)
        expect(yield_node7[:fields].fetch(:block_parameter)).to eql(return_value14.fetch(:id))
        expect(yield_node7[:fields].fetch(:callees)).to match([eql(block_node8.fetch(:id))])
        expect(yield_node7[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(yield_node7).keys).to contain_exactly(:arguments)
        expect(yield_node7[:blocks][:arguments][:reachable]).to be_nil
        expect(children(yield_node7, :arguments).size).to eq(2)

        expect(argument_node7[:kind]).to eq(:argument)
        expect(argument_node7[:line]).to eql(7)
        expect(argument_node7[:fields].compact).to be_empty
        expect(populated_blocks(argument_node7).keys).to contain_exactly(:value)
        expect(argument_node7[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node7, :value).size).to eq(1)

        expect(array_node7[:kind]).to eq(:array)
        expect(array_node7[:line]).to eql(7)
        expect(array_node7[:fields].compact.size).to eq(1)
        expect(array_node7[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(array_node7).keys).to contain_exactly(:elements)
        expect(array_node7[:blocks][:elements][:reachable]).to be_nil
        expect(children(array_node7, :elements).size).to eq(2)

        expect(integer_node12[:kind]).to eq(:integer)
        expect(integer_node12[:line]).to eql(7)
        expect(integer_node12[:fields].compact.size).to eq(1)
        expect(integer_node12[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node12)).to be_empty

        expect(integer_node13[:kind]).to eq(:integer)
        expect(integer_node13[:line]).to eql(7)
        expect(integer_node13[:fields].compact.size).to eq(1)
        expect(integer_node13[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node13)).to be_empty

        expect(argument_node8[:kind]).to eq(:argument)
        expect(argument_node8[:line]).to eql(7)
        expect(argument_node8[:fields].compact).to be_empty
        expect(populated_blocks(argument_node8).keys).to contain_exactly(:value)
        expect(argument_node8[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node8, :value).size).to eq(1)

        expect(integer_node14[:kind]).to eq(:integer)
        expect(integer_node14[:line]).to eql(7)
        expect(integer_node14[:fields].compact.size).to eq(1)
        expect(integer_node14[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node14)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(8)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_a, :value).size).to eq(1)

        expect(pair_call2[:kind]).to eq(:call)
        expect(pair_call2[:line]).to eql(8)
        expect(pair_call2[:fields].compact.size).to eq(6)
        expect(pair_call2[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call2[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call2[:fields].fetch(:callee)).to eql(pair_method2.fetch(:id))
        expect(pair_call2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(pair_call2).keys).to contain_exactly(:block)
        expect(children(pair_call2, :block).size).to eq(1)

        expect(block_node2[:kind]).to eq(:block)
        expect(block_node2[:line]).to eql(8)
        expect(block_node2[:fields].compact.size).to eq(2)
        expect(block_node2[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node2[:fields].fetch(:return_variable)).to eql(return_value15.fetch(:id))
        expect(populated_blocks(block_node2).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node2[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node2, :positional_parameters).size).to eq(2)

        expect(parameter_node8[:kind]).to eq(:parameter)
        expect(parameter_node8[:line]).to eql(8)
        expect(parameter_node8[:fields].compact.size).to eq(1)
        expect(parameter_node8[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(populated_blocks(parameter_node8)).to be_empty

        expect(parameter_node9[:kind]).to eq(:parameter)
        expect(parameter_node9[:line]).to eql(8)
        expect(parameter_node9[:fields].compact.size).to eq(1)
        expect(parameter_node9[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(parameter_node9)).to be_empty
        expect(block_node2[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2, :body).size).to eq(1)

        expect(block_node2_scope[:kind]).to eq(:scope)
        expect(block_node2_scope[:line]).to eql(8)
        expect(block_node2_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node2_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node2_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node2_scope, :variables).size).to eq(3)

        expect(p_definition[:kind]).to eq(:variable_definition)
        expect(p_definition[:line]).to be_nil
        expect(p_definition[:fields].compact.size).to eq(2)
        expect(p_definition[:fields].fetch(:name)).to eq(:p)
        expect(p_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(p_definition)).to be_empty

        expect(q_definition[:kind]).to eq(:variable_definition)
        expect(q_definition[:line]).to be_nil
        expect(q_definition[:fields].compact.size).to eq(2)
        expect(q_definition[:fields].fetch(:name)).to eq(:q)
        expect(q_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(q_definition)).to be_empty

        expect(return_value15[:kind]).to eq(:variable_definition)
        expect(return_value15[:line]).to be_nil
        expect(return_value15[:fields].compact.size).to eq(1)
        expect(return_value15[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value15)).to be_empty
        expect(block_node2_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node2_scope, :body).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(8)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(9)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(9)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_b, :value).size).to eq(1)

        expect(pair_call3[:kind]).to eq(:call)
        expect(pair_call3[:line]).to eql(9)
        expect(pair_call3[:fields].compact.size).to eq(6)
        expect(pair_call3[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call3[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call3[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call3[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call3[:fields].fetch(:callee)).to eql(pair_method3.fetch(:id))
        expect(pair_call3[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(pair_call3).keys).to contain_exactly(:block)
        expect(children(pair_call3, :block).size).to eq(1)

        expect(block_node3[:kind]).to eq(:block)
        expect(block_node3[:line]).to eql(9)
        expect(block_node3[:fields].compact.size).to eq(2)
        expect(block_node3[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node3[:fields].fetch(:return_variable)).to eql(return_value16.fetch(:id))
        expect(populated_blocks(block_node3).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node3[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node3, :positional_parameters).size).to eq(1)

        expect(parameter_node10[:kind]).to eq(:parameter)
        expect(parameter_node10[:line]).to eql(9)
        expect(parameter_node10[:fields].compact.size).to eq(1)
        expect(parameter_node10[:fields].fetch(:variable)).to eql(p_definition2.fetch(:id))
        expect(populated_blocks(parameter_node10)).to be_empty
        expect(block_node3[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3, :body).size).to eq(1)

        expect(block_node3_scope[:kind]).to eq(:scope)
        expect(block_node3_scope[:line]).to eql(9)
        expect(block_node3_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node3_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node3_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node3_scope, :variables).size).to eq(2)

        expect(p_definition2[:kind]).to eq(:variable_definition)
        expect(p_definition2[:line]).to be_nil
        expect(p_definition2[:fields].compact.size).to eq(2)
        expect(p_definition2[:fields].fetch(:name)).to eq(:p)
        expect(p_definition2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(p_definition2)).to be_empty

        expect(return_value16[:kind]).to eq(:variable_definition)
        expect(return_value16[:line]).to be_nil
        expect(return_value16[:fields].compact.size).to eq(1)
        expect(return_value16[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value16)).to be_empty
        expect(block_node3_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node3_scope, :body).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(9)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(p_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node2)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(10)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(10)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_c, :value).size).to eq(1)

        expect(pair_call5[:kind]).to eq(:call)
        expect(pair_call5[:line]).to eql(10)
        expect(pair_call5[:fields].compact.size).to eq(6)
        expect(pair_call5[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call5[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call5[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call5[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call5[:fields].fetch(:callee)).to eql(pair_method4.fetch(:id))
        expect(pair_call5[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(pair_call5).keys).to contain_exactly(:block)
        expect(children(pair_call5, :block).size).to eq(1)

        expect(block_node5[:kind]).to eq(:block)
        expect(block_node5[:line]).to eql(10)
        expect(block_node5[:fields].compact.size).to eq(2)
        expect(block_node5[:fields].fetch(:trailing_comma)).to be(true)
        expect(block_node5[:fields].fetch(:return_variable)).to eql(return_value17.fetch(:id))
        expect(populated_blocks(block_node5).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node5[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node5, :positional_parameters).size).to eq(1)

        expect(parameter_node11[:kind]).to eq(:parameter)
        expect(parameter_node11[:line]).to eql(10)
        expect(parameter_node11[:fields].compact.size).to eq(1)
        expect(parameter_node11[:fields].fetch(:variable)).to eql(p_definition3.fetch(:id))
        expect(populated_blocks(parameter_node11)).to be_empty
        expect(block_node5[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node5, :body).size).to eq(1)

        expect(block_node5_scope[:kind]).to eq(:scope)
        expect(block_node5_scope[:line]).to eql(10)
        expect(block_node5_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node5_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node5_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node5_scope, :variables).size).to eq(2)

        expect(p_definition3[:kind]).to eq(:variable_definition)
        expect(p_definition3[:line]).to be_nil
        expect(p_definition3[:fields].compact.size).to eq(2)
        expect(p_definition3[:fields].fetch(:name)).to eq(:p)
        expect(p_definition3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(p_definition3)).to be_empty

        expect(return_value17[:kind]).to eq(:variable_definition)
        expect(return_value17[:line]).to be_nil
        expect(return_value17[:fields].compact.size).to eq(1)
        expect(return_value17[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value17)).to be_empty
        expect(block_node5_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node5_scope, :body).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(10)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(p_definition3.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_d[:kind]).to eq(:write)
        expect(write_d[:line]).to eql(11)
        expect(write_d[:fields].compact).to be_empty
        expect(populated_blocks(write_d).keys).to contain_exactly(:target, :value)
        expect(write_d[:blocks][:target][:reachable]).to be_nil
        expect(children(write_d, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(11)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(children(write_d, :value).size).to eq(1)

        expect(pair_call6[:kind]).to eq(:call)
        expect(pair_call6[:line]).to eql(11)
        expect(pair_call6[:fields].compact.size).to eq(6)
        expect(pair_call6[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call6[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call6[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call6[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call6[:fields].fetch(:callee)).to eql(pair_method5.fetch(:id))
        expect(pair_call6[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(pair_call6).keys).to contain_exactly(:block)
        expect(children(pair_call6, :block).size).to eq(1)

        expect(block_node6[:kind]).to eq(:block)
        expect(block_node6[:line]).to eql(11)
        expect(block_node6[:fields].compact.size).to eq(2)
        expect(block_node6[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node6[:fields].fetch(:return_variable)).to eql(return_value18.fetch(:id))
        expect(populated_blocks(block_node6).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node6[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node6, :positional_parameters).size).to eq(2)

        expect(parameter_node12[:kind]).to eq(:parameter)
        expect(parameter_node12[:line]).to eql(11)
        expect(parameter_node12[:fields].compact.size).to eq(1)
        expect(parameter_node12[:fields].fetch(:variable)).to eql(p_definition4.fetch(:id))
        expect(populated_blocks(parameter_node12)).to be_empty

        expect(parameter_node13[:kind]).to eq(:parameter)
        expect(parameter_node13[:line]).to eql(11)
        expect(parameter_node13[:fields].compact.size).to eq(1)
        expect(parameter_node13[:fields].fetch(:variable)).to eql(q_definition2.fetch(:id))
        expect(populated_blocks(parameter_node13).keys).to contain_exactly(:value)
        expect(parameter_node13[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node13, :value).size).to eq(1)

        expect(integer_node15[:kind]).to eq(:integer)
        expect(integer_node15[:line]).to eql(11)
        expect(integer_node15[:fields].compact.size).to eq(1)
        expect(integer_node15[:fields].fetch(:value)).to eql(9)
        expect(populated_blocks(integer_node15)).to be_empty
        expect(children(block_node6, :body).size).to eq(1)

        expect(block_node6_scope[:kind]).to eq(:scope)
        expect(block_node6_scope[:line]).to eql(11)
        expect(block_node6_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node6_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node6_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node6_scope, :variables).size).to eq(3)

        expect(p_definition4[:kind]).to eq(:variable_definition)
        expect(p_definition4[:line]).to be_nil
        expect(p_definition4[:fields].compact.size).to eq(2)
        expect(p_definition4[:fields].fetch(:name)).to eq(:p)
        expect(p_definition4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(p_definition4)).to be_empty

        expect(q_definition2[:kind]).to eq(:variable_definition)
        expect(q_definition2[:line]).to be_nil
        expect(q_definition2[:fields].compact.size).to eq(2)
        expect(q_definition2[:fields].fetch(:name)).to eq(:q)
        expect(q_definition2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(q_definition2)).to be_empty

        expect(return_value18[:kind]).to eq(:variable_definition)
        expect(return_value18[:line]).to be_nil
        expect(return_value18[:fields].compact.size).to eq(1)
        expect(return_value18[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value18)).to be_empty
        expect(block_node6_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node6_scope, :body).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(11)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(q_definition2.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node4)).to be_empty

        expect(write_e[:kind]).to eq(:write)
        expect(write_e[:line]).to eql(12)
        expect(write_e[:fields].compact).to be_empty
        expect(populated_blocks(write_e).keys).to contain_exactly(:target, :value)
        expect(write_e[:blocks][:target][:reachable]).to be_nil
        expect(children(write_e, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(12)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(e_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(children(write_e, :value).size).to eq(1)

        expect(pair_call4[:kind]).to eq(:call)
        expect(pair_call4[:line]).to eql(12)
        expect(pair_call4[:fields].compact.size).to eq(6)
        expect(pair_call4[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call4[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call4[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call4[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call4[:fields].fetch(:callee)).to eql(pair_method3.fetch(:id))
        expect(pair_call4[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(pair_call4).keys).to contain_exactly(:block)
        expect(children(pair_call4, :block).size).to eq(1)

        expect(block_node4[:kind]).to eq(:block)
        expect(block_node4[:line]).to eql(12)
        expect(block_node4[:fields].compact.size).to eq(2)
        expect(block_node4[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node4[:fields].fetch(:return_variable)).to eql(return_value19.fetch(:id))
        expect(populated_blocks(block_node4).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node4[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node4, :positional_parameters).size).to eq(1)

        expect(parameter_node14[:kind]).to eq(:parameter)
        expect(parameter_node14[:line]).to eql(12)
        expect(parameter_node14[:fields].compact.size).to eq(1)
        expect(parameter_node14[:fields].fetch(:variable)).to eql(p_definition5.fetch(:id))
        expect(populated_blocks(parameter_node14).keys).to contain_exactly(:value)
        expect(parameter_node14[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node14, :value).size).to eq(1)

        expect(integer_node16[:kind]).to eq(:integer)
        expect(integer_node16[:line]).to eql(12)
        expect(integer_node16[:fields].compact.size).to eq(1)
        expect(integer_node16[:fields].fetch(:value)).to eql(5)
        expect(populated_blocks(integer_node16)).to be_empty
        expect(children(block_node4, :body).size).to eq(1)

        expect(block_node4_scope[:kind]).to eq(:scope)
        expect(block_node4_scope[:line]).to eql(12)
        expect(block_node4_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node4_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node4_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node4_scope, :variables).size).to eq(2)

        expect(p_definition5[:kind]).to eq(:variable_definition)
        expect(p_definition5[:line]).to be_nil
        expect(p_definition5[:fields].compact.size).to eq(2)
        expect(p_definition5[:fields].fetch(:name)).to eq(:p)
        expect(p_definition5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(p_definition5)).to be_empty

        expect(return_value19[:kind]).to eq(:variable_definition)
        expect(return_value19[:line]).to be_nil
        expect(return_value19[:fields].compact.size).to eq(1)
        expect(return_value19[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value19)).to be_empty
        expect(block_node4_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node4_scope, :body).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(12)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(p_definition5.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node5)).to be_empty

        expect(write_f[:kind]).to eq(:write)
        expect(write_f[:line]).to eql(13)
        expect(write_f[:fields].compact).to be_empty
        expect(populated_blocks(write_f).keys).to contain_exactly(:target, :value)
        expect(write_f[:blocks][:target][:reachable]).to be_nil
        expect(children(write_f, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(13)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(f_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(children(write_f, :value).size).to eq(1)

        expect(pair_call[:kind]).to eq(:call)
        expect(pair_call[:line]).to eql(13)
        expect(pair_call[:fields].compact.size).to eq(6)
        expect(pair_call[:fields].fetch(:name)).to eq(:pair)
        expect(pair_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(pair_call[:fields].fetch(:forwarding)).to be(false)
        expect(pair_call[:fields].fetch(:attribute_write)).to be(false)
        expect(pair_call[:fields].fetch(:callee)).to eql(pair_method.fetch(:id))
        expect(pair_call[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(pair_call).keys).to contain_exactly(:block)
        expect(children(pair_call, :block).size).to eq(1)

        expect(block_node[:kind]).to eq(:block)
        expect(block_node[:line]).to eql(13)
        expect(block_node[:fields].compact.size).to eq(2)
        expect(block_node[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node[:fields].fetch(:return_variable)).to eql(return_value20.fetch(:id))
        expect(populated_blocks(block_node).keys).to contain_exactly(*block_node_block_names)
        expect(block_node[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node, :positional_parameters).size).to eq(1)

        expect(parameter_node15[:kind]).to eq(:parameter)
        expect(parameter_node15[:line]).to eql(13)
        expect(parameter_node15[:fields].compact.size).to eq(1)
        expect(parameter_node15[:fields].fetch(:variable)).to eql(p_definition6.fetch(:id))
        expect(populated_blocks(parameter_node15)).to be_empty
        expect(block_node[:blocks][:keyword_parameters][:reachable]).to be_nil
        expect(children(block_node, :keyword_parameters).size).to eq(1)

        expect(parameter_node16[:kind]).to eq(:parameter)
        expect(parameter_node16[:line]).to eql(13)
        expect(parameter_node16[:fields].compact.size).to eq(1)
        expect(parameter_node16[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(parameter_node16).keys).to contain_exactly(:value)
        expect(parameter_node16[:blocks][:value][:reachable]).to be_nil
        expect(children(parameter_node16, :value).size).to eq(1)

        expect(integer_node17[:kind]).to eq(:integer)
        expect(integer_node17[:line]).to eql(13)
        expect(integer_node17[:fields].compact.size).to eq(1)
        expect(integer_node17[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node17)).to be_empty
        expect(children(block_node, :body).size).to eq(1)

        expect(block_scope[:kind]).to eq(:scope)
        expect(block_scope[:line]).to eql(13)
        expect(block_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_scope).keys).to contain_exactly(:variables, :body)
        expect(block_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_scope, :variables).size).to eq(3)

        expect(p_definition6[:kind]).to eq(:variable_definition)
        expect(p_definition6[:line]).to be_nil
        expect(p_definition6[:fields].compact.size).to eq(2)
        expect(p_definition6[:fields].fetch(:name)).to eq(:p)
        expect(p_definition6[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(p_definition6)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition)).to be_empty

        expect(return_value20[:kind]).to eq(:variable_definition)
        expect(return_value20[:line]).to be_nil
        expect(return_value20[:fields].compact.size).to eq(1)
        expect(return_value20[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value20)).to be_empty
        expect(block_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_scope, :body).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(13)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(p_definition6.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node6)).to be_empty

        expect(write_g[:kind]).to eq(:write)
        expect(write_g[:line]).to eql(14)
        expect(write_g[:fields].compact).to be_empty
        expect(populated_blocks(write_g).keys).to contain_exactly(:target, :value)
        expect(write_g[:blocks][:target][:reachable]).to be_nil
        expect(children(write_g, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(14)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(g_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(children(write_g, :value).size).to eq(1)

        expect(maybe_call[:kind]).to eq(:call)
        expect(maybe_call[:line]).to eql(14)
        expect(maybe_call[:fields].compact.size).to eq(6)
        expect(maybe_call[:fields].fetch(:name)).to eq(:maybe)
        expect(maybe_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(maybe_call[:fields].fetch(:forwarding)).to be(false)
        expect(maybe_call[:fields].fetch(:attribute_write)).to be(false)
        expect(maybe_call[:fields].fetch(:callee)).to eql(maybe_method.fetch(:id))
        expect(maybe_call[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(maybe_call).keys).to contain_exactly(:block)
        expect(children(maybe_call, :block).size).to eq(1)

        expect(block_node7[:kind]).to eq(:block)
        expect(block_node7[:line]).to eql(14)
        expect(block_node7[:fields].compact.size).to eq(2)
        expect(block_node7[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node7[:fields].fetch(:return_variable)).to eql(return_value21.fetch(:id))
        expect(populated_blocks(block_node7).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node7[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node7, :positional_parameters).size).to eq(2)

        expect(parameter_node17[:kind]).to eq(:parameter)
        expect(parameter_node17[:line]).to eql(14)
        expect(parameter_node17[:fields].compact.size).to eq(1)
        expect(parameter_node17[:fields].fetch(:variable)).to eql(p_definition7.fetch(:id))
        expect(populated_blocks(parameter_node17)).to be_empty

        expect(parameter_node18[:kind]).to eq(:parameter)
        expect(parameter_node18[:line]).to eql(14)
        expect(parameter_node18[:fields].compact.size).to eq(1)
        expect(parameter_node18[:fields].fetch(:variable)).to eql(q_definition3.fetch(:id))
        expect(populated_blocks(parameter_node18)).to be_empty
        expect(block_node7[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node7, :body).size).to eq(1)

        expect(block_node7_scope[:kind]).to eq(:scope)
        expect(block_node7_scope[:line]).to eql(14)
        expect(block_node7_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node7_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node7_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node7_scope, :variables).size).to eq(3)

        expect(p_definition7[:kind]).to eq(:variable_definition)
        expect(p_definition7[:line]).to be_nil
        expect(p_definition7[:fields].compact.size).to eq(2)
        expect(p_definition7[:fields].fetch(:name)).to eq(:p)
        expect(p_definition7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(p_definition7)).to be_empty

        expect(q_definition3[:kind]).to eq(:variable_definition)
        expect(q_definition3[:line]).to be_nil
        expect(q_definition3[:fields].compact.size).to eq(2)
        expect(q_definition3[:fields].fetch(:name)).to eq(:q)
        expect(q_definition3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(q_definition3)).to be_empty

        expect(return_value21[:kind]).to eq(:variable_definition)
        expect(return_value21[:line]).to be_nil
        expect(return_value21[:fields].compact.size).to eq(1)
        expect(return_value21[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value21)).to be_empty
        expect(block_node7_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node7_scope, :body).size).to eq(1)

        expect(local_variable_read_node7[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node7[:line]).to eql(14)
        expect(local_variable_read_node7[:fields].compact.size).to eq(2)
        expect(local_variable_read_node7[:fields].fetch(:variable)).to eql(p_definition7.fetch(:id))
        expect(local_variable_read_node7[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node7)).to be_empty

        expect(write_h[:kind]).to eq(:write)
        expect(write_h[:line]).to eql(15)
        expect(write_h[:fields].compact).to be_empty
        expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
        expect(write_h[:blocks][:target][:reachable]).to be_nil
        expect(children(write_h, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(15)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(children(write_h, :value).size).to eq(1)

        expect(two_call[:kind]).to eq(:call)
        expect(two_call[:line]).to eql(15)
        expect(two_call[:fields].compact.size).to eq(6)
        expect(two_call[:fields].fetch(:name)).to eq(:two)
        expect(two_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(two_call[:fields].fetch(:forwarding)).to be(false)
        expect(two_call[:fields].fetch(:attribute_write)).to be(false)
        expect(two_call[:fields].fetch(:callee)).to eql(two_method.fetch(:id))
        expect(two_call[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(two_call).keys).to contain_exactly(:block)
        expect(children(two_call, :block).size).to eq(1)

        expect(block_node8[:kind]).to eq(:block)
        expect(block_node8[:line]).to eql(15)
        expect(block_node8[:fields].compact.size).to eq(2)
        expect(block_node8[:fields].fetch(:trailing_comma)).to be(false)
        expect(block_node8[:fields].fetch(:return_variable)).to eql(return_value22.fetch(:id))
        expect(populated_blocks(block_node8).keys).to contain_exactly(:positional_parameters, :body)
        expect(block_node8[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(block_node8, :positional_parameters).size).to eq(2)

        expect(parameter_node19[:kind]).to eq(:parameter)
        expect(parameter_node19[:line]).to eql(15)
        expect(parameter_node19[:fields].compact.size).to eq(1)
        expect(parameter_node19[:fields].fetch(:variable)).to eql(p_definition8.fetch(:id))
        expect(populated_blocks(parameter_node19)).to be_empty

        expect(parameter_node20[:kind]).to eq(:parameter)
        expect(parameter_node20[:line]).to eql(15)
        expect(parameter_node20[:fields].compact.size).to eq(1)
        expect(parameter_node20[:fields].fetch(:variable)).to eql(q_definition4.fetch(:id))
        expect(populated_blocks(parameter_node20)).to be_empty
        expect(block_node8[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node8, :body).size).to eq(1)

        expect(block_node8_scope[:kind]).to eq(:scope)
        expect(block_node8_scope[:line]).to eql(15)
        expect(block_node8_scope[:fields].compact).to be_empty
        expect(populated_blocks(block_node8_scope).keys).to contain_exactly(:variables, :body)
        expect(block_node8_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(block_node8_scope, :variables).size).to eq(3)

        expect(p_definition8[:kind]).to eq(:variable_definition)
        expect(p_definition8[:line]).to be_nil
        expect(p_definition8[:fields].compact.size).to eq(2)
        expect(p_definition8[:fields].fetch(:name)).to eq(:p)
        expect(p_definition8[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(p_definition8)).to be_empty

        expect(q_definition4[:kind]).to eq(:variable_definition)
        expect(q_definition4[:line]).to be_nil
        expect(q_definition4[:fields].compact.size).to eq(2)
        expect(q_definition4[:fields].fetch(:name)).to eq(:q)
        expect(q_definition4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(q_definition4)).to be_empty

        expect(return_value22[:kind]).to eq(:variable_definition)
        expect(return_value22[:line]).to be_nil
        expect(return_value22[:fields].compact.size).to eq(1)
        expect(return_value22[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(return_value22)).to be_empty
        expect(block_node8_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(block_node8_scope, :body).size).to eq(1)

        expect(local_variable_read_node8[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node8[:line]).to eql(15)
        expect(local_variable_read_node8[:fields].compact.size).to eq(2)
        expect(local_variable_read_node8[:fields].fetch(:variable)).to eql(p_definition8.fetch(:id))
        expect(local_variable_read_node8[:fields].fetch(:type)).to eq(:"Array[Int32]")
        expect(populated_blocks(local_variable_read_node8)).to be_empty
      end
    end
  end
end
