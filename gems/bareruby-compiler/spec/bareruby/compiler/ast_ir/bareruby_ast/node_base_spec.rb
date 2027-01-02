# frozen_string_literal: true

require "pp"
require "tmpdir"

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST::NodeBase do
  let(:ast) { BareRuby::Compiler::ASTIR::BareRubyAST }
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { BareRuby::Compiler::ASTIR::BareRubyAST::Span.new(path: "main.rb", **coordinates) }
  let(:parent) { described_class.new(span:) }
  let(:terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(parent, :body) }
  let(:first_node) { described_class.new(span:) }
  let(:second_node) { described_class.new(span:) }
  let(:third_node) { described_class.new(span:) }
  let(:new_node) { described_class.new(span:) }
  let(:names) { { name: :m, kind: :def, function: nil, namespace: nil } }
  let(:method_definition) { ast::MethodDefinitionNode.new(span:, **names, forwarding: false, return_variable: nil) }

  before { parent.sub_code_blocks[:body] = terminal_node }

  def chain_by_after(terminal_node)
    nodes = []
    node = terminal_node.after
    until node.equal?(terminal_node)
      nodes << node
      node = node.after
    end
    nodes
  end

  def chain_by_before(terminal_node)
    nodes = []
    node = terminal_node.before
    until node.equal?(terminal_node)
      nodes.unshift(node)
      node = node.before
    end
    nodes
  end

  describe ".new" do
    subject(:node) { described_class.new(span:) }

    it { expect(node.span).to equal(span) }
    it { expect(node.parent).to be_nil }
    it { expect(node.sub_code_block_name).to be_nil }
    it { expect(node.before).to be_nil }
    it { expect(node.after).to be_nil }
    it { expect(node.sub_code_blocks).to be_empty }
  end

  describe "#terminal?" do
    subject { new_node.terminal? }

    it { is_expected.to be(false) }
  end

  describe "#inspect" do
    subject { node.inspect }

    around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

    let(:brast) { BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST.new(compile_context("main.rb")).run.result }
    let(:source) { <<~RUBY }
      value = 1
      if value
        value = 2
      end
    RUBY

    before { File.write("main.rb", source) }

    context "with a node that has a start line" do
      let(:node) { brast.root.programs.first.scope.first.body.last }

      it { is_expected.to eq("#<BareRubyAST::IfNode line 2>") }
    end

    context "with a node that has no start line" do
      let(:node) { brast.root }

      it { is_expected.to eq("#<BareRubyAST::RootNode>") }
    end
  end

  describe "#pretty_print" do
    subject { PP.pp(node, +"") }

    context "with a node in the tree" do
      let(:node) { ast::IfNode.new(span:) }

      before { terminal_node.insert_before(node) }

      it { is_expected.to eq("#<BareRubyAST::IfNode line 1>\n") }
    end
  end

  describe "Hash#fetch with a node" do
    subject(:fetched) { {}.compare_by_identity.fetch(node) }

    context "without the node in the Hash" do
      let(:node) { ast::IfNode.new(span:) }

      before { terminal_node.insert_before(node) }

      it { expect { fetched }.to raise_error(KeyError, /#<BareRubyAST::IfNode line 1>/) }
    end
  end

  describe "#each_descendant" do
    subject(:returned) { parent.each_descendant(&block) }

    let(:other_terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(parent, :value) }
    let(:child_terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(first_node, :body) }

    before do
      parent.sub_code_blocks[:value] = other_terminal_node
      first_node.sub_code_blocks[:body] = child_terminal_node
      [first_node, second_node].each { terminal_node.insert_before(it) }
      child_terminal_node.insert_before(third_node)
      other_terminal_node.insert_before(new_node)
    end

    context "without a block" do
      let(:block) { nil }

      it { is_expected.to be_an(Enumerator) }
      it { expect(returned.to_a).to match([first_node, third_node, second_node, new_node]) }
    end

    context "with a block" do
      let(:block) { :itself.to_proc }

      it { is_expected.to equal(parent) }
    end

    context "when the block detaches the node" do
      let(:visited) { [] }
      let(:block) { ->(node) { visited << node.detach } }

      before { returned }

      it { expect(visited).to match([first_node, third_node, second_node, new_node]) }
    end
  end

  describe "#each_ancestor" do
    subject(:returned) { second_node.each_ancestor(&block) }

    let(:child_terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(first_node, :body) }

    before do
      terminal_node.insert_before(first_node)
      child_terminal_node.insert_before(second_node)
    end

    context "without a block" do
      let(:block) { nil }

      it { is_expected.to be_an(Enumerator) }
      it { expect(returned.to_a).to match([first_node, parent]) }
    end

    context "with a block" do
      let(:block) { :itself.to_proc }

      it { is_expected.to equal(second_node) }
    end
  end

  describe "#inside?" do
    subject { second_node.inside?(ancestor) }

    let(:child_terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(first_node, :body) }

    before do
      [first_node, third_node].each { terminal_node.insert_before(it) }
      child_terminal_node.insert_before(second_node)
    end

    context "with the node itself" do
      let(:ancestor) { second_node }

      it { is_expected.to be(true) }
    end

    context "with the parent of its parent" do
      let(:ancestor) { parent }

      it { is_expected.to be(true) }
    end

    context "with a node beside its parent" do
      let(:ancestor) { third_node }

      it { is_expected.to be(false) }
    end
  end

  describe "#enclosing_self_variable" do
    subject { new_node.enclosing_self_variable }

    let(:scope) { ast::ScopeNode.new(span:) }
    let(:self_variable) { ast::VariableDefinitionNode.new(span:, name: :self) }
    let(:method_scope) { ast::ScopeNode.new(span:) }
    let(:method_self_variable) { ast::VariableDefinitionNode.new(span:, name: :self) }

    before do
      scope.variables.insert_before(self_variable)
      method_scope.variables.insert_before(method_self_variable)
      method_definition.body.insert_before(method_scope)
      scope.body.insert_before(method_definition)
    end

    context "with a node in the scope of a program" do
      before { scope.body.insert_before(new_node) }

      it { is_expected.to equal(self_variable) }
    end

    context "with a node in the body of a method" do
      before { method_scope.body.insert_before(new_node) }

      it { is_expected.to equal(method_self_variable) }
    end

    context "with a node in the scope of a block" do
      let(:block_scope) { ast::ScopeNode.new(span:) }

      before do
        block_scope.variables.insert_before(ast::VariableDefinitionNode.new(span:, name: :x))
        block_scope.body.insert_before(new_node)
        method_scope.body.insert_before(block_scope)
      end

      it { is_expected.to equal(method_self_variable) }
    end

    context "with the default value of a parameter" do
      let(:parameter) { ast::ParameterNode.new(span:, variable: nil) }

      before do
        parameter.value.insert_before(new_node)
        method_definition.positional_parameters.insert_before(parameter)
      end

      it { is_expected.to equal(method_self_variable) }
    end

    context "with the receiver of a method definition" do
      before { method_definition.receiver.insert_before(new_node) }

      it { is_expected.to equal(self_variable) }
    end
  end

  describe "#loop?" do
    subject { node.loop? }

    context "with a WhileNode" do
      let(:node) { ast::WhileNode.new(span:, begin_modifier: false) }

      it { is_expected.to be(true) }
    end

    context "with a UntilNode" do
      let(:node) { ast::UntilNode.new(span:, begin_modifier: false) }

      it { is_expected.to be(true) }
    end

    context "with a ForNode" do
      let(:node) { ast::ForNode.new(span:, variable: nil) }

      it { is_expected.to be(false) }
    end
  end

  describe "#class_definition?" do
    subject { node.class_definition? }

    context "with a ClassNode" do
      let(:node) { ast::ClassNode.new(span:) }

      it { is_expected.to be(true) }
    end

    context "with a ModuleNode" do
      let(:node) { ast::ModuleNode.new(span:) }

      it { is_expected.to be(true) }
    end

    context "with a SingletonClassNode" do
      let(:node) { ast::SingletonClassNode.new(span:) }

      it { is_expected.to be(true) }
    end

    context "with a MethodDefinitionNode" do
      let(:node) { method_definition }

      it { is_expected.to be(false) }
    end
  end

  describe "#frame?" do
    subject { node.frame? }

    context "with a MethodDefinitionNode" do
      let(:node) { method_definition }

      it { is_expected.to be(true) }
    end

    context "with a BlockNode" do
      let(:node) { ast::BlockNode.new(span:, trailing_comma: false, return_variable: nil) }

      it { is_expected.to be(true) }
    end

    context "with a LambdaNode" do
      let(:node) { ast::LambdaNode.new(span:, return_variable: nil) }

      it { is_expected.to be(true) }
    end

    context "with a ClassNode" do
      let(:node) { ast::ClassNode.new(span:) }

      it { is_expected.to be(false) }
    end
  end

  describe "#block_literal?" do
    subject { node.block_literal? }

    context "with a BlockNode" do
      let(:node) { ast::BlockNode.new(span:, trailing_comma: false, return_variable: nil) }

      it { is_expected.to be(true) }
    end

    context "with a LambdaNode" do
      let(:node) { ast::LambdaNode.new(span:, return_variable: nil) }

      it { is_expected.to be(true) }
    end

    context "with a MethodDefinitionNode" do
      let(:node) { method_definition }

      it { is_expected.to be(false) }
    end
  end

  describe "#block_call?" do
    subject { node.block_call? }

    context "with a YieldNode" do
      let(:node) { ast::YieldNode.new(span:, block_parameter: nil) }

      it { is_expected.to be(true) }
    end

    context "with a ProcCallNode" do
      let(:node) { ast::ProcCallNode.new(span:, forwarding: false) }

      it { is_expected.to be(true) }
    end

    context "with a SuperNode" do
      let(:node) { ast::SuperNode.new(span:, forwarding: false) }

      it { is_expected.to be(false) }
    end
  end

  describe "#insert_after" do
    context "when the receiver is the terminal node of an empty sub code block" do
      before { terminal_node.insert_after(new_node) }

      it { expect(chain_by_after(terminal_node)).to match([new_node]) }
      it { expect(chain_by_before(terminal_node)).to match([new_node]) }
      it { expect(new_node.parent).to equal(parent) }
      it { expect(new_node.sub_code_block_name).to eq(:body) }
      it { expect(parent.sub_code_blocks).to match(body: terminal_node) }
    end

    context "when the receiver is the terminal node of a sub code block with a node" do
      before do
        terminal_node.insert_after(first_node)
        terminal_node.insert_after(new_node)
      end

      it { expect(chain_by_after(terminal_node)).to match([new_node, first_node]) }
      it { expect(chain_by_before(terminal_node)).to match([new_node, first_node]) }
      it { expect(parent.sub_code_blocks).to match(body: terminal_node) }
    end

    context "when the receiver is a node followed by another node" do
      before do
        terminal_node.insert_before(first_node)
        terminal_node.insert_before(second_node)
        first_node.insert_after(new_node)
      end

      it { expect(chain_by_after(terminal_node)).to match([first_node, new_node, second_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, new_node, second_node]) }
      it { expect(new_node.parent).to equal(parent) }
      it { expect(new_node.sub_code_block_name).to eq(:body) }
    end
  end

  describe "#insert_before" do
    context "when the receiver is the terminal node of an empty sub code block" do
      before { terminal_node.insert_before(new_node) }

      it { expect(chain_by_after(terminal_node)).to match([new_node]) }
      it { expect(chain_by_before(terminal_node)).to match([new_node]) }
      it { expect(new_node.parent).to equal(parent) }
      it { expect(new_node.sub_code_block_name).to eq(:body) }
      it { expect(parent.sub_code_blocks).to match(body: terminal_node) }
    end

    context "when the receiver is the terminal node of a sub code block with a node" do
      before do
        terminal_node.insert_before(first_node)
        terminal_node.insert_before(new_node)
      end

      it { expect(chain_by_after(terminal_node)).to match([first_node, new_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, new_node]) }
      it { expect(parent.sub_code_blocks).to match(body: terminal_node) }
    end

    context "when the receiver is a node preceded by another node" do
      before do
        terminal_node.insert_before(first_node)
        terminal_node.insert_before(second_node)
        second_node.insert_before(new_node)
      end

      it { expect(chain_by_after(terminal_node)).to match([first_node, new_node, second_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, new_node, second_node]) }
      it { expect(new_node.parent).to equal(parent) }
      it { expect(new_node.sub_code_block_name).to eq(:body) }
    end
  end

  describe "#detach" do
    subject { second_node.detach }

    before { [first_node, second_node, third_node].each { terminal_node.insert_before(it) } }

    it { is_expected.to equal(second_node) }

    context "when the middle node of three is detached" do
      before { second_node.detach }

      it { expect(chain_by_after(terminal_node)).to match([first_node, third_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, third_node]) }
      it { expect(second_node.parent).to be_nil }
      it { expect(second_node.sub_code_block_name).to be_nil }
      it { expect(second_node.before).to be_nil }
      it { expect(second_node.after).to be_nil }
    end

    context "when the detached node is inserted into another sub code block" do
      let(:other_parent) { described_class.new(span:) }
      let(:other_terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(other_parent, :value) }

      before { other_terminal_node.insert_before(second_node.detach) }

      it { expect(chain_by_after(other_terminal_node)).to match([second_node]) }
      it { expect(chain_by_before(other_terminal_node)).to match([second_node]) }
      it { expect(second_node.parent).to equal(other_parent) }
      it { expect(second_node.sub_code_block_name).to eq(:value) }
    end
  end

  describe "#delete" do
    subject { second_node.delete }

    before { [first_node, second_node, third_node].each { terminal_node.insert_before(it) } }

    it { is_expected.to be_nil }

    context "when the middle node of three is deleted" do
      before { second_node.delete }

      it { expect(chain_by_after(terminal_node)).to match([first_node, third_node]) }
      it { expect(chain_by_before(terminal_node)).to match([first_node, third_node]) }
      it { expect(second_node.parent).to be_nil }
      it { expect(second_node.sub_code_block_name).to be_nil }
      it { expect(second_node.before).to be_nil }
      it { expect(second_node.after).to be_nil }
    end
  end

  describe "#replace" do
    before do
      [first_node, second_node, third_node].each { terminal_node.insert_before(it) }
      second_node.replace(new_node)
    end

    it { expect(chain_by_after(terminal_node)).to match([first_node, new_node, third_node]) }
    it { expect(chain_by_before(terminal_node)).to match([first_node, new_node, third_node]) }
    it { expect(new_node.parent).to equal(parent) }
    it { expect(new_node.sub_code_block_name).to eq(:body) }
    it { expect(second_node.parent).to be_nil }
    it { expect(second_node.sub_code_block_name).to be_nil }
    it { expect(second_node.before).to be_nil }
    it { expect(second_node.after).to be_nil }
  end

  describe "#duplicate" do
    subject(:copy) { parent.duplicate }

    let(:child_terminal_node) { BareRuby::Compiler::ASTIR::BareRubyAST::SubCodeBlockTerminalNode.new(first_node, :value) }
    let(:copied_nodes) { chain_by_after(copy.sub_code_blocks[:body]) }
    let(:copied_children) { chain_by_after(copied_nodes.first.sub_code_blocks[:value]) }

    before do
      first_node.sub_code_blocks[:value] = child_terminal_node
      child_terminal_node.insert_before(third_node)
      [first_node, second_node].each { terminal_node.insert_before(it) }
    end

    it { expect(copy).not_to equal(parent) }
    it { expect(copy.span).to equal(span) }
    it { expect(copy.sub_code_blocks.keys).to eq([:body]) }
    it { expect(copy.sub_code_blocks[:body]).not_to equal(terminal_node) }
    it { expect(copied_nodes.size).to eq(2) }
    it { expect(copied_nodes).not_to include(first_node, second_node) }
    it { expect(copied_nodes.map(&:parent)).to all(equal(copy)) }
    it { expect(copied_children.size).to eq(1) }
    it { expect(copied_children).not_to include(third_node) }
    it { expect(copied_children.map(&:parent)).to all(equal(copied_nodes.first)) }
    it { expect(chain_by_after(terminal_node)).to match([first_node, second_node]) }
    it { expect(chain_by_after(child_terminal_node)).to match([third_node]) }

    context "when the duplicated node is in a sub code block" do
      subject(:copy) { first_node.duplicate }

      it { expect(copy.parent).to be_nil }
      it { expect(copy.sub_code_block_name).to be_nil }
      it { expect(copy.before).to be_nil }
      it { expect(copy.after).to be_nil }
      it { expect(first_node.parent).to equal(parent) }
    end

    context "when a sub code block is marked not reachable" do
      let(:if_node) { BareRuby::Compiler::ASTIR::BareRubyAST::IfNode.new(span:) }

      before do
        if_node.statements.reachable = false
        parent.sub_code_blocks[:body].insert_before(if_node)
      end

      it { expect(copy.sub_code_blocks[:body].before.statements.reachable).to be(false) }
    end

    context "when a sub code block restores the position of the stack" do
      let(:if_node) { BareRuby::Compiler::ASTIR::BareRubyAST::IfNode.new(span:) }

      before do
        if_node.statements.restores_stack_position = true
        parent.sub_code_blocks[:body].insert_before(if_node)
      end

      it { expect(copy.sub_code_blocks[:body].before.statements.restores_stack_position).to be(true) }
    end

    context "when a sub code block keeps the position of the exception region" do
      let(:if_node) { BareRuby::Compiler::ASTIR::BareRubyAST::IfNode.new(span:) }

      before do
        if_node.statements.keeps_exception_region = true
        parent.sub_code_blocks[:body].insert_before(if_node)
      end

      it { expect(copy.sub_code_blocks[:body].before.statements.keeps_exception_region).to be(true) }
    end

    context "when a node refers to a node outside the duplicated node" do
      let(:referencing) { ast::ReturnNode.new(span:, target: new_node) }

      before { terminal_node.insert_before(referencing) }

      it { expect(copied_nodes.last.target).to equal(new_node) }
    end

    context "when a node refers to a later node in the duplicated node" do
      let(:referenced) { described_class.new(span:) }
      let(:copied_referencing) { copied_nodes[-2] }
      let(:copied_referenced) { copied_nodes[-1] }

      before { [referencing, referenced].each { terminal_node.insert_before(it) } }

      context "with the variable of a LocalVariableReadNode" do
        let(:referencing) { ast::LocalVariableReadNode.new(span:, variable: referenced) }

        it { expect(copied_referencing.variable).to equal(copied_referenced) }
      end

      context "with the variable of a LocalVariableTargetNode" do
        let(:referencing) { ast::LocalVariableTargetNode.new(span:, variable: referenced) }

        it { expect(copied_referencing.variable).to equal(copied_referenced) }
      end

      context "with the variable of a ParameterNode" do
        let(:referencing) { ast::ParameterNode.new(span:, variable: referenced) }

        it { expect(copied_referencing.variable).to equal(copied_referenced) }
      end

      context "with the variable of a RescueNode" do
        let(:referencing) { ast::RescueNode.new(span:, variable: referenced) }

        it { expect(copied_referencing.variable).to equal(copied_referenced) }
      end

      context "with the return variable of a MethodDefinitionNode" do
        let(:referencing) do
          ast::MethodDefinitionNode.new(
            span:, name: :m, kind: :def, function: nil, namespace: nil, forwarding: false, return_variable: referenced
          )
        end

        it { expect(copied_referencing.return_variable).to equal(copied_referenced) }
      end

      context "with the return variable of a BlockNode" do
        let(:referencing) { ast::BlockNode.new(span:, trailing_comma: false, return_variable: referenced) }

        it { expect(copied_referencing.return_variable).to equal(copied_referenced) }
      end

      context "with the return variable of a LambdaNode" do
        let(:referencing) { ast::LambdaNode.new(span:, return_variable: referenced) }

        it { expect(copied_referencing.return_variable).to equal(copied_referenced) }
      end

      context "with the target of a BreakNode" do
        let(:referencing) { ast::BreakNode.new(span:, target: referenced) }

        it { expect(copied_referencing.target).to equal(copied_referenced) }
      end

      context "with the target of a NextNode" do
        let(:referencing) { ast::NextNode.new(span:, target: referenced) }

        it { expect(copied_referencing.target).to equal(copied_referenced) }
      end

      context "with the target of a ReturnNode" do
        let(:referencing) { ast::ReturnNode.new(span:, target: referenced) }

        it { expect(copied_referencing.target).to equal(copied_referenced) }
      end

      context "with the target of a RetryNode" do
        let(:referencing) { ast::RetryNode.new(span:, target: referenced) }

        it { expect(copied_referencing.target).to equal(copied_referenced) }
      end

      context "with the block parameter of a YieldNode" do
        let(:referencing) { ast::YieldNode.new(span:, block_parameter: referenced) }

        it { expect(copied_referencing.block_parameter).to equal(copied_referenced) }
      end

      context "with the callees of a YieldNode" do
        let(:referencing) { ast::YieldNode.new(span:, block_parameter: nil).tap { it.callees = [referenced] } }

        it { expect(copied_referencing.callees).to match([equal(copied_referenced)]) }
      end

      context "with the callees of a ProcCallNode" do
        let(:referencing) { ast::ProcCallNode.new(span:, forwarding: false).tap { it.callees = [referenced] } }

        it { expect(copied_referencing.callees).to match([equal(copied_referenced)]) }
      end

      context "with the variable of a ForNode" do
        let(:referencing) { ast::ForNode.new(span:, variable: referenced) }

        it { expect(copied_referencing.variable).to equal(copied_referenced) }
      end

      context "with the each callee of a ForNode" do
        let(:referencing) { ast::ForNode.new(span:, variable: nil).tap { it.each_callee = referenced } }

        it { expect(copied_referencing.each_callee).to equal(copied_referenced) }
      end

      context "with the callee of a CallNode" do
        let(:call_attributes) { { span:, name: :m, safe_navigation: false, forwarding: false, attribute_write: false } }
        let(:call) { ast::CallNode.new(**call_attributes) }
        let(:referencing) { call.tap { it.callee = referenced } }

        it { expect(copied_referencing.callee).to equal(copied_referenced) }
      end

      context "with the nil callee of a CallNode" do
        let(:call_attributes) { { span:, name: :m, safe_navigation: false, forwarding: false, attribute_write: false } }
        let(:call) { ast::CallNode.new(**call_attributes) }
        let(:referencing) { call.tap { it.nil_callee = referenced } }

        it { expect(copied_referencing.nil_callee).to equal(copied_referenced) }
      end

      context "with the callee of a NilArgumentPathNode" do
        let(:referencing) { ast::NilArgumentPathNode.new(span:, nil_arguments: [0], callee: referenced) }

        it { expect(copied_referencing.callee).to equal(copied_referenced) }
      end

      context "with the callee of a SuperNode" do
        let(:referencing) { ast::SuperNode.new(span:, forwarding: false).tap { it.callee = referenced } }

        it { expect(copied_referencing.callee).to equal(copied_referenced) }
      end

      context "with the callee of a NewInstanceNode" do
        let(:referencing) { ast::NewInstanceNode.new(span:, forwarding: true).tap { it.callee = referenced } }

        it { expect(copied_referencing.callee).to equal(copied_referenced) }
      end

      context "with the region of an ArrayNode" do
        let(:referencing) { ast::ArrayNode.new(span:).tap { it.region = referenced } }

        it { expect(copied_referencing.region).to equal(copied_referenced) }
      end

      context "with the region of a RangeNode" do
        let(:referencing) { ast::RangeNode.new(span:, exclude_end: false).tap { it.region = referenced } }

        it { expect(copied_referencing.region).to equal(copied_referenced) }
      end

      context "with the region of a NewInstanceNode" do
        let(:referencing) { ast::NewInstanceNode.new(span:, forwarding: true).tap { it.region = referenced } }

        it { expect(copied_referencing.region).to equal(copied_referenced) }
      end

      context "with the region of a RaiseExceptionNode" do
        let(:referencing) { ast::RaiseExceptionNode.new(span:, forwarding: false).tap { it.region = referenced } }

        it { expect(copied_referencing.region).to equal(copied_referenced) }
      end

      context "with the received region of a RaiseExceptionNode" do
        let(:raise_node) { ast::RaiseExceptionNode.new(span:, forwarding: false) }
        let(:referencing) { raise_node.tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the parameter of a RegionArgumentNode" do
        let(:referencing) { ast::RegionArgumentNode.new(span:, parameter: referenced, region: nil) }

        it { expect(copied_referencing.parameter).to equal(copied_referenced) }
      end

      context "with the region of a RegionArgumentNode" do
        let(:referencing) { ast::RegionArgumentNode.new(span:, parameter: nil, region: referenced) }

        it { expect(copied_referencing.region).to equal(copied_referenced) }
      end

      context "with the region that a CallNode receives" do
        let(:flags) { { safe_navigation: false, forwarding: false, attribute_write: false } }
        let(:referencing) { ast::CallNode.new(span:, name: :make, **flags).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a SuperNode receives" do
        let(:referencing) { ast::SuperNode.new(span:, forwarding: false).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a NewInstanceNode receives" do
        let(:referencing) { ast::NewInstanceNode.new(span:, forwarding: true).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the callee of a FailureNode" do
        let(:referencing) { ast::FailureNode.new(span:, callee: referenced) }

        it { expect(copied_referencing.callee).to equal(copied_referenced) }
      end

      context "with the region that a FailureNode receives" do
        let(:referencing) { ast::FailureNode.new(span:, callee: nil).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region of an InterpolatedStringNode" do
        let(:referencing) { ast::InterpolatedStringNode.new(span:).tap { it.region = referenced } }

        it { expect(copied_referencing.region).to equal(copied_referenced) }
      end

      context "with the region that an EmbeddedStatementsNode receives" do
        let(:referencing) { ast::EmbeddedStatementsNode.new(span:).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a WhileNode receives" do
        let(:referencing) { ast::WhileNode.new(span:, begin_modifier: false).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a WhileNode moves" do
        let(:moved_region) { ast::MovedRegionNode.new(span:, region: referenced, destinations: []) }
        let(:loop_node) { ast::WhileNode.new(span:, begin_modifier: false) }
        let(:referencing) { loop_node.tap { it.moved_regions.insert_before(moved_region) } }

        it { expect(copied_referencing.moved_regions.after.region).to equal(copied_referenced) }
      end

      context "with the region that a UntilNode receives" do
        let(:referencing) { ast::UntilNode.new(span:, begin_modifier: false).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a UntilNode moves" do
        let(:moved_region) { ast::MovedRegionNode.new(span:, region: referenced, destinations: []) }
        let(:loop_node) { ast::UntilNode.new(span:, begin_modifier: false) }
        let(:referencing) { loop_node.tap { it.moved_regions.insert_before(moved_region) } }

        it { expect(copied_referencing.moved_regions.after.region).to equal(copied_referenced) }
      end

      context "with the region that a ForNode receives" do
        let(:referencing) { ast::ForNode.new(span:, variable: nil).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a ForNode moves" do
        let(:moved_region) { ast::MovedRegionNode.new(span:, region: referenced, destinations: []) }
        let(:loop_node) { ast::ForNode.new(span:, variable: nil) }
        let(:referencing) { loop_node.tap { it.moved_regions.insert_before(moved_region) } }

        it { expect(copied_referencing.moved_regions.after.region).to equal(copied_referenced) }
      end

      context "with the region that a BeginNode receives" do
        let(:referencing) { ast::BeginNode.new(span:, else_present: false).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a BeginNode moves" do
        let(:moved_region) { ast::MovedRegionNode.new(span:, region: referenced, destinations: []) }
        let(:loop_node) { ast::BeginNode.new(span:, else_present: false) }
        let(:referencing) { loop_node.tap { it.moved_regions.insert_before(moved_region) } }

        it { expect(copied_referencing.moved_regions.after.region).to equal(copied_referenced) }
      end

      context "with the region of a MovedRegionNode" do
        let(:referencing) { ast::MovedRegionNode.new(span:, region: referenced, destinations: []) }

        it { expect(copied_referencing.region).to equal(copied_referenced) }
      end

      context "with the destinations of a MovedRegionNode" do
        let(:referencing) { ast::MovedRegionNode.new(span:, region: nil, destinations: [referenced]) }

        it { expect(copied_referencing.destinations).to match([equal(copied_referenced)]) }
      end

      context "with the stale variables of a MovedRegionNode" do
        let(:moved_region) { ast::MovedRegionNode.new(span:, region: nil, destinations: []) }
        let(:referencing) { moved_region.tap { it.stale_variables.push(referenced) } }

        it { expect(copied_referencing.stale_variables).to match([equal(copied_referenced)]) }
      end

      context "with the region that a YieldNode receives" do
        let(:referencing) { ast::YieldNode.new(span:, block_parameter: nil).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a YieldNode passes" do
        let(:region_argument) { ast::RegionArgumentNode.new(span:, parameter: nil, region: referenced) }
        let(:call) { ast::YieldNode.new(span:, block_parameter: nil) }
        let(:referencing) { call.tap { it.region_arguments.insert_before(region_argument) } }

        it { expect(copied_referencing.region_arguments.after.region).to equal(copied_referenced) }
      end

      context "with the region that a ProcCallNode receives" do
        let(:referencing) { ast::ProcCallNode.new(span:, forwarding: false).tap { it.received_region = referenced } }

        it { expect(copied_referencing.received_region).to equal(copied_referenced) }
      end

      context "with the region that a ProcCallNode passes" do
        let(:region_argument) { ast::RegionArgumentNode.new(span:, parameter: nil, region: referenced) }
        let(:call) { ast::ProcCallNode.new(span:, forwarding: false) }
        let(:referencing) { call.tap { it.region_arguments.insert_before(region_argument) } }

        it { expect(copied_referencing.region_arguments.after.region).to equal(copied_referenced) }
      end

      context "with the region that a BlockNode moves" do
        let(:moved_region) { ast::MovedRegionNode.new(span:, region: referenced, destinations: []) }
        let(:literal) { ast::BlockNode.new(span:, trailing_comma: false, return_variable: nil) }
        let(:referencing) { literal.tap { it.moved_regions.insert_before(moved_region) } }

        it { expect(copied_referencing.moved_regions.after.region).to equal(copied_referenced) }
      end

      context "with the region that a LambdaNode moves" do
        let(:moved_region) { ast::MovedRegionNode.new(span:, region: referenced, destinations: []) }
        let(:literal) { ast::LambdaNode.new(span:, return_variable: nil) }
        let(:referencing) { literal.tap { it.moved_regions.insert_before(moved_region) } }

        it { expect(copied_referencing.moved_regions.after.region).to equal(copied_referenced) }
      end

      context "with the variables of an EnvironmentNode" do
        let(:referencing) { ast::EnvironmentNode.new(span:, variables: [referenced]) }

        it { expect(copied_referencing.variables).to match([equal(copied_referenced)]) }
      end

      context "with the environment around an EnvironmentNode" do
        let(:referencing) { ast::EnvironmentNode.new(span:, variables: []).tap { it.outer = referenced } }

        it { expect(copied_referencing.outer).to equal(copied_referenced) }
      end

      context "with the regions of an EnvironmentNode" do
        let(:referencing) { ast::EnvironmentNode.new(span:, variables: []).tap { it.regions = [referenced] } }

        it { expect(copied_referencing.regions).to match([equal(copied_referenced)]) }
      end

      context "with the environment of a BlockNode" do
        let(:block) { ast::BlockNode.new(span:, trailing_comma: false, return_variable: nil) }
        let(:referencing) { block.tap { it.environment = referenced } }

        it { expect(copied_referencing.environment).to equal(copied_referenced) }
      end

      context "with the environment of a LambdaNode" do
        let(:referencing) { ast::LambdaNode.new(span:, return_variable: nil).tap { it.environment = referenced } }

        it { expect(copied_referencing.environment).to equal(copied_referenced) }
      end

      context "with the variable that the base of a RegionHolderNode reads" do
        let(:read) { ast::LocalVariableReadNode.new(span:, variable: referenced) }
        let(:referencing) { ast::RegionHolderNode.new(span:, path: [:@last]).tap { it.base.insert_before(read) } }

        it { expect(copied_referencing.base.after.variable).to equal(copied_referenced) }
        it { expect(copied_referencing.path).to eq([:@last]) }
      end

      context "with the parameter of an ArgumentNode" do
        let(:referencing) { ast::ArgumentNode.new(span:, name: nil).tap { it.parameter = referenced } }

        it { expect(copied_referencing.parameter).to equal(copied_referenced) }
      end

      context "with the running variable of a BreakNode" do
        let(:referencing) { ast::BreakNode.new(span:, target: nil).tap { it.running_variable = referenced } }

        it { expect(copied_referencing.running_variable).to equal(copied_referenced) }
      end

      context "with the running variable of a ReturnNode" do
        let(:referencing) { ast::ReturnNode.new(span:, target: nil).tap { it.running_variable = referenced } }

        it { expect(copied_referencing.running_variable).to equal(copied_referenced) }
      end
    end
  end
end
