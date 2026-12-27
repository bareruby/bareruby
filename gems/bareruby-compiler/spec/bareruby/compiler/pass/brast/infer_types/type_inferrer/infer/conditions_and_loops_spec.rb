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

    context "with if expressions whose branches give nil, two integer widths, and a boolean and nil" do
      let(:source) { <<~RUBY }
        t = true
        a = if t then 1 end
        b = (t ? 1 : 2_147_483_648)
        c = (t ? true : nil)
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:b_definition) { variable_definitions.fetch(3) }
      let(:c_definition) { variable_definitions.fetch(4) }
      let(:write_t) { statements.fetch(0) }
      let(:write_a) { statements.fetch(1) }
      let(:write_b) { statements.fetch(2) }
      let(:write_c) { statements.fetch(3) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:if_node) { children(write_a, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node) { children(if_node, :statements).fetch(0) }
      let(:local_variable_target_node3) { children(write_b, :target).fetch(0) }
      let(:if_node2) { children(write_b, :value).fetch(0) }
      let(:local_variable_read_node2) { children(if_node2, :predicate).fetch(0) }
      let(:integer_node2) { children(if_node2, :statements).fetch(0) }
      let(:integer_node3) { children(if_node2, :subsequent).fetch(0) }
      let(:local_variable_target_node4) { children(write_c, :target).fetch(0) }
      let(:if_node3) { children(write_c, :value).fetch(0) }
      let(:local_variable_read_node3) { children(if_node3, :predicate).fetch(0) }
      let(:true_kind_node2) { children(if_node3, :statements).fetch(0) }
      let(:nil_node) { children(if_node3, :subsequent).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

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
        expect(b_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool?)
        expect(populated_blocks(c_definition)).to be_empty
        expect(statements.size).to eq(4)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(2)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(2)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(0)

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(3)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(if_node2[:kind]).to eq(:if)
        expect(if_node2[:line]).to eql(3)
        expect(if_node2[:fields].compact.size).to eq(1)
        expect(if_node2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(if_node2).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node2, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(if_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node2, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(3)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(if_node2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node2, :subsequent).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2_147_483_648)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(4)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(if_node3[:kind]).to eq(:if)
        expect(if_node3[:line]).to eql(4)
        expect(if_node3[:fields].compact.size).to eq(1)
        expect(if_node3[:fields].fetch(:type)).to eq(:Bool?)
        expect(populated_blocks(if_node3).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node3[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node3, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(4)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(if_node3[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node3, :statements).size).to eq(1)

        expect(true_kind_node2[:kind]).to eq(true_kind)
        expect(true_kind_node2[:line]).to eql(4)
        expect(true_kind_node2[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node2)).to be_empty
        expect(if_node3[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node3, :subsequent).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(4)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
      end
    end

    context "with methods whose if has a branch that returns" do
      let(:source) { <<~RUBY }
        #{prelude}def f(c)
          x = if c then return 1.5 else 2.5 end
          x
        end
        def g(c)
          if c then y = 1 else return 2 end
          y
        end
        f(true)
        g(true)
      RUBY

      let(:f_method) { statements.fetch(2) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:return_value) { children(f_method_scope, :variables).fetch(3) }
      let(:c_definition) { children(f_method_scope, :variables).fetch(1) }
      let(:x_definition) { children(f_method_scope, :variables).fetch(2) }
      let(:g_method) { statements.fetch(3) }
      let(:g_method_scope) { children(g_method, :body).fetch(0) }
      let(:return_value2) { children(g_method_scope, :variables).fetch(3) }
      let(:c_definition2) { children(g_method_scope, :variables).fetch(1) }
      let(:y_definition) { children(g_method_scope, :variables).fetch(2) }
      let(:write_x) { children(f_method_scope, :body).fetch(0) }
      let(:read_node) { children(f_method_scope, :body).fetch(1) }
      let(:conditional) { children(g_method_scope, :body).fetch(0) }
      let(:read_node2) { children(g_method_scope, :body).fetch(1) }
      let(:f_call) { statements.fetch(4) }
      let(:g_call) { statements.fetch(5) }
      let(:parameter_node) { children(f_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(f_method_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:if_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:return_node) { children(if_node, :statements).fetch(0) }
      let(:float_node) { children(return_node, :value).fetch(0) }
      let(:float_node2) { children(if_node, :subsequent).fetch(0) }
      let(:parameter_node2) { children(g_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(g_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node2) { children(conditional, :predicate).fetch(0) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:return_node2) { children(conditional, :subsequent).fetch(0) }
      let(:integer_node2) { children(return_node2, :value).fetch(0) }
      let(:argument_node) { children(f_call, :arguments).fetch(0) }
      let(:true_kind_node) { children(argument_node, :value).fetch(0) }
      let(:argument_node2) { children(g_call, :arguments).fetch(0) }
      let(:true_kind_node2) { children(argument_node2, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(4)

        expect(f_method[:kind]).to eq(:method_definition)
        expect(f_method[:line]).to eql(5)
        expect(f_method[:fields].compact.size).to eq(4)
        expect(f_method[:fields].fetch(:name)).to eq(:f)
        expect(f_method[:fields].fetch(:kind)).to eq(:def)
        expect(f_method[:fields].fetch(:forwarding)).to be(false)
        expect(f_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(f_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(f_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(f_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(f_method, :body).size).to eq(1)

        expect(f_method_scope[:kind]).to eq(:scope)
        expect(f_method_scope[:line]).to eql(5)
        expect(f_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(f_method_scope).keys).to contain_exactly(:variables, :body)
        expect(f_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(f_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(x_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(f_method_scope, :body).size).to eq(2)

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(6)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(6)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(6)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(6)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(f_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(6)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(float_node2[:kind]).to eq(:float)
        expect(float_node2[:line]).to eql(6)
        expect(float_node2[:fields].compact.size).to eq(1)
        expect(float_node2[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node2)).to be_empty

        expect(read_node[:kind]).to eq(:local_variable_read)
        expect(read_node[:line]).to eql(7)
        expect(read_node[:fields].compact.size).to eq(2)
        expect(read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(read_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(read_node)).to be_empty

        expect(g_method[:kind]).to eq(:method_definition)
        expect(g_method[:line]).to eql(9)
        expect(g_method[:fields].compact.size).to eq(4)
        expect(g_method[:fields].fetch(:name)).to eq(:g)
        expect(g_method[:fields].fetch(:kind)).to eq(:def)
        expect(g_method[:fields].fetch(:forwarding)).to be(false)
        expect(g_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(g_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(g_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(g_method, :positional_parameters).size).to eq(1)

        expect(parameter_node2[:kind]).to eq(:parameter)
        expect(parameter_node2[:line]).to eql(9)
        expect(parameter_node2[:fields].compact.size).to eq(1)
        expect(parameter_node2[:fields].fetch(:variable)).to eql(c_definition2.fetch(:id))
        expect(populated_blocks(parameter_node2)).to be_empty
        expect(children(g_method, :body).size).to eq(1)

        expect(g_method_scope[:kind]).to eq(:scope)
        expect(g_method_scope[:line]).to eql(9)
        expect(g_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(g_method_scope).keys).to contain_exactly(:variables, :body)
        expect(g_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(g_method_scope, :variables).size).to eq(4)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(c_definition2[:kind]).to eq(:variable_definition)
        expect(c_definition2[:line]).to be_nil
        expect(c_definition2[:fields].compact.size).to eq(2)
        expect(c_definition2[:fields].fetch(:name)).to eq(:c)
        expect(c_definition2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(c_definition2)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(y_definition)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(children(g_method_scope, :body).size).to eq(2)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(10)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(10)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(c_definition2.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(10)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(10)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(10)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(return_node2[:kind]).to eq(:return)
        expect(return_node2[:line]).to eql(10)
        expect(return_node2[:fields].compact.size).to eq(1)
        expect(return_node2[:fields].fetch(:target)).to eql(g_method.fetch(:id))
        expect(populated_blocks(return_node2).keys).to contain_exactly(:value)
        expect(return_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(10)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(read_node2[:kind]).to eq(:local_variable_read)
        expect(read_node2[:line]).to eql(11)
        expect(read_node2[:fields].compact.size).to eq(2)
        expect(read_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(read_node2)).to be_empty

        expect(f_call[:kind]).to eq(:call)
        expect(f_call[:line]).to eql(13)
        expect(f_call[:fields].compact.size).to eq(6)
        expect(f_call[:fields].fetch(:name)).to eq(:f)
        expect(f_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(f_call[:fields].fetch(:forwarding)).to be(false)
        expect(f_call[:fields].fetch(:attribute_write)).to be(false)
        expect(f_call[:fields].fetch(:callee)).to eql(f_method.fetch(:id))
        expect(f_call[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(f_call).keys).to contain_exactly(:arguments)
        expect(f_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(f_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(13)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(13)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(g_call[:kind]).to eq(:call)
        expect(g_call[:line]).to eql(14)
        expect(g_call[:fields].compact.size).to eq(6)
        expect(g_call[:fields].fetch(:name)).to eq(:g)
        expect(g_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(g_call[:fields].fetch(:forwarding)).to be(false)
        expect(g_call[:fields].fetch(:attribute_write)).to be(false)
        expect(g_call[:fields].fetch(:callee)).to eql(g_method.fetch(:id))
        expect(g_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(g_call).keys).to contain_exactly(:arguments)
        expect(g_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(g_call, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(14)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(c_definition2.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(true_kind_node2[:kind]).to eq(true_kind)
        expect(true_kind_node2[:line]).to eql(14)
        expect(true_kind_node2[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node2)).to be_empty
      end
    end

    context "with && and || whose left sides are never falsy, always nil, a boolean, and an assignment on the right" do
      let(:source) { <<~RUBY }
        t = true
        a = (1 && 2.5)
        b = (nil || 1)
        c = (t && nil)
        1 && (x = 1)
        y = x
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:a_definition) { variable_definitions.fetch(2) }
      let(:b_definition) { variable_definitions.fetch(3) }
      let(:c_definition) { variable_definitions.fetch(4) }
      let(:x_definition) { variable_definitions.fetch(5) }
      let(:y_definition) { variable_definitions.fetch(6) }
      let(:write_t) { statements.fetch(0) }
      let(:write_a) { statements.fetch(1) }
      let(:write_b) { statements.fetch(2) }
      let(:write_c) { statements.fetch(3) }
      let(:and_node) { statements.fetch(4) }
      let(:write_y) { statements.fetch(5) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_a, :target).fetch(0) }
      let(:and_node2) { children(write_a, :value).fetch(0) }
      let(:integer_node) { children(and_node2, :left).fetch(0) }
      let(:float_node) { children(and_node2, :right).fetch(0) }
      let(:local_variable_target_node3) { children(write_b, :target).fetch(0) }
      let(:or_node) { children(write_b, :value).fetch(0) }
      let(:nil_node) { children(or_node, :left).fetch(0) }
      let(:integer_node2) { children(or_node, :right).fetch(0) }
      let(:local_variable_target_node4) { children(write_c, :target).fetch(0) }
      let(:and_node3) { children(write_c, :value).fetch(0) }
      let(:local_variable_read_node) { children(and_node3, :left).fetch(0) }
      let(:nil_node2) { children(and_node3, :right).fetch(0) }
      let(:integer_node3) { children(and_node, :left).fetch(0) }
      let(:write_node) { children(and_node, :right).fetch(0) }
      let(:local_variable_target_node5) { children(write_node, :target).fetch(0) }
      let(:integer_node4) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_y, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_y, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(7)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Bool?)
        expect(populated_blocks(c_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(y_definition)).to be_empty
        expect(statements.size).to eq(6)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(2)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(and_node2[:kind]).to eq(:and)
        expect(and_node2[:line]).to eql(2)
        expect(and_node2[:fields].compact.size).to eq(1)
        expect(and_node2[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(and_node2).keys).to contain_exactly(:left, :right)
        expect(and_node2[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node2, :left).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(and_node2[:blocks][:right][:reachable]).to be(true)
        expect(children(and_node2, :right).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(2)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_b[:kind]).to eq(:write)
        expect(write_b[:line]).to eql(3)
        expect(write_b[:fields].compact).to be_empty
        expect(populated_blocks(write_b).keys).to contain_exactly(:target, :value)
        expect(write_b[:blocks][:target][:reachable]).to be_nil
        expect(children(write_b, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(or_node[:kind]).to eq(:or)
        expect(or_node[:line]).to eql(3)
        expect(or_node[:fields].compact.size).to eq(1)
        expect(or_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_node).keys).to contain_exactly(:left, :right)
        expect(or_node[:blocks][:left][:reachable]).to be_nil
        expect(children(or_node, :left).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(3)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty
        expect(or_node[:blocks][:right][:reachable]).to be(true)
        expect(children(or_node, :right).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(3)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_c[:kind]).to eq(:write)
        expect(write_c[:line]).to eql(4)
        expect(write_c[:fields].compact).to be_empty
        expect(populated_blocks(write_c).keys).to contain_exactly(:target, :value)
        expect(write_c[:blocks][:target][:reachable]).to be_nil
        expect(children(write_c, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_c[:blocks][:value][:reachable]).to be_nil
        expect(children(write_c, :value).size).to eq(1)

        expect(and_node3[:kind]).to eq(:and)
        expect(and_node3[:line]).to eql(4)
        expect(and_node3[:fields].compact.size).to eq(1)
        expect(and_node3[:fields].fetch(:type)).to eq(:Bool?)
        expect(populated_blocks(and_node3).keys).to contain_exactly(:left, :right)
        expect(and_node3[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node3, :left).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(4)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(and_node3[:blocks][:right][:reachable]).to be(true)
        expect(children(and_node3, :right).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(4)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(5)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(5)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be(true)
        expect(children(and_node, :right).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(5)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(5)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(5)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(6)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(6)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(6)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
      end
    end

    context "with a case that matches its value with === and a case without a value" do
      let(:source) { <<~RUBY }
        class Integer
          def ===(other) = true
        end
        r = case 1 when 2, 3 then 1.5 end
        t = true
        s = case when t then 1 else 2_147_483_648 end
      RUBY

      let(:integer_class) { statements.fetch(0) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:t_definition) { variable_definitions.fetch(2) }
      let(:s_definition) { variable_definitions.fetch(3) }
      let(:write_r) { statements.fetch(1) }
      let(:case_node) { children(write_r, :value).fetch(0) }
      let(:when_node) { children(case_node, :conditions).fetch(0) }
      let(:operator_call) { children(when_node, :conditions).fetch(0) }
      let(:operator_call2) { children(when_node, :conditions).fetch(1) }
      let(:write_t) { statements.fetch(2) }
      let(:write_s) { statements.fetch(3) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:true_kind_node) { children(operator_method_scope, :body).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:integer_node) { children(case_node, :predicate).fetch(0) }
      let(:float_node) { children(when_node, :statements).fetch(0) }
      let(:integer_node2) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node) { children(operator_call, :arguments).fetch(0) }
      let(:case_subject_node) { children(argument_node, :value).fetch(0) }
      let(:integer_node3) { children(operator_call2, :receiver).fetch(0) }
      let(:argument_node2) { children(operator_call2, :arguments).fetch(0) }
      let(:case_subject_node2) { children(argument_node2, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_t, :target).fetch(0) }
      let(:true_kind_node2) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_s, :target).fetch(0) }
      let(:case_node2) { children(write_s, :value).fetch(0) }
      let(:when_node2) { children(case_node2, :conditions).fetch(0) }
      let(:local_variable_read_node) { children(when_node2, :conditions).fetch(0) }
      let(:integer_node4) { children(when_node2, :statements).fetch(0) }
      let(:integer_node5) { children(case_node2, :else_clause).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(r_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.size).to eq(4)

        expect(integer_class[:kind]).to eq(:class)
        expect(integer_class[:line]).to eql(1)
        expect(integer_class[:fields].compact.size).to eq(1)
        expect(integer_class[:fields].fetch(:ancestors)).to eq(%i[Integer Object])
        expect(populated_blocks(integer_class).keys).to contain_exactly(:constant_path, :body)
        expect(integer_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(integer_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(1)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Integer)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(integer_class, :body).size).to eq(1)

        expect(integer_class_scope[:kind]).to eq(:scope)
        expect(integer_class_scope[:line]).to eql(1)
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
        expect(children(integer_class_scope, :body).size).to eq(1)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(2)
        expect(operator_method[:fields].compact.size).to eq(4)
        expect(operator_method[:fields].fetch(:name)).to eq(:===)
        expect(operator_method[:fields].fetch(:kind)).to eq(:def)
        expect(operator_method[:fields].fetch(:forwarding)).to be(false)
        expect(operator_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(operator_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(operator_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(operator_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(2)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(operator_method[:blocks][:body][:reachable]).to be_nil
        expect(children(operator_method, :body).size).to eq(1)

        expect(operator_method_scope[:kind]).to eq(:scope)
        expect(operator_method_scope[:line]).to eql(2)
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
        expect(true_kind_node[:line]).to eql(2)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(4)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(4)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(case_node[:kind]).to eq(:case)
        expect(case_node[:line]).to eql(4)
        expect(case_node[:fields].compact.size).to eq(1)
        expect(case_node[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(case_node).keys).to contain_exactly(:predicate, :conditions)
        expect(case_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(case_node, :predicate).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(4)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(children(case_node, :conditions).size).to eq(1)

        expect(when_node[:kind]).to eq(:when)
        expect(when_node[:line]).to eql(4)
        expect(when_node[:fields].compact).to be_empty
        expect(populated_blocks(when_node).keys).to contain_exactly(:statements, :conditions)
        expect(when_node[:blocks][:statements][:reachable]).to be_nil
        expect(children(when_node, :statements).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(4)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty
        expect(children(when_node, :conditions).size).to eq(2)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(4)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:===)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(4)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(case_subject_node[:kind]).to eq(:case_subject)
        expect(case_subject_node[:line]).to eql(4)
        expect(case_subject_node[:fields].compact).to be_empty
        expect(populated_blocks(case_subject_node)).to be_empty

        expect(operator_call2[:kind]).to eq(:call)
        expect(operator_call2[:line]).to eql(4)
        expect(operator_call2[:fields].compact.size).to eq(6)
        expect(operator_call2[:fields].fetch(:name)).to eq(:===)
        expect(operator_call2[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call2[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call2[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call2[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(operator_call2).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call2, :receiver).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(4)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(operator_call2[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call2, :arguments).size).to eq(1)

        expect(argument_node2[:kind]).to eq(:argument)
        expect(argument_node2[:line]).to eql(4)
        expect(argument_node2[:fields].compact.size).to eq(1)
        expect(argument_node2[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node2).keys).to contain_exactly(:value)
        expect(argument_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node2, :value).size).to eq(1)

        expect(case_subject_node2[:kind]).to eq(:case_subject)
        expect(case_subject_node2[:line]).to eql(4)
        expect(case_subject_node2[:fields].compact).to be_empty
        expect(populated_blocks(case_subject_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(5)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(5)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node2[:kind]).to eq(true_kind)
        expect(true_kind_node2[:line]).to eql(5)
        expect(true_kind_node2[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node2)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(6)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(6)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_s[:blocks][:value][:reachable]).to be_nil
        expect(children(write_s, :value).size).to eq(1)

        expect(case_node2[:kind]).to eq(:case)
        expect(case_node2[:line]).to eql(6)
        expect(case_node2[:fields].compact.size).to eq(1)
        expect(case_node2[:fields].fetch(:type)).to eq(:Int64)
        expect(populated_blocks(case_node2).keys).to contain_exactly(:conditions, :else_clause)
        expect(case_node2[:blocks][:conditions][:reachable]).to be_nil
        expect(children(case_node2, :conditions).size).to eq(1)

        expect(when_node2[:kind]).to eq(:when)
        expect(when_node2[:line]).to eql(6)
        expect(when_node2[:fields].compact).to be_empty
        expect(populated_blocks(when_node2).keys).to contain_exactly(:conditions, :statements)
        expect(when_node2[:blocks][:conditions][:reachable]).to be_nil
        expect(children(when_node2, :conditions).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(when_node2[:blocks][:statements][:reachable]).to be_nil
        expect(children(when_node2, :statements).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(6)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty
        expect(case_node2[:blocks][:else_clause][:reachable]).to be_nil
        expect(children(case_node2, :else_clause).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(6)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(2_147_483_648)
        expect(populated_blocks(integer_node5)).to be_empty
      end
    end

    context "with loops that end with break and a value, that skip with next, and that assign in their body" do
      let(:source) { <<~RUBY }
        t = true
        r = while t do break 1.5 end
        u = until t do next end
        while t do x = 1 end
        y = x
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:r_definition) { variable_definitions.fetch(2) }
      let(:write_r) { statements.fetch(1) }
      let(:while_node) { children(write_r, :value).fetch(0) }
      let(:u_definition) { variable_definitions.fetch(3) }
      let(:write_u) { statements.fetch(2) }
      let(:until_node) { children(write_u, :value).fetch(0) }
      let(:x_definition) { variable_definitions.fetch(4) }
      let(:y_definition) { variable_definitions.fetch(5) }
      let(:write_t) { statements.fetch(0) }
      let(:while_node2) { statements.fetch(3) }
      let(:write_y) { statements.fetch(4) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_r, :target).fetch(0) }
      let(:local_variable_read_node) { children(while_node, :predicate).fetch(0) }
      let(:break_node) { children(while_node, :statements).fetch(0) }
      let(:float_node) { children(break_node, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_u, :target).fetch(0) }
      let(:local_variable_read_node2) { children(until_node, :predicate).fetch(0) }
      let(:next_node) { children(until_node, :statements).fetch(0) }
      let(:local_variable_read_node3) { children(while_node2, :predicate).fetch(0) }
      let(:write_node) { children(while_node2, :statements).fetch(0) }
      let(:local_variable_target_node4) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_y, :target).fetch(0) }
      let(:local_variable_read_node4) { children(write_y, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(6)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(r_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(u_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(y_definition)).to be_empty
        expect(statements.size).to eq(5)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(2)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(2)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(2)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node).keys).to contain_exactly(:value)
        expect(break_node[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(2)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(3)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_u[:blocks][:value][:reachable]).to be_nil
        expect(children(write_u, :value).size).to eq(1)

        expect(until_node[:kind]).to eq(:until)
        expect(until_node[:line]).to eql(3)
        expect(until_node[:fields].compact.size).to eq(2)
        expect(until_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(until_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(until_node).keys).to contain_exactly(:predicate, :statements)
        expect(until_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(until_node, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(until_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(until_node, :statements).size).to eq(1)

        expect(next_node[:kind]).to eq(:next)
        expect(next_node[:line]).to eql(3)
        expect(next_node[:fields].compact.size).to eq(1)
        expect(next_node[:fields].fetch(:target)).to eql(until_node.fetch(:id))
        expect(populated_blocks(next_node)).to be_empty

        expect(while_node2[:kind]).to eq(:while)
        expect(while_node2[:line]).to eql(4)
        expect(while_node2[:fields].compact.size).to eq(2)
        expect(while_node2[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node2[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node2).keys).to contain_exactly(:predicate, :statements)
        expect(while_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node2, :predicate).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(4)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node3)).to be_empty
        expect(while_node2[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node2, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(4)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(4)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(5)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(5)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(5)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
      end
    end

    context "with a method that returns nil after an if whose branches both return an integer" do
      let(:source) { <<~RUBY }
        #{prelude}def k(v)
          if v then return 1 else return 2 end
          return nil
        end
        s = k(3)
      RUBY

      let(:k_method) { statements.fetch(2) }
      let(:k_method_scope) { children(k_method, :body).fetch(0) }
      let(:return_value) { children(k_method_scope, :variables).fetch(2) }
      let(:v_definition) { children(k_method_scope, :variables).fetch(1) }
      let(:s_definition) { variable_definitions.fetch(1) }
      let(:conditional) { children(k_method_scope, :body).fetch(0) }
      let(:return_node) { children(k_method_scope, :body).fetch(1) }
      let(:write_s) { statements.fetch(3) }
      let(:parameter_node) { children(k_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(k_method_scope, :variables).fetch(0) }
      let(:local_variable_read_node) { children(conditional, :predicate).fetch(0) }
      let(:return_node2) { children(conditional, :statements).fetch(0) }
      let(:integer_node) { children(return_node2, :value).fetch(0) }
      let(:return_node3) { children(conditional, :subsequent).fetch(0) }
      let(:integer_node2) { children(return_node3, :value).fetch(0) }
      let(:nil_node) { children(return_node, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_s, :target).fetch(0) }
      let(:call_node) { children(write_s, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:integer_node3) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(s_definition[:kind]).to eq(:variable_definition)
        expect(s_definition[:line]).to be_nil
        expect(s_definition[:fields].compact.size).to eq(2)
        expect(s_definition[:fields].fetch(:name)).to eq(:s)
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(k_method[:kind]).to eq(:method_definition)
        expect(k_method[:line]).to eql(5)
        expect(k_method[:fields].compact.size).to eq(4)
        expect(k_method[:fields].fetch(:name)).to eq(:k)
        expect(k_method[:fields].fetch(:kind)).to eq(:def)
        expect(k_method[:fields].fetch(:forwarding)).to be(false)
        expect(k_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(k_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(k_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(k_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(k_method, :body).size).to eq(1)

        expect(k_method_scope[:kind]).to eq(:scope)
        expect(k_method_scope[:line]).to eql(5)
        expect(k_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_method_scope).keys).to contain_exactly(:variables, :body)
        expect(k_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(k_method_scope, :body).size).to eq(2)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(6)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(return_node2[:kind]).to eq(:return)
        expect(return_node2[:line]).to eql(6)
        expect(return_node2[:fields].compact.size).to eq(1)
        expect(return_node2[:fields].fetch(:target)).to eql(k_method.fetch(:id))
        expect(populated_blocks(return_node2).keys).to contain_exactly(:value)
        expect(return_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(false)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(return_node3[:kind]).to eq(:return)
        expect(return_node3[:line]).to eql(6)
        expect(return_node3[:fields].compact.size).to eq(1)
        expect(return_node3[:fields].fetch(:target)).to eql(k_method.fetch(:id))
        expect(populated_blocks(return_node3).keys).to contain_exactly(:value)
        expect(return_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node3, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(7)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(k_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(7)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(9)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(9)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(9)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:k)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(k_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(9)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(9)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node3)).to be_empty
      end
    end

    context "with a method whose body ends with an if whose branches both return an integer" do
      let(:source) { <<~RUBY }
        #{prelude}def m(t)
          if t then return 1 else return 2 end
        end
        r = m(true)
      RUBY

      let(:m_method) { statements.fetch(2) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value) { children(m_method_scope, :variables).fetch(2) }
      let(:t_definition) { children(m_method_scope, :variables).fetch(1) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(3) }
      let(:parameter_node) { children(m_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node) { children(m_method_scope, :variables).fetch(0) }
      let(:if_node) { children(m_method_scope, :body).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:return_node) { children(if_node, :statements).fetch(0) }
      let(:integer_node) { children(return_node, :value).fetch(0) }
      let(:return_node2) { children(if_node, :subsequent).fetch(0) }
      let(:integer_node2) { children(return_node2, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:call_node) { children(write_r, :value).fetch(0) }
      let(:argument_node) { children(call_node, :arguments).fetch(0) }
      let(:true_kind_node) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(2)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(5)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:positional_parameters, :body)
        expect(m_method[:blocks][:positional_parameters][:reachable]).to be_nil
        expect(children(m_method, :positional_parameters).size).to eq(1)

        expect(parameter_node[:kind]).to eq(:parameter)
        expect(parameter_node[:line]).to eql(5)
        expect(parameter_node[:fields].compact.size).to eq(1)
        expect(parameter_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(parameter_node)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(5)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(t_definition[:kind]).to eq(:variable_definition)
        expect(t_definition[:line]).to be_nil
        expect(t_definition[:fields].compact.size).to eq(2)
        expect(t_definition[:fields].fetch(:name)).to eq(:t)
        expect(t_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(t_definition)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(6)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:never)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(6)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(return_node[:kind]).to eq(:return)
        expect(return_node[:line]).to eql(6)
        expect(return_node[:fields].compact.size).to eq(1)
        expect(return_node[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node).keys).to contain_exactly(:value)
        expect(return_node[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(6)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(return_node2[:kind]).to eq(:return)
        expect(return_node2[:line]).to eql(6)
        expect(return_node2[:fields].compact.size).to eq(1)
        expect(return_node2[:fields].fetch(:target)).to eql(m_method.fetch(:id))
        expect(populated_blocks(return_node2).keys).to contain_exactly(:value)
        expect(return_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(return_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(6)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(8)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(8)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:m)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:arguments)
        expect(call_node[:blocks][:arguments][:reachable]).to be_nil
        expect(children(call_node, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(8)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(8)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
      end
    end

    context "with ifs and a while whose conditions are an integer and nil" do
      let(:source) { <<~RUBY }
        x = 1
        y = if x then 1 end
        if x then u = 1 end
        v = u
        z = nil
        w = if z then nil else 3 end
        p = nil
        while x
          p = 1
          break
        end
        q = p
      RUBY

      let(:x_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:u_definition) { variable_definitions.fetch(3) }
      let(:v_definition) { variable_definitions.fetch(4) }
      let(:z_definition) { variable_definitions.fetch(5) }
      let(:w_definition) { variable_definitions.fetch(6) }
      let(:p_definition) { variable_definitions.fetch(7) }
      let(:while_node) { statements.fetch(7) }
      let(:q_definition) { variable_definitions.fetch(8) }
      let(:write_x) { statements.fetch(0) }
      let(:write_y) { statements.fetch(1) }
      let(:conditional) { statements.fetch(2) }
      let(:write_v) { statements.fetch(3) }
      let(:write_z) { statements.fetch(4) }
      let(:write_w) { statements.fetch(5) }
      let(:write_p) { statements.fetch(6) }
      let(:write_q) { statements.fetch(8) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:integer_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:if_node) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node) { children(if_node, :predicate).fetch(0) }
      let(:integer_node2) { children(if_node, :statements).fetch(0) }
      let(:local_variable_read_node2) { children(conditional, :predicate).fetch(0) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node3) { children(write_node, :target).fetch(0) }
      let(:integer_node3) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_v, :target).fetch(0) }
      let(:local_variable_read_node3) { children(write_v, :value).fetch(0) }
      let(:local_variable_target_node5) { children(write_z, :target).fetch(0) }
      let(:nil_node) { children(write_z, :value).fetch(0) }
      let(:local_variable_target_node6) { children(write_w, :target).fetch(0) }
      let(:if_node2) { children(write_w, :value).fetch(0) }
      let(:local_variable_read_node4) { children(if_node2, :predicate).fetch(0) }
      let(:nil_node2) { children(if_node2, :statements).fetch(0) }
      let(:integer_node4) { children(if_node2, :subsequent).fetch(0) }
      let(:local_variable_target_node7) { children(write_p, :target).fetch(0) }
      let(:nil_node3) { children(write_p, :value).fetch(0) }
      let(:local_variable_read_node5) { children(while_node, :predicate).fetch(0) }
      let(:write_node2) { children(while_node, :statements).fetch(0) }
      let(:local_variable_target_node8) { children(write_node2, :target).fetch(0) }
      let(:integer_node5) { children(write_node2, :value).fetch(0) }
      let(:break_node) { children(while_node, :statements).fetch(1) }
      let(:local_variable_target_node9) { children(write_q, :target).fetch(0) }
      let(:local_variable_read_node6) { children(write_q, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(9)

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
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(y_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(u_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(v_definition)).to be_empty

        expect(z_definition[:kind]).to eq(:variable_definition)
        expect(z_definition[:line]).to be_nil
        expect(z_definition[:fields].compact.size).to eq(2)
        expect(z_definition[:fields].fetch(:name)).to eq(:z)
        expect(z_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(z_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(w_definition)).to be_empty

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
        expect(statements.size).to eq(9)

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(1)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(2)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(2)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(2)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(false)
        expect(children(if_node, :subsequent).size).to eq(0)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(3)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(true)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(3)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(false)
        expect(children(conditional, :subsequent).size).to eq(0)

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(4)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_v[:blocks][:value][:reachable]).to be_nil
        expect(children(write_v, :value).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(4)
        expect(local_variable_read_node3[:fields].compact.size).to eq(2)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(local_variable_read_node3[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node3)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(5)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(5)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(5)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(6)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node6[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node6[:line]).to eql(6)
        expect(local_variable_target_node6[:fields].compact.size).to eq(1)
        expect(local_variable_target_node6[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node6)).to be_empty
        expect(write_w[:blocks][:value][:reachable]).to be_nil
        expect(children(write_w, :value).size).to eq(1)

        expect(if_node2[:kind]).to eq(:if)
        expect(if_node2[:line]).to eql(6)
        expect(if_node2[:fields].compact.size).to eq(1)
        expect(if_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(if_node2).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node2[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node2, :predicate).size).to eq(1)

        expect(local_variable_read_node4[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node4[:line]).to eql(6)
        expect(local_variable_read_node4[:fields].compact.size).to eq(2)
        expect(local_variable_read_node4[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(local_variable_read_node4[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node4)).to be_empty
        expect(if_node2[:blocks][:statements][:reachable]).to be(false)
        expect(children(if_node2, :statements).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(6)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(if_node2[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(if_node2, :subsequent).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(6)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(write_p[:kind]).to eq(:write)
        expect(write_p[:line]).to eql(7)
        expect(write_p[:fields].compact).to be_empty
        expect(populated_blocks(write_p).keys).to contain_exactly(:target, :value)
        expect(write_p[:blocks][:target][:reachable]).to be_nil
        expect(children(write_p, :target).size).to eq(1)

        expect(local_variable_target_node7[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node7[:line]).to eql(7)
        expect(local_variable_target_node7[:fields].compact.size).to eq(1)
        expect(local_variable_target_node7[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node7)).to be_empty
        expect(write_p[:blocks][:value][:reachable]).to be_nil
        expect(children(write_p, :value).size).to eq(1)

        expect(nil_node3[:kind]).to eq(:nil)
        expect(nil_node3[:line]).to eql(7)
        expect(nil_node3[:fields].compact).to be_empty
        expect(populated_blocks(nil_node3)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(8)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(local_variable_read_node5[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node5[:line]).to eql(8)
        expect(local_variable_read_node5[:fields].compact.size).to eq(2)
        expect(local_variable_read_node5[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node5)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(9)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node8[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node8[:line]).to eql(9)
        expect(local_variable_target_node8[:fields].compact.size).to eq(1)
        expect(local_variable_target_node8[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node8)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(9)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node5)).to be_empty

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(10)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node)).to be_empty

        expect(write_q[:kind]).to eq(:write)
        expect(write_q[:line]).to eql(12)
        expect(write_q[:fields].compact).to be_empty
        expect(populated_blocks(write_q).keys).to contain_exactly(:target, :value)
        expect(write_q[:blocks][:target][:reachable]).to be_nil
        expect(children(write_q, :target).size).to eq(1)

        expect(local_variable_target_node9[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node9[:line]).to eql(12)
        expect(local_variable_target_node9[:fields].compact.size).to eq(1)
        expect(local_variable_target_node9[:fields].fetch(:variable)).to eql(q_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node9)).to be_empty
        expect(write_q[:blocks][:value][:reachable]).to be_nil
        expect(children(write_q, :value).size).to eq(1)

        expect(local_variable_read_node6[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node6[:line]).to eql(12)
        expect(local_variable_read_node6[:fields].compact.size).to eq(2)
        expect(local_variable_read_node6[:fields].fetch(:variable)).to eql(p_definition.fetch(:id))
        expect(local_variable_read_node6[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node6)).to be_empty
      end
    end

    context "with && whose left sides are nil and true" do
      let(:source) { <<~RUBY }
        x = nil
        y = x && 2.5
        h = true && false
      RUBY

      let(:x_definition) { variable_definitions.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:h_definition) { variable_definitions.fetch(3) }
      let(:write_x) { statements.fetch(0) }
      let(:write_y) { statements.fetch(1) }
      let(:write_h) { statements.fetch(2) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:nil_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_y, :target).fetch(0) }
      let(:and_node) { children(write_y, :value).fetch(0) }
      let(:local_variable_read_node) { children(and_node, :left).fetch(0) }
      let(:float_node) { children(and_node, :right).fetch(0) }
      let(:local_variable_target_node3) { children(write_h, :target).fetch(0) }
      let(:and_node2) { children(write_h, :value).fetch(0) }
      let(:true_kind_node) { children(and_node2, :left).fetch(0) }
      let(:false_kind_node) { children(and_node2, :right).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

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
        expect(x_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(y_definition)).to be_empty

        expect(h_definition[:kind]).to eq(:variable_definition)
        expect(h_definition[:line]).to be_nil
        expect(h_definition[:fields].compact.size).to eq(2)
        expect(h_definition[:fields].fetch(:name)).to eq(:h)
        expect(h_definition[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(h_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(1)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(1)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(2)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(2)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(and_node).keys).to contain_exactly(:left, :right)
        expect(and_node[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node, :left).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(and_node[:blocks][:right][:reachable]).to be(false)
        expect(children(and_node, :right).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(2)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_h[:kind]).to eq(:write)
        expect(write_h[:line]).to eql(3)
        expect(write_h[:fields].compact).to be_empty
        expect(populated_blocks(write_h).keys).to contain_exactly(:target, :value)
        expect(write_h[:blocks][:target][:reachable]).to be_nil
        expect(children(write_h, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(h_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_h[:blocks][:value][:reachable]).to be_nil
        expect(children(write_h, :value).size).to eq(1)

        expect(and_node2[:kind]).to eq(:and)
        expect(and_node2[:line]).to eql(3)
        expect(and_node2[:fields].compact.size).to eq(1)
        expect(and_node2[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(and_node2).keys).to contain_exactly(:left, :right)
        expect(and_node2[:blocks][:left][:reachable]).to be_nil
        expect(children(and_node2, :left).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(3)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
        expect(and_node2[:blocks][:right][:reachable]).to be(true)
        expect(children(and_node2, :right).size).to eq(1)

        expect(false_kind_node[:kind]).to eq(false_kind)
        expect(false_kind_node[:line]).to eql(3)
        expect(false_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(false_kind_node)).to be_empty
      end
    end

    context "with a while whose body breaks in the else of an if whose condition is an integer" do
      let(:source) { <<~RUBY }
        t = true
        x = 1
        r = while t
          if x then t = false else break 2.5 end
        end
      RUBY

      let(:t_definition) { variable_definitions.fetch(1) }
      let(:x_definition) { variable_definitions.fetch(2) }
      let(:r_definition) { variable_definitions.fetch(3) }
      let(:write_r) { statements.fetch(2) }
      let(:while_node) { children(write_r, :value).fetch(0) }
      let(:write_t) { statements.fetch(0) }
      let(:write_x) { statements.fetch(1) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:true_kind_node) { children(write_t, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_x, :target).fetch(0) }
      let(:integer_node) { children(write_x, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_r, :target).fetch(0) }
      let(:local_variable_read_node) { children(while_node, :predicate).fetch(0) }
      let(:if_node) { children(while_node, :statements).fetch(0) }
      let(:local_variable_read_node2) { children(if_node, :predicate).fetch(0) }
      let(:write_node) { children(if_node, :statements).fetch(0) }
      let(:local_variable_target_node4) { children(write_node, :target).fetch(0) }
      let(:false_kind_node) { children(write_node, :value).fetch(0) }
      let(:break_node) { children(if_node, :subsequent).fetch(0) }
      let(:float_node) { children(break_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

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
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(x_definition)).to be_empty

        expect(r_definition[:kind]).to eq(:variable_definition)
        expect(r_definition[:line]).to be_nil
        expect(r_definition[:fields].compact.size).to eq(2)
        expect(r_definition[:fields].fetch(:name)).to eq(:r)
        expect(r_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(r_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(1)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_t[:blocks][:value][:reachable]).to be_nil
        expect(children(write_t, :value).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(1)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(2)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(3)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(3)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(3)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(1)

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:line]).to eql(4)
        expect(if_node[:fields].compact.size).to eq(1)
        expect(if_node[:fields].fetch(:type)).to eq(:Bool)
        expect(populated_blocks(if_node).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(if_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(if_node, :predicate).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(4)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(if_node, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(4)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(false_kind_node[:kind]).to eq(false_kind)
        expect(false_kind_node[:line]).to eql(4)
        expect(false_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(false_kind_node)).to be_empty
        expect(if_node[:blocks][:subsequent][:reachable]).to be(false)
        expect(children(if_node, :subsequent).size).to eq(1)

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(4)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node).keys).to contain_exactly(:value)
        expect(break_node[:blocks][:value][:reachable]).to be_nil
        expect(children(break_node, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(4)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end

    context "with a while whose condition is true and an if whose condition is false" do
      let(:source) { <<~RUBY }
        x = nil
        while true do x = 1; break end
        y = x
        if false then u = nil else u = 2 end
      RUBY

      let(:x_definition) { variable_definitions.fetch(1) }
      let(:while_node) { statements.fetch(1) }
      let(:y_definition) { variable_definitions.fetch(2) }
      let(:u_definition) { variable_definitions.fetch(3) }
      let(:write_x) { statements.fetch(0) }
      let(:write_y) { statements.fetch(2) }
      let(:conditional) { statements.fetch(3) }
      let(:local_variable_target_node) { children(write_x, :target).fetch(0) }
      let(:nil_node) { children(write_x, :value).fetch(0) }
      let(:true_kind_node) { children(while_node, :predicate).fetch(0) }
      let(:write_node) { children(while_node, :statements).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:break_node) { children(while_node, :statements).fetch(1) }
      let(:local_variable_target_node3) { children(write_y, :target).fetch(0) }
      let(:local_variable_read_node) { children(write_y, :value).fetch(0) }
      let(:false_kind_node) { children(conditional, :predicate).fetch(0) }
      let(:write_node2) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node4) { children(write_node2, :target).fetch(0) }
      let(:nil_node2) { children(write_node2, :value).fetch(0) }
      let(:write_node3) { children(conditional, :subsequent).fetch(0) }
      let(:local_variable_target_node5) { children(write_node3, :target).fetch(0) }
      let(:integer_node2) { children(write_node3, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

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
        expect(x_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(x_definition)).to be_empty

        expect(y_definition[:kind]).to eq(:variable_definition)
        expect(y_definition[:line]).to be_nil
        expect(y_definition[:fields].compact.size).to eq(2)
        expect(y_definition[:fields].fetch(:name)).to eq(:y)
        expect(y_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(y_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(u_definition)).to be_empty
        expect(statements.size).to eq(4)

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(1)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(1)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(2)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:predicate, :statements)
        expect(while_node[:blocks][:predicate][:reachable]).to be_nil
        expect(children(while_node, :predicate).size).to eq(1)

        expect(true_kind_node[:kind]).to eq(true_kind)
        expect(true_kind_node[:line]).to eql(2)
        expect(true_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(true_kind_node)).to be_empty
        expect(while_node[:blocks][:statements][:reachable]).to be(true)
        expect(children(while_node, :statements).size).to eq(2)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(2)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(break_node[:kind]).to eq(:break)
        expect(break_node[:line]).to eql(2)
        expect(break_node[:fields].compact.size).to eq(1)
        expect(break_node[:fields].fetch(:target)).to eql(while_node.fetch(:id))
        expect(populated_blocks(break_node)).to be_empty

        expect(write_y[:kind]).to eq(:write)
        expect(write_y[:line]).to eql(3)
        expect(write_y[:fields].compact).to be_empty
        expect(populated_blocks(write_y).keys).to contain_exactly(:target, :value)
        expect(write_y[:blocks][:target][:reachable]).to be_nil
        expect(children(write_y, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(y_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_y[:blocks][:value][:reachable]).to be_nil
        expect(children(write_y, :value).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(3)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(4)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(conditional).keys).to contain_exactly(:predicate, :statements, :subsequent)
        expect(conditional[:blocks][:predicate][:reachable]).to be_nil
        expect(children(conditional, :predicate).size).to eq(1)

        expect(false_kind_node[:kind]).to eq(false_kind)
        expect(false_kind_node[:line]).to eql(4)
        expect(false_kind_node[:fields].compact).to be_empty
        expect(populated_blocks(false_kind_node)).to be_empty
        expect(conditional[:blocks][:statements][:reachable]).to be(false)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(4)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(4)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(nil_node2[:kind]).to eq(:nil)
        expect(nil_node2[:line]).to eql(4)
        expect(nil_node2[:fields].compact).to be_empty
        expect(populated_blocks(nil_node2)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(4)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(local_variable_target_node5[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node5[:line]).to eql(4)
        expect(local_variable_target_node5[:fields].compact.size).to eq(1)
        expect(local_variable_target_node5[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node5)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(4)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty
      end
    end

    context "with a safe navigation call on nil whose argument assigns a local variable read after it" do
      let(:source) { <<~RUBY }
        n = nil
        n&.m(u = 1)
        v = u
      RUBY

      let(:n_definition) { variable_definitions.fetch(1) }
      let(:u_definition) { variable_definitions.fetch(2) }
      let(:v_definition) { variable_definitions.fetch(3) }
      let(:write_n) { statements.fetch(0) }
      let(:m_call) { statements.fetch(1) }
      let(:write_v) { statements.fetch(2) }
      let(:local_variable_target_node) { children(write_n, :target).fetch(0) }
      let(:nil_node) { children(write_n, :value).fetch(0) }
      let(:local_variable_read_node) { children(m_call, :receiver).fetch(0) }
      let(:argument_node) { children(m_call, :arguments).fetch(0) }
      let(:write_node) { children(argument_node, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:local_variable_target_node3) { children(write_v, :target).fetch(0) }
      let(:local_variable_read_node2) { children(write_v, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(n_definition[:kind]).to eq(:variable_definition)
        expect(n_definition[:line]).to be_nil
        expect(n_definition[:fields].compact.size).to eq(2)
        expect(n_definition[:fields].fetch(:name)).to eq(:n)
        expect(n_definition[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(n_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(2)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(u_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(u_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(v_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(write_n[:kind]).to eq(:write)
        expect(write_n[:line]).to eql(1)
        expect(write_n[:fields].compact).to be_empty
        expect(populated_blocks(write_n).keys).to contain_exactly(:target, :value)
        expect(write_n[:blocks][:target][:reachable]).to be_nil
        expect(children(write_n, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_n[:blocks][:value][:reachable]).to be_nil
        expect(children(write_n, :value).size).to eq(1)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(1)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(m_call[:kind]).to eq(:call)
        expect(m_call[:line]).to eql(2)
        expect(m_call[:fields].compact.size).to eq(5)
        expect(m_call[:fields].fetch(:name)).to eq(:m)
        expect(m_call[:fields].fetch(:safe_navigation)).to be(true)
        expect(m_call[:fields].fetch(:forwarding)).to be(false)
        expect(m_call[:fields].fetch(:attribute_write)).to be(false)
        expect(m_call[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(m_call).keys).to contain_exactly(:receiver, :arguments)
        expect(m_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(m_call, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(2)
        expect(local_variable_read_node[:fields].compact.size).to eq(2)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(n_definition.fetch(:id))
        expect(local_variable_read_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(m_call[:blocks][:arguments][:reachable]).to be(false)
        expect(children(m_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(2)
        expect(argument_node[:fields].compact).to be_empty
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(2)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(2)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(2)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(3)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_v[:blocks][:value][:reachable]).to be_nil
        expect(children(write_v, :value).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].compact.size).to eq(2)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(local_variable_read_node2[:fields].fetch(:type)).to eq(:Int32?)
        expect(populated_blocks(local_variable_read_node2)).to be_empty
      end
    end

    context "with an if, a while and an && whose conditions are empty parentheses" do
      let(:source) { <<~RUBY }
        if () then b = 1 else c = 2 end
        while ()
          d = 1
        end
        x = (() && 2.5)
      RUBY

      let(:b_definition) { variable_definitions.fetch(1) }
      let(:c_definition) { variable_definitions.fetch(2) }
      let(:d_definition) { variable_definitions.fetch(3) }
      let(:x_definition) { variable_definitions.fetch(4) }
      let(:conditional) { statements.fetch(0) }
      let(:while_node) { statements.fetch(1) }
      let(:write_x) { statements.fetch(2) }
      let(:write_node) { children(conditional, :statements).fetch(0) }
      let(:local_variable_target_node) { children(write_node, :target).fetch(0) }
      let(:integer_node) { children(write_node, :value).fetch(0) }
      let(:write_node2) { children(conditional, :subsequent).fetch(0) }
      let(:local_variable_target_node2) { children(write_node2, :target).fetch(0) }
      let(:integer_node2) { children(write_node2, :value).fetch(0) }
      let(:write_node3) { children(while_node, :statements).fetch(0) }
      let(:local_variable_target_node3) { children(write_node3, :target).fetch(0) }
      let(:integer_node3) { children(write_node3, :value).fetch(0) }
      let(:local_variable_target_node4) { children(write_x, :target).fetch(0) }
      let(:and_node) { children(write_x, :value).fetch(0) }
      let(:float_node) { children(and_node, :right).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(5)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty

        expect(c_definition[:kind]).to eq(:variable_definition)
        expect(c_definition[:line]).to be_nil
        expect(c_definition[:fields].compact.size).to eq(2)
        expect(c_definition[:fields].fetch(:name)).to eq(:c)
        expect(c_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(c_definition)).to be_empty

        expect(d_definition[:kind]).to eq(:variable_definition)
        expect(d_definition[:line]).to be_nil
        expect(d_definition[:fields].compact.size).to eq(2)
        expect(d_definition[:fields].fetch(:name)).to eq(:d)
        expect(d_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(d_definition)).to be_empty

        expect(x_definition[:kind]).to eq(:variable_definition)
        expect(x_definition[:line]).to be_nil
        expect(x_definition[:fields].compact.size).to eq(2)
        expect(x_definition[:fields].fetch(:name)).to eq(:x)
        expect(x_definition[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(x_definition)).to be_empty
        expect(statements.size).to eq(3)

        expect(conditional[:kind]).to eq(:if)
        expect(conditional[:line]).to eql(1)
        expect(conditional[:fields].compact.size).to eq(1)
        expect(conditional[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(conditional).keys).to contain_exactly(:statements, :subsequent)
        expect(conditional[:blocks][:statements][:reachable]).to be(false)
        expect(children(conditional, :statements).size).to eq(1)

        expect(write_node[:kind]).to eq(:write)
        expect(write_node[:line]).to eql(1)
        expect(write_node[:fields].compact).to be_empty
        expect(populated_blocks(write_node).keys).to contain_exactly(:target, :value)
        expect(write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(1)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(b_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_node[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(1)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty
        expect(conditional[:blocks][:subsequent][:reachable]).to be(true)
        expect(children(conditional, :subsequent).size).to eq(1)

        expect(write_node2[:kind]).to eq(:write)
        expect(write_node2[:line]).to eql(1)
        expect(write_node2[:fields].compact).to be_empty
        expect(populated_blocks(write_node2).keys).to contain_exactly(:target, :value)
        expect(write_node2[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node2, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(1)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(c_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_node2[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(1)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(while_node[:kind]).to eq(:while)
        expect(while_node[:line]).to eql(2)
        expect(while_node[:fields].compact.size).to eq(2)
        expect(while_node[:fields].fetch(:begin_modifier)).to be(false)
        expect(while_node[:fields].fetch(:type)).to eq(:nil)
        expect(populated_blocks(while_node).keys).to contain_exactly(:statements)
        expect(while_node[:blocks][:statements][:reachable]).to be(false)
        expect(children(while_node, :statements).size).to eq(1)

        expect(write_node3[:kind]).to eq(:write)
        expect(write_node3[:line]).to eql(3)
        expect(write_node3[:fields].compact).to be_empty
        expect(populated_blocks(write_node3).keys).to contain_exactly(:target, :value)
        expect(write_node3[:blocks][:target][:reachable]).to be_nil
        expect(children(write_node3, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(3)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(d_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_node3[:blocks][:value][:reachable]).to be_nil
        expect(children(write_node3, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(3)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(write_x[:kind]).to eq(:write)
        expect(write_x[:line]).to eql(5)
        expect(write_x[:fields].compact).to be_empty
        expect(populated_blocks(write_x).keys).to contain_exactly(:target, :value)
        expect(write_x[:blocks][:target][:reachable]).to be_nil
        expect(children(write_x, :target).size).to eq(1)

        expect(local_variable_target_node4[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node4[:line]).to eql(5)
        expect(local_variable_target_node4[:fields].compact.size).to eq(1)
        expect(local_variable_target_node4[:fields].fetch(:variable)).to eql(x_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node4)).to be_empty
        expect(write_x[:blocks][:value][:reachable]).to be_nil
        expect(children(write_x, :value).size).to eq(1)

        expect(and_node[:kind]).to eq(:and)
        expect(and_node[:line]).to eql(5)
        expect(and_node[:fields].compact.size).to eq(1)
        expect(and_node[:fields].fetch(:type)).to eq(:Float?)
        expect(populated_blocks(and_node).keys).to contain_exactly(:right)
        expect(and_node[:blocks][:right][:reachable]).to be(false)
        expect(children(and_node, :right).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(5)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("2.5")
        expect(populated_blocks(float_node)).to be_empty
      end
    end
  end
end
