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

    context "with a call on a constant that the parent of the class around the read defines" do
      let(:source) { <<~RUBY }
        #{prelude}class P
          class K
            def self.v = 1
          end
        end
        class Foo < P
          def self.m = K.v
        end
        r = Foo.m
      RUBY

      let(:p_class) { statements.fetch(2) }
      let(:p_class_scope) { children(p_class, :body).fetch(0) }
      let(:k_class) { children(p_class_scope, :body).fetch(0) }
      let(:k_class_scope) { children(k_class, :body).fetch(0) }
      let(:v_method) { children(k_class_scope, :body).fetch(0) }
      let(:v_method_scope) { children(v_method, :body).fetch(0) }
      let(:return_value) { children(v_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(k_class_scope, :variables).fetch(0) }
      let(:foo_class) { statements.fetch(3) }
      let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
      let(:m_method) { children(foo_class_scope, :body).fetch(0) }
      let(:m_method_scope) { children(m_method, :body).fetch(0) }
      let(:return_value2) { children(m_method_scope, :variables).fetch(1) }
      let(:self_definition3) { children(foo_class_scope, :variables).fetch(0) }
      let(:r_definition) { variable_definitions.fetch(1) }
      let(:write_r) { statements.fetch(4) }
      let(:constant_read_node) { children(p_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(p_class_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(k_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(v_method, :receiver).fetch(0) }
      let(:variable_definition_node2) { children(v_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(v_method_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(foo_class, :constant_path).fetch(0) }
      let(:local_variable_read_node2) { children(m_method, :receiver).fetch(0) }
      let(:variable_definition_node3) { children(m_method_scope, :variables).fetch(0) }
      let(:call_node) { children(m_method_scope, :body).fetch(0) }
      let(:constant_read_node4) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node) { children(write_r, :target).fetch(0) }
      let(:call_node2) { children(write_r, :value).fetch(0) }
      let(:constant_read_node5) { children(call_node2, :receiver).fetch(0) }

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
        expect(statements.drop(2).size).to eq(3)

        expect(p_class[:kind]).to eq(:class)
        expect(p_class[:line]).to eql(5)
        expect(p_class[:fields].compact.size).to eq(1)
        expect(p_class[:fields].fetch(:ancestors)).to eq(%i[P Object BasicObject])
        expect(populated_blocks(p_class).keys).to contain_exactly(:constant_path, :body)
        expect(p_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(p_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:P)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(p_class, :body).size).to eq(1)

        expect(p_class_scope[:kind]).to eq(:scope)
        expect(p_class_scope[:line]).to eql(5)
        expect(p_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(p_class_scope).keys).to contain_exactly(:variables, :body)
        expect(p_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(p_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:P>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(p_class_scope, :body).size).to eq(1)

        expect(k_class[:kind]).to eq(:class)
        expect(k_class[:line]).to eql(6)
        expect(k_class[:fields].compact.size).to eq(1)
        expect(k_class[:fields].fetch(:ancestors)).to eq(%i[P::K Object BasicObject])
        expect(populated_blocks(k_class).keys).to contain_exactly(:constant_path, :body)
        expect(k_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(k_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(6)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:K)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(k_class, :body).size).to eq(1)

        expect(k_class_scope[:kind]).to eq(:scope)
        expect(k_class_scope[:line]).to eql(6)
        expect(k_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(k_class_scope).keys).to contain_exactly(:variables, :body)
        expect(k_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(k_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:P::K>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(k_class_scope, :body).size).to eq(1)

        expect(v_method[:kind]).to eq(:method_definition)
        expect(v_method[:line]).to eql(7)
        expect(v_method[:fields].compact.size).to eq(4)
        expect(v_method[:fields].fetch(:name)).to eq(:v)
        expect(v_method[:fields].fetch(:kind)).to eq(:def)
        expect(v_method[:fields].fetch(:forwarding)).to be(false)
        expect(v_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(v_method).keys).to contain_exactly(:receiver, :body)
        expect(v_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(v_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(v_method[:blocks][:body][:reachable]).to be_nil
        expect(children(v_method, :body).size).to eq(1)

        expect(v_method_scope[:kind]).to eq(:scope)
        expect(v_method_scope[:line]).to eql(7)
        expect(v_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(v_method_scope).keys).to contain_exactly(:variables, :body)
        expect(v_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(v_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:P::K>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(v_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(v_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(foo_class[:kind]).to eq(:class)
        expect(foo_class[:line]).to eql(10)
        expect(foo_class[:fields].compact.size).to eq(1)
        expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo P Object BasicObject])
        expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(foo_class, :body).size).to eq(1)

        expect(foo_class_scope[:kind]).to eq(:scope)
        expect(foo_class_scope[:line]).to eql(10)
        expect(foo_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
        expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(foo_class_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(foo_class_scope, :body).size).to eq(1)

        expect(m_method[:kind]).to eq(:method_definition)
        expect(m_method[:line]).to eql(11)
        expect(m_method[:fields].compact.size).to eq(4)
        expect(m_method[:fields].fetch(:name)).to eq(:m)
        expect(m_method[:fields].fetch(:kind)).to eq(:def)
        expect(m_method[:fields].fetch(:forwarding)).to be(false)
        expect(m_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(m_method).keys).to contain_exactly(:receiver, :body)
        expect(m_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(m_method, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(11)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(children(m_method, :body).size).to eq(1)

        expect(m_method_scope[:kind]).to eq(:scope)
        expect(m_method_scope[:line]).to eql(11)
        expect(m_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_method_scope).keys).to contain_exactly(:variables, :body)
        expect(m_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(children(m_method_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(11)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:v)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(v_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(11)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:K)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:P::K>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:P])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(write_r[:kind]).to eq(:write)
        expect(write_r[:line]).to eql(13)
        expect(write_r[:fields].compact).to be_empty
        expect(populated_blocks(write_r).keys).to contain_exactly(:target, :value)
        expect(write_r[:blocks][:target][:reachable]).to be_nil
        expect(children(write_r, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(13)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(r_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_r, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(13)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:m)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(m_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(13)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty
      end
    end

    context "with a call on a constant that a module included in the module around the read defines" do
      let(:source) { <<~RUBY }
        #{prelude}module M
          class Q
            def self.w = 2
          end
        end
        module N
          include M
          def self.n = Q.w
        end
        s = N.n
      RUBY

      let(:m_module) { statements.fetch(2) }
      let(:m_module_scope) { children(m_module, :body).fetch(0) }
      let(:q_class) { children(m_module_scope, :body).fetch(0) }
      let(:q_class_scope) { children(q_class, :body).fetch(0) }
      let(:w_method) { children(q_class_scope, :body).fetch(0) }
      let(:w_method_scope) { children(w_method, :body).fetch(0) }
      let(:return_value) { children(w_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(q_class_scope, :variables).fetch(0) }
      let(:n_module) { statements.fetch(3) }
      let(:n_module_scope) { children(n_module, :body).fetch(0) }
      let(:n_method) { children(n_module_scope, :body).fetch(1) }
      let(:n_method_scope) { children(n_method, :body).fetch(0) }
      let(:return_value2) { children(n_method_scope, :variables).fetch(1) }
      let(:self_definition3) { children(n_module_scope, :variables).fetch(0) }
      let(:nil_node) { children(n_module_scope, :body).fetch(0) }
      let(:s_definition) { variable_definitions.fetch(1) }
      let(:write_s) { statements.fetch(4) }
      let(:constant_read_node) { children(m_module, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(m_module_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(q_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(w_method, :receiver).fetch(0) }
      let(:variable_definition_node2) { children(w_method_scope, :variables).fetch(0) }
      let(:integer_node) { children(w_method_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(n_module, :constant_path).fetch(0) }
      let(:local_variable_read_node2) { children(n_method, :receiver).fetch(0) }
      let(:variable_definition_node3) { children(n_method_scope, :variables).fetch(0) }
      let(:call_node) { children(n_method_scope, :body).fetch(0) }
      let(:constant_read_node4) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node) { children(write_s, :target).fetch(0) }
      let(:call_node2) { children(write_s, :value).fetch(0) }
      let(:constant_read_node5) { children(call_node2, :receiver).fetch(0) }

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
        expect(s_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(s_definition)).to be_empty
        expect(statements.drop(2).size).to eq(3)

        expect(m_module[:kind]).to eq(:module)
        expect(m_module[:line]).to eql(5)
        expect(m_module[:fields].compact).to be_empty
        expect(populated_blocks(m_module).keys).to contain_exactly(:constant_path, :body)
        expect(m_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(m_module, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:M)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(m_module, :body).size).to eq(1)

        expect(m_module_scope[:kind]).to eq(:scope)
        expect(m_module_scope[:line]).to eql(5)
        expect(m_module_scope[:fields].compact).to be_empty
        expect(populated_blocks(m_module_scope).keys).to contain_exactly(:variables, :body)
        expect(m_module_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(m_module_scope, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:M>")
        expect(populated_blocks(variable_definition_node)).to be_empty
        expect(children(m_module_scope, :body).size).to eq(1)

        expect(q_class[:kind]).to eq(:class)
        expect(q_class[:line]).to eql(6)
        expect(q_class[:fields].compact.size).to eq(1)
        expect(q_class[:fields].fetch(:ancestors)).to eq(%i[M::Q Object BasicObject])
        expect(populated_blocks(q_class).keys).to contain_exactly(:constant_path, :body)
        expect(q_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(q_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(6)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Q)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(q_class, :body).size).to eq(1)

        expect(q_class_scope[:kind]).to eq(:scope)
        expect(q_class_scope[:line]).to eql(6)
        expect(q_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(q_class_scope).keys).to contain_exactly(:variables, :body)
        expect(q_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(q_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:M::Q>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(q_class_scope, :body).size).to eq(1)

        expect(w_method[:kind]).to eq(:method_definition)
        expect(w_method[:line]).to eql(7)
        expect(w_method[:fields].compact.size).to eq(4)
        expect(w_method[:fields].fetch(:name)).to eq(:w)
        expect(w_method[:fields].fetch(:kind)).to eq(:def)
        expect(w_method[:fields].fetch(:forwarding)).to be(false)
        expect(w_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(w_method).keys).to contain_exactly(:receiver, :body)
        expect(w_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(w_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(w_method[:blocks][:body][:reachable]).to be_nil
        expect(children(w_method, :body).size).to eq(1)

        expect(w_method_scope[:kind]).to eq(:scope)
        expect(w_method_scope[:line]).to eql(7)
        expect(w_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(w_method_scope).keys).to contain_exactly(:variables, :body)
        expect(w_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(w_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:M::Q>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(w_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(w_method_scope, :body).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(7)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node)).to be_empty

        expect(n_module[:kind]).to eq(:module)
        expect(n_module[:line]).to eql(10)
        expect(n_module[:fields].compact).to be_empty
        expect(populated_blocks(n_module).keys).to contain_exactly(:constant_path, :body)
        expect(n_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(n_module, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(10)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:N)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(children(n_module, :body).size).to eq(1)

        expect(n_module_scope[:kind]).to eq(:scope)
        expect(n_module_scope[:line]).to eql(10)
        expect(n_module_scope[:fields].compact).to be_empty
        expect(populated_blocks(n_module_scope).keys).to contain_exactly(:variables, :body)
        expect(n_module_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(n_module_scope, :variables).size).to eq(1)

        expect(self_definition3[:kind]).to eq(:variable_definition)
        expect(self_definition3[:line]).to be_nil
        expect(self_definition3[:fields].compact.size).to eq(2)
        expect(self_definition3[:fields].fetch(:name)).to eq(:self)
        expect(self_definition3[:fields].fetch(:type)).to eq(:"#<Class:N>")
        expect(populated_blocks(self_definition3)).to be_empty
        expect(children(n_module_scope, :body).size).to eq(2)

        expect(nil_node[:kind]).to eq(:nil)
        expect(nil_node[:line]).to eql(11)
        expect(nil_node[:fields].compact).to be_empty
        expect(populated_blocks(nil_node)).to be_empty

        expect(n_method[:kind]).to eq(:method_definition)
        expect(n_method[:line]).to eql(12)
        expect(n_method[:fields].compact.size).to eq(4)
        expect(n_method[:fields].fetch(:name)).to eq(:n)
        expect(n_method[:fields].fetch(:kind)).to eq(:def)
        expect(n_method[:fields].fetch(:forwarding)).to be(false)
        expect(n_method[:fields].fetch(:return_variable)).to eql(return_value2.fetch(:id))
        expect(populated_blocks(n_method).keys).to contain_exactly(:receiver, :body)
        expect(n_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(n_method, :receiver).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(12)
        expect(local_variable_read_node2[:fields].compact.size).to eq(1)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(self_definition3.fetch(:id))
        expect(populated_blocks(local_variable_read_node2)).to be_empty
        expect(children(n_method, :body).size).to eq(1)

        expect(n_method_scope[:kind]).to eq(:scope)
        expect(n_method_scope[:line]).to eql(12)
        expect(n_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(n_method_scope).keys).to contain_exactly(:variables, :body)
        expect(n_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(n_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:N>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value2[:kind]).to eq(:variable_definition)
        expect(return_value2[:line]).to be_nil
        expect(return_value2[:fields].compact.size).to eq(1)
        expect(return_value2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value2)).to be_empty
        expect(children(n_method_scope, :body).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(12)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:w)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(w_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(12)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Q)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:M::Q>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:M])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(write_s[:kind]).to eq(:write)
        expect(write_s[:line]).to eql(14)
        expect(write_s[:fields].compact).to be_empty
        expect(populated_blocks(write_s).keys).to contain_exactly(:target, :value)
        expect(write_s[:blocks][:target][:reachable]).to be_nil
        expect(children(write_s, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(14)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(s_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_s, :value).size).to eq(1)

        expect(call_node2[:kind]).to eq(:call)
        expect(call_node2[:line]).to eql(14)
        expect(call_node2[:fields].compact.size).to eq(6)
        expect(call_node2[:fields].fetch(:name)).to eq(:n)
        expect(call_node2[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node2[:fields].fetch(:forwarding)).to be(false)
        expect(call_node2[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node2[:fields].fetch(:callee)).to eql(n_method.fetch(:id))
        expect(call_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node2).keys).to contain_exactly(:receiver)
        expect(call_node2[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node2, :receiver).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(14)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:N)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:"#<Class:N>")
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty
      end
    end

    context "with reads of a top-level constant from a module, through a class and with ::" do
      let(:source) { <<~RUBY }
        #{prelude}X2 = 3
        module R
          def self.r = X2
        end
        class Foo
        end
        t = R.r
        u = Foo::X2
        v = ::X2
      RUBY

      let(:r_module) { statements.fetch(3) }
      let(:r_module_scope) { children(r_module, :body).fetch(0) }
      let(:r_method) { children(r_module_scope, :body).fetch(0) }
      let(:r_method_scope) { children(r_method, :body).fetch(0) }
      let(:return_value) { children(r_method_scope, :variables).fetch(1) }
      let(:self_definition2) { children(r_module_scope, :variables).fetch(0) }
      let(:t_definition) { variable_definitions.fetch(1) }
      let(:u_definition) { variable_definitions.fetch(2) }
      let(:v_definition) { variable_definitions.fetch(3) }
      let(:assignment) { statements.fetch(2) }
      let(:foo_class) { statements.fetch(4) }
      let(:write_t) { statements.fetch(5) }
      let(:write_u) { statements.fetch(6) }
      let(:write_v) { statements.fetch(7) }
      let(:constant_target_node) { children(assignment, :target).fetch(0) }
      let(:integer_node) { children(assignment, :value).fetch(0) }
      let(:constant_read_node) { children(r_module, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(r_method, :receiver).fetch(0) }
      let(:variable_definition_node) { children(r_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(r_method_scope, :body).fetch(0) }
      let(:constant_read_node3) { children(foo_class, :constant_path).fetch(0) }
      let(:scope_node) { children(foo_class, :body).fetch(0) }
      let(:variable_definition_node2) { children(scope_node, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_t, :target).fetch(0) }
      let(:call_node) { children(write_t, :value).fetch(0) }
      let(:constant_read_node4) { children(call_node, :receiver).fetch(0) }
      let(:local_variable_target_node2) { children(write_u, :target).fetch(0) }
      let(:constant_read_node5) { children(write_u, :value).fetch(0) }
      let(:constant_read_node6) { children(constant_read_node5, :receiver).fetch(0) }
      let(:local_variable_target_node3) { children(write_v, :target).fetch(0) }
      let(:constant_read_node7) { children(write_v, :value).fetch(0) }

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
        expect(t_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(t_definition)).to be_empty

        expect(u_definition[:kind]).to eq(:variable_definition)
        expect(u_definition[:line]).to be_nil
        expect(u_definition[:fields].compact.size).to eq(1)
        expect(u_definition[:fields].fetch(:name)).to eq(:u)
        expect(populated_blocks(u_definition)).to be_empty

        expect(v_definition[:kind]).to eq(:variable_definition)
        expect(v_definition[:line]).to be_nil
        expect(v_definition[:fields].compact.size).to eq(2)
        expect(v_definition[:fields].fetch(:name)).to eq(:v)
        expect(v_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(v_definition)).to be_empty
        expect(statements.drop(2).size).to eq(6)

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(5)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(5)
        expect(constant_target_node[:fields].compact.size).to eq(3)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:X2)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node)).to be_empty

        expect(r_module[:kind]).to eq(:module)
        expect(r_module[:line]).to eql(6)
        expect(r_module[:fields].compact).to be_empty
        expect(populated_blocks(r_module).keys).to contain_exactly(:constant_path, :body)
        expect(r_module[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(r_module, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:R)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(r_module, :body).size).to eq(1)

        expect(r_module_scope[:kind]).to eq(:scope)
        expect(r_module_scope[:line]).to eql(6)
        expect(r_module_scope[:fields].compact).to be_empty
        expect(populated_blocks(r_module_scope).keys).to contain_exactly(:variables, :body)
        expect(r_module_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r_module_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:R>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(r_module_scope, :body).size).to eq(1)

        expect(r_method[:kind]).to eq(:method_definition)
        expect(r_method[:line]).to eql(7)
        expect(r_method[:fields].compact.size).to eq(4)
        expect(r_method[:fields].fetch(:name)).to eq(:r)
        expect(r_method[:fields].fetch(:kind)).to eq(:def)
        expect(r_method[:fields].fetch(:forwarding)).to be(false)
        expect(r_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(r_method).keys).to contain_exactly(:receiver, :body)
        expect(r_method[:blocks][:receiver][:reachable]).to be_nil
        expect(children(r_method, :receiver).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(7)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(r_method[:blocks][:body][:reachable]).to be_nil
        expect(children(r_method, :body).size).to eq(1)

        expect(r_method_scope[:kind]).to eq(:scope)
        expect(r_method_scope[:line]).to eql(7)
        expect(r_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(r_method_scope).keys).to contain_exactly(:variables, :body)
        expect(r_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(r_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:R>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(r_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(r_method_scope, :body).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(7)
        expect(constant_read_node2[:fields].compact.size).to eq(4)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:X2)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node2[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node2)).to be_empty

        expect(foo_class[:kind]).to eq(:class)
        expect(foo_class[:line]).to eql(9)
        expect(foo_class[:fields].compact.size).to eq(2)
        expect(foo_class[:fields].fetch(:type)).to eq(:nil)
        expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
        expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class, :constant_path).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(9)
        expect(constant_read_node3[:fields].compact.size).to eq(2)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(foo_class[:blocks][:body][:reachable]).to be_nil
        expect(children(foo_class, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(9)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node2)).to be_empty

        expect(write_t[:kind]).to eq(:write)
        expect(write_t[:line]).to eql(11)
        expect(write_t[:fields].compact).to be_empty
        expect(populated_blocks(write_t).keys).to contain_exactly(:target, :value)
        expect(write_t[:blocks][:target][:reachable]).to be_nil
        expect(children(write_t, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(11)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(t_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(children(write_t, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(11)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:r)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(r_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(11)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:R)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:R>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(write_u[:kind]).to eq(:write)
        expect(write_u[:line]).to eql(12)
        expect(write_u[:fields].compact).to be_empty
        expect(populated_blocks(write_u).keys).to contain_exactly(:target, :value)
        expect(write_u[:blocks][:target][:reachable]).to be_nil
        expect(children(write_u, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(12)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(u_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_u[:blocks][:value][:reachable]).to be_nil
        expect(children(write_u, :value).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(12)
        expect(constant_read_node5[:fields].compact.size).to eq(3)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:X2)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(true)
        expect(constant_read_node5[:fields].fetch(:owners)).to be_empty
        expect(populated_blocks(constant_read_node5).keys).to contain_exactly(:receiver)
        expect(constant_read_node5[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_read_node5, :receiver).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(12)
        expect(constant_read_node6[:fields].compact.size).to eq(4)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node6[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node6[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node6)).to be_empty

        expect(write_v[:kind]).to eq(:write)
        expect(write_v[:line]).to eql(13)
        expect(write_v[:fields].compact).to be_empty
        expect(populated_blocks(write_v).keys).to contain_exactly(:target, :value)
        expect(write_v[:blocks][:target][:reachable]).to be_nil
        expect(children(write_v, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(13)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(v_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(write_v[:blocks][:value][:reachable]).to be_nil
        expect(children(write_v, :value).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(13)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:X2)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(true)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node7)).to be_empty
      end
    end

    context "with reads of a constant before and after the class around them assigns it" do
      let(:source) { <<~RUBY }
        #{prelude}X = 1
        class Foo2
          a = X
          X = 2
          b = X
        end
      RUBY

      let(:foo2_class) { statements.fetch(3) }
      let(:foo2_class_scope) { children(foo2_class, :body).fetch(0) }
      let(:a_definition) { children(foo2_class_scope, :variables).fetch(1) }
      let(:b_definition) { children(foo2_class_scope, :variables).fetch(2) }
      let(:assignment) { statements.fetch(2) }
      let(:write_a) { children(foo2_class_scope, :body).fetch(0) }
      let(:assignment2) { children(foo2_class_scope, :body).fetch(1) }
      let(:write_b) { children(foo2_class_scope, :body).fetch(2) }
      let(:constant_target_node) { children(assignment, :target).fetch(0) }
      let(:integer_node) { children(assignment, :value).fetch(0) }
      let(:constant_read_node) { children(foo2_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(foo2_class_scope, :variables).fetch(0) }
      let(:local_variable_target_node) { children(write_a, :target).fetch(0) }
      let(:constant_read_node2) { children(write_a, :value).fetch(0) }
      let(:constant_target_node2) { children(assignment2, :target).fetch(0) }
      let(:integer_node2) { children(assignment2, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_b, :target).fetch(0) }
      let(:constant_read_node3) { children(write_b, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(5)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(5)
        expect(constant_target_node[:fields].compact.size).to eq(3)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:X)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(5)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(foo2_class[:kind]).to eq(:class)
        expect(foo2_class[:line]).to eql(6)
        expect(foo2_class[:fields].compact.size).to eq(2)
        expect(foo2_class[:fields].fetch(:type)).to eq(:Int32)
        expect(foo2_class[:fields].fetch(:ancestors)).to eq(%i[Foo2 Object BasicObject])
        expect(populated_blocks(foo2_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo2_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo2_class, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(6)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Foo2)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(children(foo2_class, :body).size).to eq(1)

        expect(foo2_class_scope[:kind]).to eq(:scope)
        expect(foo2_class_scope[:line]).to eql(6)
        expect(foo2_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(foo2_class_scope).keys).to contain_exactly(:variables, :body)
        expect(foo2_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(foo2_class_scope, :variables).size).to eq(3)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Foo2>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(a_definition[:kind]).to eq(:variable_definition)
        expect(a_definition[:line]).to be_nil
        expect(a_definition[:fields].compact.size).to eq(2)
        expect(a_definition[:fields].fetch(:name)).to eq(:a)
        expect(a_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(a_definition)).to be_empty

        expect(b_definition[:kind]).to eq(:variable_definition)
        expect(b_definition[:line]).to be_nil
        expect(b_definition[:fields].compact.size).to eq(2)
        expect(b_definition[:fields].fetch(:name)).to eq(:b)
        expect(b_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(b_definition)).to be_empty
        expect(children(foo2_class_scope, :body).size).to eq(3)

        expect(write_a[:kind]).to eq(:write)
        expect(write_a[:line]).to eql(7)
        expect(write_a[:fields].compact).to be_empty
        expect(populated_blocks(write_a).keys).to contain_exactly(:target, :value)
        expect(write_a[:blocks][:target][:reachable]).to be_nil
        expect(children(write_a, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(7)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(a_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_a[:blocks][:value][:reachable]).to be_nil
        expect(children(write_a, :value).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(7)
        expect(constant_read_node2[:fields].compact.size).to eq(4)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:X)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node2[:fields].fetch(:owners)).to match(%i[Foo2 Object])
        expect(populated_blocks(constant_read_node2)).to be_empty

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(8)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(8)
        expect(constant_target_node2[:fields].compact.size).to eq(3)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:X)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node2)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(8)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node2)).to be_empty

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
        expect(write_b[:blocks][:value][:reachable]).to be_nil
        expect(children(write_b, :value).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(9)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:X)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node3[:fields].fetch(:owners)).to match(%i[Foo2 Object])
        expect(populated_blocks(constant_read_node3)).to be_empty
      end
    end

    context "with assignments to constants through a class, with :: and in a singleton class body" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
        end
        Foo::Y = 1.5
        z = Foo::Y
        ::Z = 1
        w = Z
        class Foo
          class << self
            C = 1
            def c = C
          end
        end
        k = Foo.c
      RUBY

      let(:z_definition) { variable_definitions.fetch(1) }
      let(:w_definition) { variable_definitions.fetch(2) }
      let(:foo_class) { statements.fetch(7) }
      let(:foo_class_scope) { children(foo_class, :body).fetch(0) }
      let(:self_definition2) { children(foo_class_scope, :variables).fetch(0) }
      let(:singleton_class_node) { children(foo_class_scope, :body).fetch(0) }
      let(:singleton_class_scope) { children(singleton_class_node, :body).fetch(0) }
      let(:c_method) { children(singleton_class_scope, :body).fetch(1) }
      let(:c_method_scope) { children(c_method, :body).fetch(0) }
      let(:return_value) { children(c_method_scope, :variables).fetch(1) }
      let(:k_definition) { variable_definitions.fetch(3) }
      let(:foo_class2) { statements.fetch(2) }
      let(:assignment) { statements.fetch(3) }
      let(:write_z) { statements.fetch(4) }
      let(:assignment2) { statements.fetch(5) }
      let(:write_w) { statements.fetch(6) }
      let(:assignment3) { children(singleton_class_scope, :body).fetch(0) }
      let(:write_k) { statements.fetch(8) }
      let(:constant_read_node) { children(foo_class2, :constant_path).fetch(0) }
      let(:scope_node) { children(foo_class2, :body).fetch(0) }
      let(:variable_definition_node) { children(scope_node, :variables).fetch(0) }
      let(:constant_target_node) { children(assignment, :target).fetch(0) }
      let(:constant_read_node2) { children(constant_target_node, :receiver).fetch(0) }
      let(:float_node) { children(assignment, :value).fetch(0) }
      let(:local_variable_target_node) { children(write_z, :target).fetch(0) }
      let(:constant_read_node3) { children(write_z, :value).fetch(0) }
      let(:constant_read_node4) { children(constant_read_node3, :receiver).fetch(0) }
      let(:constant_target_node2) { children(assignment2, :target).fetch(0) }
      let(:integer_node) { children(assignment2, :value).fetch(0) }
      let(:local_variable_target_node2) { children(write_w, :target).fetch(0) }
      let(:constant_read_node5) { children(write_w, :value).fetch(0) }
      let(:constant_read_node6) { children(foo_class, :constant_path).fetch(0) }
      let(:local_variable_read_node) { children(singleton_class_node, :expression).fetch(0) }
      let(:variable_definition_node2) { children(singleton_class_scope, :variables).fetch(0) }
      let(:constant_target_node3) { children(assignment3, :target).fetch(0) }
      let(:integer_node2) { children(assignment3, :value).fetch(0) }
      let(:variable_definition_node3) { children(c_method_scope, :variables).fetch(0) }
      let(:constant_read_node7) { children(c_method_scope, :body).fetch(0) }
      let(:local_variable_target_node3) { children(write_k, :target).fetch(0) }
      let(:call_node) { children(write_k, :value).fetch(0) }
      let(:constant_read_node8) { children(call_node, :receiver).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(4)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty

        expect(z_definition[:kind]).to eq(:variable_definition)
        expect(z_definition[:line]).to be_nil
        expect(z_definition[:fields].compact.size).to eq(2)
        expect(z_definition[:fields].fetch(:name)).to eq(:z)
        expect(z_definition[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(z_definition)).to be_empty

        expect(w_definition[:kind]).to eq(:variable_definition)
        expect(w_definition[:line]).to be_nil
        expect(w_definition[:fields].compact.size).to eq(2)
        expect(w_definition[:fields].fetch(:name)).to eq(:w)
        expect(w_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(w_definition)).to be_empty

        expect(k_definition[:kind]).to eq(:variable_definition)
        expect(k_definition[:line]).to be_nil
        expect(k_definition[:fields].compact.size).to eq(2)
        expect(k_definition[:fields].fetch(:name)).to eq(:k)
        expect(k_definition[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(k_definition)).to be_empty
        expect(statements.drop(2).size).to eq(7)

        expect(foo_class2[:kind]).to eq(:class)
        expect(foo_class2[:line]).to eql(5)
        expect(foo_class2[:fields].compact.size).to eq(2)
        expect(foo_class2[:fields].fetch(:type)).to eq(:nil)
        expect(foo_class2[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
        expect(populated_blocks(foo_class2).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class2[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class2, :constant_path).size).to eq(1)

        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:line]).to eql(5)
        expect(constant_read_node[:fields].compact.size).to eq(2)
        expect(constant_read_node[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node)).to be_empty
        expect(foo_class2[:blocks][:body][:reachable]).to be_nil
        expect(children(foo_class2, :body).size).to eq(1)

        expect(scope_node[:kind]).to eq(:scope)
        expect(scope_node[:line]).to eql(5)
        expect(scope_node[:fields].compact).to be_empty
        expect(populated_blocks(scope_node).keys).to contain_exactly(:variables)
        expect(scope_node[:blocks][:variables][:reachable]).to be_nil
        expect(children(scope_node, :variables).size).to eq(1)

        expect(variable_definition_node[:kind]).to eq(:variable_definition)
        expect(variable_definition_node[:line]).to be_nil
        expect(variable_definition_node[:fields].compact.size).to eq(2)
        expect(variable_definition_node[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node)).to be_empty

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(7)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(7)
        expect(constant_target_node[:fields].compact.size).to eq(3)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:Y)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(true)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Float)
        expect(populated_blocks(constant_target_node).keys).to contain_exactly(:receiver)
        expect(constant_target_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_target_node, :receiver).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(7)
        expect(constant_read_node2[:fields].compact.size).to eq(4)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node2[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node2[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(float_node[:kind]).to eq(:float)
        expect(float_node[:line]).to eql(7)
        expect(float_node[:fields].compact.size).to eq(1)
        expect(float_node[:fields].fetch(:value)).to eq("1.5")
        expect(populated_blocks(float_node)).to be_empty

        expect(write_z[:kind]).to eq(:write)
        expect(write_z[:line]).to eql(8)
        expect(write_z[:fields].compact).to be_empty
        expect(populated_blocks(write_z).keys).to contain_exactly(:target, :value)
        expect(write_z[:blocks][:target][:reachable]).to be_nil
        expect(children(write_z, :target).size).to eq(1)

        expect(local_variable_target_node[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node[:line]).to eql(8)
        expect(local_variable_target_node[:fields].compact.size).to eq(1)
        expect(local_variable_target_node[:fields].fetch(:variable)).to eql(z_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node)).to be_empty
        expect(write_z[:blocks][:value][:reachable]).to be_nil
        expect(children(write_z, :value).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(8)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:Y)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(true)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:Float)
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Foo])
        expect(populated_blocks(constant_read_node3).keys).to contain_exactly(:receiver)
        expect(constant_read_node3[:blocks][:receiver][:reachable]).to be_nil
        expect(children(constant_read_node3, :receiver).size).to eq(1)

        expect(constant_read_node4[:kind]).to eq(:constant_read)
        expect(constant_read_node4[:line]).to eql(8)
        expect(constant_read_node4[:fields].compact.size).to eq(4)
        expect(constant_read_node4[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node4)).to be_empty

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(9)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(9)
        expect(constant_target_node2[:fields].compact.size).to eq(3)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:Z)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(true)
        expect(constant_target_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node2)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node)).to be_empty

        expect(write_w[:kind]).to eq(:write)
        expect(write_w[:line]).to eql(10)
        expect(write_w[:fields].compact).to be_empty
        expect(populated_blocks(write_w).keys).to contain_exactly(:target, :value)
        expect(write_w[:blocks][:target][:reachable]).to be_nil
        expect(children(write_w, :target).size).to eq(1)

        expect(local_variable_target_node2[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node2[:line]).to eql(10)
        expect(local_variable_target_node2[:fields].compact.size).to eq(1)
        expect(local_variable_target_node2[:fields].fetch(:variable)).to eql(w_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node2)).to be_empty
        expect(write_w[:blocks][:value][:reachable]).to be_nil
        expect(children(write_w, :value).size).to eq(1)

        expect(constant_read_node5[:kind]).to eq(:constant_read)
        expect(constant_read_node5[:line]).to eql(10)
        expect(constant_read_node5[:fields].compact.size).to eq(4)
        expect(constant_read_node5[:fields].fetch(:name)).to eq(:Z)
        expect(constant_read_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node5[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node5)).to be_empty

        expect(foo_class[:kind]).to eq(:class)
        expect(foo_class[:line]).to eql(11)
        expect(foo_class[:fields].compact.size).to eq(1)
        expect(foo_class[:fields].fetch(:ancestors)).to eq(%i[Foo Object BasicObject])
        expect(populated_blocks(foo_class).keys).to contain_exactly(:constant_path, :body)
        expect(foo_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(foo_class, :constant_path).size).to eq(1)

        expect(constant_read_node6[:kind]).to eq(:constant_read)
        expect(constant_read_node6[:line]).to eql(11)
        expect(constant_read_node6[:fields].compact.size).to eq(2)
        expect(constant_read_node6[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node6[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node6)).to be_empty
        expect(children(foo_class, :body).size).to eq(1)

        expect(foo_class_scope[:kind]).to eq(:scope)
        expect(foo_class_scope[:line]).to eql(11)
        expect(foo_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(foo_class_scope).keys).to contain_exactly(:variables, :body)
        expect(foo_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(foo_class_scope, :variables).size).to eq(1)

        expect(self_definition2[:kind]).to eq(:variable_definition)
        expect(self_definition2[:line]).to be_nil
        expect(self_definition2[:fields].compact.size).to eq(2)
        expect(self_definition2[:fields].fetch(:name)).to eq(:self)
        expect(self_definition2[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(self_definition2)).to be_empty
        expect(children(foo_class_scope, :body).size).to eq(1)

        expect(singleton_class_node[:kind]).to eq(:singleton_class)
        expect(singleton_class_node[:line]).to eql(12)
        expect(singleton_class_node[:fields].compact).to be_empty
        expect(populated_blocks(singleton_class_node).keys).to contain_exactly(:expression, :body)
        expect(singleton_class_node[:blocks][:expression][:reachable]).to be_nil
        expect(children(singleton_class_node, :expression).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(12)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(self_definition2.fetch(:id))
        expect(populated_blocks(local_variable_read_node)).to be_empty
        expect(children(singleton_class_node, :body).size).to eq(1)

        expect(singleton_class_scope[:kind]).to eq(:scope)
        expect(singleton_class_scope[:line]).to eql(12)
        expect(singleton_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(singleton_class_scope).keys).to contain_exactly(:variables, :body)
        expect(singleton_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(singleton_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node2[:kind]).to eq(:variable_definition)
        expect(variable_definition_node2[:line]).to be_nil
        expect(variable_definition_node2[:fields].compact.size).to eq(2)
        expect(variable_definition_node2[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node2[:fields].fetch(:type)).to eq(:"#<Class:#<Class:Foo>>")
        expect(populated_blocks(variable_definition_node2)).to be_empty
        expect(children(singleton_class_scope, :body).size).to eq(2)

        expect(assignment3[:kind]).to eq(:write)
        expect(assignment3[:line]).to eql(13)
        expect(assignment3[:fields].compact).to be_empty
        expect(populated_blocks(assignment3).keys).to contain_exactly(:target, :value)
        expect(assignment3[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment3, :target).size).to eq(1)

        expect(constant_target_node3[:kind]).to eq(:constant_target)
        expect(constant_target_node3[:line]).to eql(13)
        expect(constant_target_node3[:fields].compact.size).to eq(3)
        expect(constant_target_node3[:fields].fetch(:name)).to eq(:C)
        expect(constant_target_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node3)).to be_empty
        expect(assignment3[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment3, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(13)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(c_method[:kind]).to eq(:method_definition)
        expect(c_method[:line]).to eql(14)
        expect(c_method[:fields].compact.size).to eq(4)
        expect(c_method[:fields].fetch(:name)).to eq(:c)
        expect(c_method[:fields].fetch(:kind)).to eq(:def)
        expect(c_method[:fields].fetch(:forwarding)).to be(false)
        expect(c_method[:fields].fetch(:return_variable)).to eql(return_value.fetch(:id))
        expect(populated_blocks(c_method).keys).to contain_exactly(:body)
        expect(c_method[:blocks][:body][:reachable]).to be_nil
        expect(children(c_method, :body).size).to eq(1)

        expect(c_method_scope[:kind]).to eq(:scope)
        expect(c_method_scope[:line]).to eql(14)
        expect(c_method_scope[:fields].compact).to be_empty
        expect(populated_blocks(c_method_scope).keys).to contain_exactly(:variables, :body)
        expect(c_method_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(c_method_scope, :variables).size).to eq(2)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(populated_blocks(variable_definition_node3)).to be_empty

        expect(return_value[:kind]).to eq(:variable_definition)
        expect(return_value[:line]).to be_nil
        expect(return_value[:fields].compact.size).to eq(1)
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty
        expect(c_method_scope[:blocks][:body][:reachable]).to be_nil
        expect(children(c_method_scope, :body).size).to eq(1)

        expect(constant_read_node7[:kind]).to eq(:constant_read)
        expect(constant_read_node7[:line]).to eql(14)
        expect(constant_read_node7[:fields].compact.size).to eq(4)
        expect(constant_read_node7[:fields].fetch(:name)).to eq(:C)
        expect(constant_read_node7[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node7[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node7[:fields].fetch(:owners)).to match([:"#<Class:Foo>"])
        expect(populated_blocks(constant_read_node7)).to be_empty

        expect(write_k[:kind]).to eq(:write)
        expect(write_k[:line]).to eql(17)
        expect(write_k[:fields].compact).to be_empty
        expect(populated_blocks(write_k).keys).to contain_exactly(:target, :value)
        expect(write_k[:blocks][:target][:reachable]).to be_nil
        expect(children(write_k, :target).size).to eq(1)

        expect(local_variable_target_node3[:kind]).to eq(:local_variable_target)
        expect(local_variable_target_node3[:line]).to eql(17)
        expect(local_variable_target_node3[:fields].compact.size).to eq(1)
        expect(local_variable_target_node3[:fields].fetch(:variable)).to eql(k_definition.fetch(:id))
        expect(populated_blocks(local_variable_target_node3)).to be_empty
        expect(children(write_k, :value).size).to eq(1)

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:line]).to eql(17)
        expect(call_node[:fields].compact.size).to eq(6)
        expect(call_node[:fields].fetch(:name)).to eq(:c)
        expect(call_node[:fields].fetch(:safe_navigation)).to be(false)
        expect(call_node[:fields].fetch(:forwarding)).to be(false)
        expect(call_node[:fields].fetch(:attribute_write)).to be(false)
        expect(call_node[:fields].fetch(:callee)).to eql(c_method.fetch(:id))
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(call_node).keys).to contain_exactly(:receiver)
        expect(call_node[:blocks][:receiver][:reachable]).to be_nil
        expect(children(call_node, :receiver).size).to eq(1)

        expect(constant_read_node8[:kind]).to eq(:constant_read)
        expect(constant_read_node8[:line]).to eql(17)
        expect(constant_read_node8[:fields].compact.size).to eq(4)
        expect(constant_read_node8[:fields].fetch(:name)).to eq(:Foo)
        expect(constant_read_node8[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node8[:fields].fetch(:type)).to eq(:"#<Class:Foo>")
        expect(constant_read_node8[:fields].fetch(:owners)).to match([:Object])
        expect(populated_blocks(constant_read_node8)).to be_empty
      end
    end

    context "with an or-assignment and an and-assignment to a constant that holds nil" do
      let(:source) { <<~RUBY }
        #{prelude}X = nil
        X ||= 4
        X &&= nil
      RUBY

      let(:or_write_node) { statements.fetch(3) }
      let(:and_write_node) { statements.fetch(4) }
      let(:constant_target_node) { children(or_write_node, :target).fetch(0) }
      let(:constant_target_node2) { children(and_write_node, :target).fetch(0) }

      it do
        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Int32?)

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:fields].fetch(:type)).to eq(:nil)
        expect(constant_target_node2[:fields].fetch(:type)).to eq(:Int32?)
      end
    end

    context "with an or-assignment of a class and an and-assignment of nil to the constant of the class" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
        end
        Foo ||= Foo
        Foo &&= nil
      RUBY

      let(:or_write_node) { statements.fetch(3) }
      let(:and_write_node) { statements.fetch(4) }

      it do
        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:fields].fetch(:type)).to eq(:nil)
      end
    end

    context "with a read and an assignment of constants through a method that returns a class or nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          A = 1
        end
        def foo(c) = c ? Foo : nil
        foo(true)::A
        foo(true)::B = 2
        Foo::B
      RUBY

      let(:constant_read_node) { statements.fetch(4) }
      let(:constant_target_node) { children(statements.fetch(5), :target).fetch(0) }
      let(:constant_read_node2) { statements.fetch(6) }

      it do
        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:fields].fetch(:owners)).to match([:Foo])
        expect(constant_read_node[:fields].fetch(:type)).to eq(:Int32)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Int32)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:fields].fetch(:owners)).to match([:Foo])
        expect(constant_read_node2[:fields].fetch(:type)).to eq(:Int32)
      end
    end

    context "with a rescue clause that names a constant that holds an exception class and then nil" do
      let(:source) { <<~RUBY }
        #{prelude}class Exception
          def initialize = nil
        end
        class StandardError < Exception
        end
        Caught = StandardError
        begin
          Primitive.raise_exception(StandardError)
        rescue Caught
          1
        end
        Caught = nil
      RUBY

      let(:begin_node) { statements.fetch(5) }
      let(:rescue_node) { children(begin_node, :rescue_clauses).fetch(0) }

      it do
        expect(rescue_node[:kind]).to eq(:rescue)
        expect(rescue_node[:fields].fetch(:exception_class)).to eq(:StandardError)
        expect(rescue_node[:blocks][:statements][:reachable]).to be(true)
      end
    end

    context "with an assignment of nil to the constant of a class between reads of the constant" do
      let(:source) { <<~RUBY }
        #{prelude}class Foo
          A = 1
          def self.a = 2
        end
        Foo::A
        Foo.a
        Foo = nil
        Foo ? 1 : 2
      RUBY

      let(:constant_read_node) { statements.fetch(3) }
      let(:constant_read_node2) { children(constant_read_node, :receiver).fetch(0) }
      let(:call_node) { statements.fetch(4) }
      let(:constant_read_node3) { children(call_node, :receiver).fetch(0) }
      let(:constant_target_node) { children(statements.fetch(5), :target).fetch(0) }
      let(:if_node) { statements.fetch(6) }
      let(:constant_read_node4) { children(if_node, :predicate).fetch(0) }

      it do
        expect(constant_read_node[:kind]).to eq(:constant_read)
        expect(constant_read_node[:fields].fetch(:owners)).to match([:Foo])
        expect(constant_read_node[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node2[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")

        expect(call_node[:kind]).to eq(:call)
        expect(call_node[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")

        expect(if_node[:kind]).to eq(:if)
        expect(if_node[:blocks][:statements][:reachable]).to be(true)
        expect(if_node[:blocks][:subsequent][:reachable]).to be(true)
        expect(constant_read_node4[:fields].fetch(:owners)).to match([:Object])
        expect(constant_read_node4[:fields].fetch(:type)).to eq(:"#<Class:Foo>?")
      end
    end

    context "with an or-assignment, an and-assignment and an operator assignment to constants of a class" do
      let(:source) { <<~RUBY }
        #{prelude}class Integer
          Primitive.native_def :+, function: :add, returns: Int, parameters: { self: Int, other: Int }
        end
        class Q2
          W ||= 5
          V = 1
          V &&= 2
          U = 1
          U += 3
        end
      RUBY

      let(:integer_class) { statements.fetch(2) }
      let(:integer_class_scope) { children(integer_class, :body).fetch(0) }
      let(:operator_method) { children(integer_class_scope, :body).fetch(0) }
      let(:operator_method_scope) { children(operator_method, :body).fetch(0) }
      let(:return_value) { children(operator_method_scope, :variables).fetch(2) }
      let(:other_definition) { children(operator_method_scope, :variables).fetch(1) }
      let(:q2_class) { statements.fetch(3) }
      let(:q2_class_scope) { children(q2_class, :body).fetch(0) }
      let(:or_write_node) { children(q2_class_scope, :body).fetch(0) }
      let(:assignment) { children(q2_class_scope, :body).fetch(1) }
      let(:and_write_node) { children(q2_class_scope, :body).fetch(2) }
      let(:assignment2) { children(q2_class_scope, :body).fetch(3) }
      let(:assignment3) { children(q2_class_scope, :body).fetch(4) }
      let(:operator_call) { children(assignment3, :value).fetch(0) }
      let(:constant_read_node) { children(integer_class, :constant_path).fetch(0) }
      let(:variable_definition_node) { children(integer_class_scope, :variables).fetch(0) }
      let(:parameter_node) { children(operator_method, :positional_parameters).fetch(0) }
      let(:variable_definition_node2) { children(operator_method_scope, :variables).fetch(0) }
      let(:constant_read_node2) { children(q2_class, :constant_path).fetch(0) }
      let(:variable_definition_node3) { children(q2_class_scope, :variables).fetch(0) }
      let(:constant_target_node) { children(or_write_node, :target).fetch(0) }
      let(:integer_node) { children(or_write_node, :value).fetch(0) }
      let(:constant_target_node2) { children(assignment, :target).fetch(0) }
      let(:integer_node2) { children(assignment, :value).fetch(0) }
      let(:constant_target_node3) { children(and_write_node, :target).fetch(0) }
      let(:integer_node3) { children(and_write_node, :value).fetch(0) }
      let(:constant_target_node4) { children(assignment2, :target).fetch(0) }
      let(:integer_node4) { children(assignment2, :value).fetch(0) }
      let(:constant_target_node5) { children(assignment3, :target).fetch(0) }
      let(:constant_read_node3) { children(operator_call, :receiver).fetch(0) }
      let(:argument_node) { children(operator_call, :arguments).fetch(0) }
      let(:integer_node5) { children(argument_node, :value).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(variable_definitions.size).to eq(1)

        expect(self_definition[:kind]).to eq(:variable_definition)
        expect(self_definition[:line]).to be_nil
        expect(self_definition[:fields].compact.size).to eq(2)
        expect(self_definition[:fields].fetch(:name)).to eq(:self)
        expect(self_definition[:fields].fetch(:type)).to eq(:Object)
        expect(populated_blocks(self_definition)).to be_empty
        expect(statements.drop(2).size).to eq(2)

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
        expect(children(integer_class_scope, :body).size).to eq(1)

        expect(operator_method[:kind]).to eq(:method_definition)
        expect(operator_method[:line]).to eql(6)
        expect(operator_method[:fields].compact.size).to eq(5)
        expect(operator_method[:fields].fetch(:name)).to eq(:+)
        expect(operator_method[:fields].fetch(:kind)).to eq(:native_def)
        expect(operator_method[:fields].fetch(:function)).to eq(:add)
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
        expect(populated_blocks(operator_method_scope).keys).to contain_exactly(:variables)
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
        expect(return_value[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(return_value)).to be_empty

        expect(q2_class[:kind]).to eq(:class)
        expect(q2_class[:line]).to eql(8)
        expect(q2_class[:fields].compact.size).to eq(2)
        expect(q2_class[:fields].fetch(:type)).to eq(:Int32)
        expect(q2_class[:fields].fetch(:ancestors)).to eq(%i[Q2 Object BasicObject])
        expect(populated_blocks(q2_class).keys).to contain_exactly(:constant_path, :body)
        expect(q2_class[:blocks][:constant_path][:reachable]).to be_nil
        expect(children(q2_class, :constant_path).size).to eq(1)

        expect(constant_read_node2[:kind]).to eq(:constant_read)
        expect(constant_read_node2[:line]).to eql(8)
        expect(constant_read_node2[:fields].compact.size).to eq(2)
        expect(constant_read_node2[:fields].fetch(:name)).to eq(:Q2)
        expect(constant_read_node2[:fields].fetch(:qualified)).to be(false)
        expect(populated_blocks(constant_read_node2)).to be_empty
        expect(children(q2_class, :body).size).to eq(1)

        expect(q2_class_scope[:kind]).to eq(:scope)
        expect(q2_class_scope[:line]).to eql(8)
        expect(q2_class_scope[:fields].compact).to be_empty
        expect(populated_blocks(q2_class_scope).keys).to contain_exactly(:variables, :body)
        expect(q2_class_scope[:blocks][:variables][:reachable]).to be_nil
        expect(children(q2_class_scope, :variables).size).to eq(1)

        expect(variable_definition_node3[:kind]).to eq(:variable_definition)
        expect(variable_definition_node3[:line]).to be_nil
        expect(variable_definition_node3[:fields].compact.size).to eq(2)
        expect(variable_definition_node3[:fields].fetch(:name)).to eq(:self)
        expect(variable_definition_node3[:fields].fetch(:type)).to eq(:"#<Class:Q2>")
        expect(populated_blocks(variable_definition_node3)).to be_empty
        expect(children(q2_class_scope, :body).size).to eq(5)

        expect(or_write_node[:kind]).to eq(:or_write)
        expect(or_write_node[:line]).to eql(9)
        expect(or_write_node[:fields].compact.size).to eq(1)
        expect(or_write_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(or_write_node).keys).to contain_exactly(:target, :value)
        expect(or_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(or_write_node, :target).size).to eq(1)

        expect(constant_target_node[:kind]).to eq(:constant_target)
        expect(constant_target_node[:line]).to eql(9)
        expect(constant_target_node[:fields].compact.size).to eq(4)
        expect(constant_target_node[:fields].fetch(:name)).to eq(:W)
        expect(constant_target_node[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_target_node[:fields].fetch(:owners)).to match([:Q2])
        expect(populated_blocks(constant_target_node)).to be_empty
        expect(or_write_node[:blocks][:value][:reachable]).to be(true)
        expect(children(or_write_node, :value).size).to eq(1)

        expect(integer_node[:kind]).to eq(:integer)
        expect(integer_node[:line]).to eql(9)
        expect(integer_node[:fields].compact.size).to eq(1)
        expect(integer_node[:fields].fetch(:value)).to eql(5)
        expect(populated_blocks(integer_node)).to be_empty

        expect(assignment[:kind]).to eq(:write)
        expect(assignment[:line]).to eql(10)
        expect(assignment[:fields].compact).to be_empty
        expect(populated_blocks(assignment).keys).to contain_exactly(:target, :value)
        expect(assignment[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment, :target).size).to eq(1)

        expect(constant_target_node2[:kind]).to eq(:constant_target)
        expect(constant_target_node2[:line]).to eql(10)
        expect(constant_target_node2[:fields].compact.size).to eq(3)
        expect(constant_target_node2[:fields].fetch(:name)).to eq(:V)
        expect(constant_target_node2[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node2[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node2)).to be_empty
        expect(assignment[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment, :value).size).to eq(1)

        expect(integer_node2[:kind]).to eq(:integer)
        expect(integer_node2[:line]).to eql(10)
        expect(integer_node2[:fields].compact.size).to eq(1)
        expect(integer_node2[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node2)).to be_empty

        expect(and_write_node[:kind]).to eq(:and_write)
        expect(and_write_node[:line]).to eql(11)
        expect(and_write_node[:fields].compact.size).to eq(1)
        expect(and_write_node[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(and_write_node).keys).to contain_exactly(:target, :value)
        expect(and_write_node[:blocks][:target][:reachable]).to be_nil
        expect(children(and_write_node, :target).size).to eq(1)

        expect(constant_target_node3[:kind]).to eq(:constant_target)
        expect(constant_target_node3[:line]).to eql(11)
        expect(constant_target_node3[:fields].compact.size).to eq(4)
        expect(constant_target_node3[:fields].fetch(:name)).to eq(:V)
        expect(constant_target_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_target_node3[:fields].fetch(:owners)).to match([:Q2])
        expect(populated_blocks(constant_target_node3)).to be_empty
        expect(and_write_node[:blocks][:value][:reachable]).to be(true)
        expect(children(and_write_node, :value).size).to eq(1)

        expect(integer_node3[:kind]).to eq(:integer)
        expect(integer_node3[:line]).to eql(11)
        expect(integer_node3[:fields].compact.size).to eq(1)
        expect(integer_node3[:fields].fetch(:value)).to eql(2)
        expect(populated_blocks(integer_node3)).to be_empty

        expect(assignment2[:kind]).to eq(:write)
        expect(assignment2[:line]).to eql(12)
        expect(assignment2[:fields].compact).to be_empty
        expect(populated_blocks(assignment2).keys).to contain_exactly(:target, :value)
        expect(assignment2[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment2, :target).size).to eq(1)

        expect(constant_target_node4[:kind]).to eq(:constant_target)
        expect(constant_target_node4[:line]).to eql(12)
        expect(constant_target_node4[:fields].compact.size).to eq(3)
        expect(constant_target_node4[:fields].fetch(:name)).to eq(:U)
        expect(constant_target_node4[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node4[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node4)).to be_empty
        expect(assignment2[:blocks][:value][:reachable]).to be_nil
        expect(children(assignment2, :value).size).to eq(1)

        expect(integer_node4[:kind]).to eq(:integer)
        expect(integer_node4[:line]).to eql(12)
        expect(integer_node4[:fields].compact.size).to eq(1)
        expect(integer_node4[:fields].fetch(:value)).to eql(1)
        expect(populated_blocks(integer_node4)).to be_empty

        expect(assignment3[:kind]).to eq(:write)
        expect(assignment3[:line]).to eql(13)
        expect(assignment3[:fields].compact).to be_empty
        expect(populated_blocks(assignment3).keys).to contain_exactly(:target, :value)
        expect(assignment3[:blocks][:target][:reachable]).to be_nil
        expect(children(assignment3, :target).size).to eq(1)

        expect(constant_target_node5[:kind]).to eq(:constant_target)
        expect(constant_target_node5[:line]).to eql(13)
        expect(constant_target_node5[:fields].compact.size).to eq(3)
        expect(constant_target_node5[:fields].fetch(:name)).to eq(:U)
        expect(constant_target_node5[:fields].fetch(:qualified)).to be(false)
        expect(constant_target_node5[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(constant_target_node5)).to be_empty
        expect(children(assignment3, :value).size).to eq(1)

        expect(operator_call[:kind]).to eq(:call)
        expect(operator_call[:line]).to eql(13)
        expect(operator_call[:fields].compact.size).to eq(6)
        expect(operator_call[:fields].fetch(:name)).to eq(:+)
        expect(operator_call[:fields].fetch(:safe_navigation)).to be(false)
        expect(operator_call[:fields].fetch(:forwarding)).to be(false)
        expect(operator_call[:fields].fetch(:attribute_write)).to be(false)
        expect(operator_call[:fields].fetch(:callee)).to eql(operator_method.fetch(:id))
        expect(operator_call[:fields].fetch(:type)).to eq(:Int32)
        expect(populated_blocks(operator_call).keys).to contain_exactly(:receiver, :arguments)
        expect(operator_call[:blocks][:receiver][:reachable]).to be_nil
        expect(children(operator_call, :receiver).size).to eq(1)

        expect(constant_read_node3[:kind]).to eq(:constant_read)
        expect(constant_read_node3[:line]).to eql(13)
        expect(constant_read_node3[:fields].compact.size).to eq(4)
        expect(constant_read_node3[:fields].fetch(:name)).to eq(:U)
        expect(constant_read_node3[:fields].fetch(:qualified)).to be(false)
        expect(constant_read_node3[:fields].fetch(:type)).to eq(:Int32)
        expect(constant_read_node3[:fields].fetch(:owners)).to match([:Q2])
        expect(populated_blocks(constant_read_node3)).to be_empty
        expect(operator_call[:blocks][:arguments][:reachable]).to be_nil
        expect(children(operator_call, :arguments).size).to eq(1)

        expect(argument_node[:kind]).to eq(:argument)
        expect(argument_node[:line]).to eql(13)
        expect(argument_node[:fields].compact.size).to eq(1)
        expect(argument_node[:fields].fetch(:parameter)).to eql(other_definition.fetch(:id))
        expect(populated_blocks(argument_node).keys).to contain_exactly(:value)
        expect(argument_node[:blocks][:value][:reachable]).to be_nil
        expect(children(argument_node, :value).size).to eq(1)

        expect(integer_node5[:kind]).to eq(:integer)
        expect(integer_node5[:line]).to eql(13)
        expect(integer_node5[:fields].compact.size).to eq(1)
        expect(integer_node5[:fields].fetch(:value)).to eql(3)
        expect(populated_blocks(integer_node5)).to be_empty
      end
    end
  end
end
