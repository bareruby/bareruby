# frozen_string_literal: true

require "pp"

RSpec.describe BareRuby::Compiler::ASTIR::BareRubyAST do
  let(:brast) { described_class.new }
  let(:path) { "main.rb" }
  let(:coordinates) { { start_offset: 0, end_offset: 1, start_line: 1, end_line: 1, start_column: 0, end_column: 1 } }
  let(:span) { described_class::Span.new(path:, **coordinates) }
  let(:first_program) { described_class::ProgramNode.new(span:, path: "a.rb") }
  let(:second_program) { described_class::ProgramNode.new(span:, path: "b.rb") }

  def with_children(node, **sub_code_blocks)
    sub_code_blocks.each { |name, children| children.each { node.sub_code_blocks.fetch(name).insert_before(it) } }
    node
  end

  describe "#root" do
    subject(:root) { brast.root }

    it { is_expected.to be_a(described_class::RootNode) }
    it { expect(root.span).to be_nil }
    it { expect(root.parent).to be_nil }
    it { expect(root.sub_code_blocks).to match(programs: root.programs, failures: root.failures) }
    it { expect(root.programs.parent).to equal(root) }
    it { expect(root.programs.sub_code_block_name).to eq(:programs) }

    context "when two programs are inserted before the terminal node of programs" do
      before { [first_program, second_program].each { brast.root.programs.insert_before(it) } }

      it { expect(root.programs.before).to equal(second_program) }
      it { expect(second_program.before).to equal(first_program) }
      it { expect(first_program.before).to equal(root.programs) }
    end
  end

  describe "#inspect" do
    subject { brast.inspect }

    it { is_expected.to eq("#<BareRubyAST>") }
  end

  describe "#pretty_print" do
    subject { PP.pp(brast, +"") }

    it { is_expected.to eq("#<BareRubyAST>\n") }
  end

  describe "BeginNode.new" do
    subject(:node) { described_class::BeginNode.new(span:, else_present:) }

    context "without an else clause" do
      let(:else_present) { false }

      it { expect(node.sub_code_blocks).not_to have_key(:else_clause) }
      it { expect(node.else_clause).to be_nil }
    end

    context "with an empty else clause" do
      let(:else_present) { true }

      it { expect(node.else_clause.after).to equal(node.else_clause) }
    end
  end

  describe "BeginNode#duplicate" do
    subject(:copy) { original.duplicate }

    let(:original) { described_class::BeginNode.new(span:, else_present:) }

    context "without an else clause" do
      let(:else_present) { false }

      it { expect(copy.sub_code_blocks).not_to have_key(:else_clause) }
      it { expect(copy.else_clause).to be_nil }
    end

    context "with an empty else clause" do
      let(:else_present) { true }

      it { expect(copy.else_clause).not_to equal(original.else_clause) }
      it { expect(copy.else_clause.parent).to equal(copy) }
      it { expect(copy.else_clause.before).to equal(copy.else_clause) }
      it { expect(copy.else_clause.after).to equal(copy.else_clause) }
    end
  end

  describe "RescueNode#duplicate" do
    subject(:copy) { original.duplicate }

    context "with the variable defined in the rescue clause" do
      let(:e) { described_class::VariableDefinitionNode.new(span:, name: :e) }
      let(:original) { with_children(described_class::RescueNode.new(span:, variable: e), variables: [e]) }

      it { expect(copy.variable).to equal(copy.variables.after) }
    end
  end

  describe "#to_tree" do
    subject(:tree) { brast.to_tree }

    it { expect(tree.fetch(:kind)).to eq(:root) }
    it { expect(tree.fetch(:line)).to be_nil }
    it { expect(tree.fetch(:fields)).to be_empty }
    it { expect(tree.fetch(:blocks).fetch(:programs)).to eq({ reachable: nil, children: [] }) }

    context "with two programs" do
      before { with_children(brast.root, programs: [first_program, second_program]) }

      let(:programs) { tree.dig(:blocks, :programs, :children) }

      it { expect(programs.map { it.fetch(:id) }).to match([first_program.object_id, second_program.object_id]) }
      it { expect(programs.first.fetch(:fields)).to eq({ path: "a.rb", completes: nil }) }
      it { expect(programs.first.fetch(:line)).to eq(span.start_line) }
    end

    context "with a program scope" do
      before { with_children(brast.root, programs: [program]) }

      let(:program) { with_children(first_program, scope: [scope]) }
      let(:scope) { with_children(described_class::ScopeNode.new(span:), variables:, body:) }
      let(:variables) { [] }
      let(:program_tree) { tree.dig(:blocks, :programs, :children, 0) }
      let(:scope_tree) { program_tree.dig(:blocks, :scope, :children, 0) }
      let(:statements) { scope_tree.dig(:blocks, :body, :children) }

      context "with a begin expression" do
        let(:body) { [expression] }
        let(:expression) { described_class::BeginNode.new(span:, else_present:) }
        let(:begin_tree) { statements.first }

        context "without an else clause" do
          let(:else_present) { false }

          it { expect(begin_tree.fetch(:blocks)).not_to have_key(:else_clause) }
          it { expect(begin_tree.fetch(:fields).fetch(:else_clause)).to be_nil }
        end

        context "with an empty unreachable else clause" do
          before { expression.else_clause.reachable = false }

          let(:else_present) { true }
          let(:else_block) { begin_tree.fetch(:blocks).fetch(:else_clause) }

          it { expect(else_block.fetch(:children)).to be_empty }
          it { expect(else_block.fetch(:reachable)).to be(false) }
          it { expect(begin_tree.fetch(:fields)).not_to have_key(:else_clause) }
        end
      end

      context "with a yield that can invoke either of two blocks" do
        before { invocation.callees = [second_block, first_block] }

        let(:definition) { described_class::VariableDefinitionNode.new(span:, name: nil) }
        let(:variables) { [definition] }
        let(:first_block) { described_class::BlockNode.new(span:, trailing_comma: false, return_variable: nil) }
        let(:second_block) { described_class::BlockNode.new(span:, trailing_comma: false, return_variable: nil) }
        let(:invocation) { described_class::YieldNode.new(span:, block_parameter: definition) }
        let(:body) { [first_block, second_block, invocation] }
        let(:fields) { statements.last.fetch(:fields) }
        let(:parameter_id) { scope_tree.dig(:blocks, :variables, :children, 0).fetch(:id) }

        it { expect(fields.fetch(:block_parameter)).to eq(parameter_id) }
        it { expect(fields.fetch(:callees)).to match([statements[1].fetch(:id), statements[0].fetch(:id)]) }
      end
    end
  end

  describe "#dump" do
    subject { brast.dump }

    context "with two programs" do
      before { with_children(brast.root, programs: [first_program, second_program]) }

      let(:expected_text) { <<~YAML }
        ---
        node: {kind: root}
        programs:
        - node: {kind: program, line: 1, fields: {path: {string: a.rb}}}
        - node: {kind: program, line: 1, fields: {path: {string: b.rb}}}
      YAML

      it { is_expected.to eq(expected_text) }
    end
  end

  describe ".load" do
    subject(:loaded) { described_class.load(text) }

    context "with the dump of a program whose types InferTypes decided" do
      let(:text) { <<~YAML }
        ---
        node: {kind: root}
        programs:
        - node: {kind: program, line: 1, fields: {path: {string: main.rb}}}
          scope:
          - node: {kind: scope, line: 1}
            variables:
            - node: {kind: variable_definition, fields: {name: self, type: Object}}
            - node: {kind: variable_definition, id: 1, fields: {name: a, type: Int32}}
            body:
            - node: {kind: write, line: 1}
              target:
              - node: {kind: local_variable_target, line: 1, fields: {variable: {ref: 1}}}
              value:
              - node: {kind: integer, line: 1, fields: {value: 2147483647}}
      YAML

      it { expect(loaded.dump).to eq(text) }
    end
  end

  describe "#inspect_text" do
    subject { brast.inspect_text }

    let(:one) { described_class::IntegerNode.new(span:, value: 1) }
    let(:two) { described_class::IntegerNode.new(span:, value: 2) }
    let(:argument_one) { with_children(described_class::ArgumentNode.new(span:, name: nil), value: [one]) }
    let(:receiver) { described_class::ConstantReadNode.new(span:, name: :R, qualified: false) }
    let(:qualifier) { described_class::ConstantReadNode.new(span:, name: :A, qualified: false) }
    let(:program_node) { described_class::ProgramNode.new(span:, path:) }
    let(:program_variables) { [] }
    let(:program_scope_node) { described_class::ScopeNode.new(span:) }
    let(:program_scope) { with_children(program_scope_node, variables: program_variables, body: statements) }
    let(:program) { with_children(program_node, scope: [program_scope]) }
    let(:programs) { [program] }

    before { programs.each { brast.root.programs.insert_before(it) } }

    let(:source_header) { <<~TEXT.chomp }
      root
        programs
          program path="main.rb" @1
            scope
              scope @1
                body
    TEXT

    context "without programs" do
      let(:programs) { [] }

      let(:expected_text) { <<~TEXT }
        root
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with two programs without statements" do
      let(:programs) { [first_program, second_program] }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="a.rb" @1
            program path="b.rb" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with nodes that start on line 2 and end on line 3" do
      let(:span) { super().with(start_line: 2, end_line: 3) }
      let(:statements) { [described_class::StatementsNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @2
              scope
                scope @2
                  body
                    statements @2
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with statements in statements" do
      let(:inner_statements) { described_class::StatementsNode.new(span:) }
      let(:statements) { [with_children(described_class::StatementsNode.new(span:), body: [inner_statements])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    statements @1
                      body
                        statements @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a nil literal" do
      let(:statements) { [described_class::NilNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    nil @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a true literal" do
      let(:statements) { [described_class::TrueNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    true @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a false literal" do
      let(:statements) { [described_class::FalseNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an integer literal" do
      let(:statements) { [one] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a float literal" do
      let(:statements) { [described_class::FloatNode.new(span:, value: "1.5")] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    float value="1.5" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a string literal" do
      let(:statements) { [described_class::StringNode.new(span:, value: "a".b.freeze)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    string value="a" @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a symbol literal" do
      let(:statements) { [described_class::SymbolNode.new(span:, value: :a)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    symbol value=a @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an interpolated string" do
      let(:text) { described_class::StringNode.new(span:, value: "a".b.freeze) }
      let(:statements) { [with_children(described_class::InterpolatedStringNode.new(span:), parts: [text, one])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    interpolated_string @1
                      parts
                        string value="a" @1
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an array literal" do
      let(:statements) { [with_children(described_class::ArrayNode.new(span:), elements: [one, two])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    array @1
                      elements
                        integer value=1 @1
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a range literal" do
      let(:range) { described_class::RangeNode.new(span:, exclude_end: false) }
      let(:statements) { [with_children(range, left: [one], right: [two])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    range exclude_end=false @1
                      left
                        integer value=1 @1
                      right
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an endless range literal that excludes its end" do
      let(:range) { described_class::RangeNode.new(span:, exclude_end: true) }
      let(:statements) { [with_children(range, left: [one])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    range exclude_end=true @1
                      left
                        integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a scope that defines variables" do
      let(:self_definition) { described_class::VariableDefinitionNode.new(span:, name: :self) }
      let(:x) { described_class::VariableDefinitionNode.new(span:, name: :x) }
      let(:y) { described_class::VariableDefinitionNode.new(span:, name: :y) }
      let(:scope) { described_class::ScopeNode.new(span:) }

      context "when the body reads one of them" do
        let(:read) { described_class::LocalVariableReadNode.new(span:, variable: x) }
        let(:statements) { [with_children(scope, variables: [self_definition, x], body: [read])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      scope @1
                        variables
                          variable_definition name=self @1
                          variable_definition #1 name=x @1
                        body
                          local_variable_read variable=#1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "when the body reads them in the reverse order of their definitions" do
        let(:read_y) { described_class::LocalVariableReadNode.new(span:, variable: y) }
        let(:read_x) { described_class::LocalVariableReadNode.new(span:, variable: x) }
        let(:statements) { [with_children(scope, variables: [x, y], body: [read_y, read_x])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      scope @1
                        variables
                          variable_definition #1 name=x @1
                          variable_definition #2 name=y @1
                        body
                          local_variable_read variable=#2 @1
                          local_variable_read variable=#1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "when a statement before the scope reads one of them" do
        let(:read) { described_class::LocalVariableReadNode.new(span:, variable: x) }
        let(:statements) { [read, with_children(scope, variables: [x])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      local_variable_read variable=#1 @1
                      scope @1
                        variables
                          variable_definition #1 name=x @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with a nameless variable definition with a type" do
      let(:definition) { described_class::VariableDefinitionNode.new(span:, name: nil) }
      let(:statements) { [definition.tap { it.type = :Int32 }] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    variable_definition type=Int32 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a read of an instance variable" do
      let(:statements) { [described_class::InstanceVariableReadNode.new(span:, name: :@a)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    instance_variable_read name=@a @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a read of an instance variable with a type" do
      let(:read) { described_class::InstanceVariableReadNode.new(span:, name: :@a) }
      let(:statements) { [read.tap { it.type = :Int32 }] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    instance_variable_read name=@a type=Int32 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a read of a class variable with the owners it looked up" do
      let(:read) { described_class::ClassVariableReadNode.new(span:, name: :@@a) }
      let(:statements) { [read.tap { it.owners = %i[Bar Foo] }] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class_variable_read name=@@a owners=[:Bar, :Foo] @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a read of a constant with the owners it looked up" do
      let(:read) { described_class::ConstantReadNode.new(span:, name: :X, qualified: false) }
      let(:statements) { [read.tap { it.owners = %i[Foo Object] }] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    constant_read name=X qualified=false owners=[:Foo, :Object] @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a read of a constant without owners" do
      let(:read) { described_class::ConstantReadNode.new(span:, name: :X, qualified: false) }
      let(:statements) { [read.tap { it.owners = [] }] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    constant_read name=X qualified=false owners=[] @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a read of a constant qualified by another constant" do
      let(:constant) { described_class::ConstantReadNode.new(span:, name: :B, qualified: true) }
      let(:statements) { [with_children(constant, receiver: [qualifier])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    constant_read name=B qualified=true @1
                      receiver
                        constant_read name=A qualified=false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a read of a constant from the top level with ::" do
      let(:statements) { [described_class::ConstantReadNode.new(span:, name: :A, qualified: true)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    constant_read name=A qualified=true @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an instance variable as a target" do
      let(:statements) { [described_class::InstanceVariableTargetNode.new(span:, name: :@a)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    instance_variable_target name=@a @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an instance variable as a target with a type" do
      let(:target) { described_class::InstanceVariableTargetNode.new(span:, name: :@a) }
      let(:statements) { [target.tap { it.type = :Int32 }] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    instance_variable_target name=@a type=Int32 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a class variable as a target with the owners it looked up" do
      let(:target) { described_class::ClassVariableTargetNode.new(span:, name: :@@a) }
      let(:statements) { [target.tap { it.owners = %i[Bar Foo] }] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    class_variable_target name=@@a owners=[:Bar, :Foo] @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a constant as a target with the owners it looked up" do
      let(:target) { described_class::ConstantTargetNode.new(span:, name: :X, qualified: false) }
      let(:statements) { [target.tap { it.owners = %i[Foo Object] }] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    constant_target name=X qualified=false owners=[:Foo, :Object] @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a constant qualified by another constant as a target" do
      let(:target) { described_class::ConstantTargetNode.new(span:, name: :B, qualified: true) }
      let(:statements) { [with_children(target, receiver: [qualifier])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    constant_target name=B qualified=true @1
                      receiver
                        constant_read name=A qualified=false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an attribute as a target" do
      let(:target) { described_class::AttributeTargetNode.new(span:, name: :x, safe_navigation: false) }
      let(:statements) { [with_children(target, receiver: [receiver])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    attribute_target name=x safe_navigation=false @1
                      receiver
                        constant_read name=R qualified=false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an index as a target" do
      let(:target) { described_class::IndexTargetNode.new(span:) }
      let(:statements) { [with_children(target, receiver: [receiver], arguments: [argument_one])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    index_target @1
                      receiver
                        constant_read name=R qualified=false @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with an assignment of 1 to an instance variable" do
      let(:target) { described_class::InstanceVariableTargetNode.new(span:, name: :@x) }

      context "by =" do
        let(:statements) { [with_children(described_class::WriteNode.new(span:), target: [target], value: [one])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      write @1
                        target
                          instance_variable_target name=@x @1
                        value
                          integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "by +=" do
        let(:write) { described_class::OperatorWriteNode.new(span:, binary_operator: :+) }
        let(:statements) { [with_children(write, target: [target], value: [one])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      operator_write binary_operator=+ @1
                        target
                          instance_variable_target name=@x @1
                        value
                          integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "by ||=" do
        let(:statements) { [with_children(described_class::OrWriteNode.new(span:), target: [target], value: [one])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      or_write @1
                        target
                          instance_variable_target name=@x @1
                        value
                          integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "by &&=" do
        let(:statements) { [with_children(described_class::AndWriteNode.new(span:), target: [target], value: [one])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      and_write @1
                        target
                          instance_variable_target name=@x @1
                        value
                          integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with a keyword argument a: 2 and a block argument &b" do
      let(:keyword_argument) { with_children(described_class::ArgumentNode.new(span:, name: :a), value: [two]) }
      let(:block_value) { described_class::InstanceVariableReadNode.new(span:, name: :@b) }
      let(:block_argument) { with_children(described_class::BlockArgumentNode.new(span:), expression: [block_value]) }
      let(:arguments) { { arguments: [argument_one, keyword_argument], block: [block_argument] } }

      context "on a safe navigation call with a receiver and a positional argument 1" do
        let(:call_attributes) { { span:, name: :m, safe_navigation: true, forwarding: false, attribute_write: false } }
        let(:call) { described_class::CallNode.new(**call_attributes) }
        let(:statements) { [with_children(call, receiver: [receiver], **arguments)] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      call name=m safe_navigation=true forwarding=false attribute_write=false @1
                        receiver
                          constant_read name=R qualified=false @1
                        arguments
                          argument @1
                            value
                              integer value=1 @1
                          argument name=a @1
                            value
                              integer value=2 @1
                        block
                          block_argument @1
                            expression
                              instance_variable_read name=@b @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "on super with a positional argument 1" do
        let(:super_node) { described_class::SuperNode.new(span:, forwarding: false) }
        let(:statements) { [with_children(super_node, **arguments)] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      super forwarding=false @1
                        arguments
                          argument @1
                            value
                              integer value=1 @1
                          argument name=a @1
                            value
                              integer value=2 @1
                        block
                          block_argument @1
                            expression
                              instance_variable_read name=@b @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "on yield with a positional argument 1" do
        let(:block_definition) { described_class::VariableDefinitionNode.new(span:, name: nil) }
        let(:program_variables) { [block_definition] }
        let(:yield_node) { described_class::YieldNode.new(span:, block_parameter: block_definition) }
        let(:statements) { [with_children(yield_node, arguments: [argument_one, keyword_argument])] }

        let(:expected_text) { <<~TEXT }
          root
            programs
              program path="main.rb" @1
                scope
                  scope @1
                    variables
                      variable_definition #1 @1
                    body
                      yield block_parameter=#1 @1
                        arguments
                          argument @1
                            value
                              integer value=1 @1
                          argument name=a @1
                            value
                              integer value=2 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with a call that forwards its arguments with ..." do
      let(:call_attributes) { { span:, name: :m, safe_navigation: false, forwarding: true, attribute_write: false } }
      let(:statements) { [described_class::CallNode.new(**call_attributes)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    call name=m safe_navigation=false forwarding=true attribute_write=false @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a call whose paths of nil arguments reach a native method and no method" do
      let(:return_variable) { described_class::VariableDefinitionNode.new(span:, name: nil).tap { it.type = :Int } }
      let(:scope) { with_children(described_class::ScopeNode.new(span:), variables: [return_variable]) }
      let(:native_names) { { name: :+, kind: :native_def, function: :add, namespace: nil } }
      let(:method_attributes) { { span:, **native_names, forwarding: false, return_variable: } }
      let(:definition) { with_children(described_class::MethodDefinitionNode.new(**method_attributes), body: [scope]) }
      let(:argument_two) { with_children(described_class::ArgumentNode.new(span:, name: nil), value: [two]) }
      let(:row_path) { described_class::NilArgumentPathNode.new(span:, nil_arguments: [0], callee: definition) }
      let(:raising_path) { described_class::NilArgumentPathNode.new(span:, nil_arguments: [1], callee: nil) }
      let(:call_attributes) { { span:, name: :+, safe_navigation: false, forwarding: false, attribute_write: false } }
      let(:call) { described_class::CallNode.new(**call_attributes) }
      let(:arguments) { [argument_one, argument_two] }
      let(:nil_argument_paths) { [row_path, raising_path] }
      let(:statements) { [definition, with_children(call, arguments:, nil_argument_paths:)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition #1 name=+ kind=native_def function=add forwarding=false return_variable=#2 @1
                      body
                        scope @1
                          variables
                            variable_definition #2 type=Int @1
                    call name=+ safe_navigation=false forwarding=false attribute_write=false @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
                        argument @1
                          value
                            integer value=2 @1
                      nil_argument_paths
                        nil_argument_path nil_arguments=[0] callee=#1 @1
                        nil_argument_path nil_arguments=[1] @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a primitive call" do
      let(:primitive_call) { described_class::PrimitiveCallNode.new(span:, name: :array_store) }
      let(:statements) { [with_children(primitive_call, arguments: [argument_one])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    primitive_call name=array_store @1
                      arguments
                        argument @1
                          value
                            integer value=1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a proc call that forwards its arguments with ..." do
      let(:statements) { [described_class::ProcCallNode.new(span:, forwarding: true)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    proc_call forwarding=true @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a new instance that forwards its arguments with ..." do
      let(:statements) { [described_class::NewInstanceNode.new(span:, forwarding: true)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    new_instance forwarding=true @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a raise exception that forwards its arguments with ..." do
      let(:statements) { [described_class::RaiseExceptionNode.new(span:, forwarding: true)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    raise_exception forwarding=true @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a variable as the condition" do
      let(:condition) { receiver }
      let(:if_node) { described_class::IfNode.new(span:) }

      context "in an if with both branches" do
        let(:statements) { [with_children(if_node, predicate: [condition], statements: [one], subsequent: [two])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      if @1
                        predicate
                          constant_read name=R qualified=false @1
                        statements
                          integer value=1 @1
                        subsequent
                          integer value=2 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "in an if whose true branch is marked reachable and whose false branch is marked not reachable" do
        let(:statements) { [with_children(if_node, predicate: [condition], statements: [one], subsequent: [two])] }

        before do
          if_node.statements.reachable = true
          if_node.subsequent.reachable = false
        end

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      if @1
                        predicate
                          constant_read name=R qualified=false @1
                        statements reachable=true
                          integer value=1 @1
                        subsequent reachable=false
                          integer value=2 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "in an if without the true branch" do
        let(:statements) { [with_children(if_node, predicate: [condition], subsequent: [two])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      if @1
                        predicate
                          constant_read name=R qualified=false @1
                        subsequent
                          integer value=2 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "in an unless with an else branch" do
        let(:unless_node) { described_class::UnlessNode.new(span:) }
        let(:statements) { [with_children(unless_node, predicate: [condition], statements: [one], else_clause: [two])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      unless @1
                        predicate
                          constant_read name=R qualified=false @1
                        statements
                          integer value=1 @1
                        else_clause
                          integer value=2 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "in a case with a when clause followed by else" do
        let(:when_node) { with_children(described_class::WhenNode.new(span:), conditions: [one], statements: [two]) }
        let(:else_value) { described_class::NilNode.new(span:) }
        let(:sub_code_blocks) { { predicate: [condition], conditions: [when_node], else_clause: [else_value] } }
        let(:statements) { [with_children(described_class::CaseNode.new(span:), **sub_code_blocks)] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      case @1
                        predicate
                          constant_read name=R qualified=false @1
                        conditions
                          when @1
                            conditions
                              integer value=1 @1
                            statements
                              integer value=2 @1
                        else_clause
                          nil @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "in a while loop" do
        let(:while_node) { described_class::WhileNode.new(span:, begin_modifier: false) }
        let(:statements) { [with_children(while_node, predicate: [condition], statements: [one])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      while begin_modifier=false @1
                        predicate
                          constant_read name=R qualified=false @1
                        statements
                          integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "in an until loop that tests after its body" do
        let(:until_node) { described_class::UntilNode.new(span:, begin_modifier: true) }
        let(:statements) { [with_children(until_node, predicate: [condition], statements: [one])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      until begin_modifier=true @1
                        predicate
                          constant_read name=R qualified=false @1
                        statements
                          integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with the value of the subject of a case" do
      let(:statements) { [described_class::CaseSubjectNode.new(span:)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    case_subject @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a short-circuit and" do
      let(:statements) { [with_children(described_class::AndNode.new(span:), left: [one], right: [two])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    and @1
                      left
                        integer value=1 @1
                      right
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a short-circuit or" do
      let(:statements) { [with_children(described_class::OrNode.new(span:), left: [one], right: [two])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    or @1
                      left
                        integer value=1 @1
                      right
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a for loop" do
      let(:x) { described_class::VariableDefinitionNode.new(span:, name: :x) }
      let(:program_variables) { [x] }
      let(:for_node) { described_class::ForNode.new(span:, variable: x) }
      let(:collection) { with_children(described_class::ArrayNode.new(span:), elements: [one]) }
      let(:statements) { [with_children(for_node, collection: [collection], statements: [two])] }

      let(:expected_text) { <<~TEXT }
        root
          programs
            program path="main.rb" @1
              scope
                scope @1
                  variables
                    variable_definition #1 name=x @1
                  body
                    for variable=#1 @1
                      collection
                        array @1
                          elements
                            integer value=1 @1
                      statements
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a jump in the body of a loop" do
      let(:while_node) { described_class::WhileNode.new(span:, begin_modifier: false) }
      let(:statements) { [with_children(while_node, statements: [jump])] }

      context "for a break that passes a value" do
        let(:jump) { with_children(described_class::BreakNode.new(span:, target: while_node), value: [one]) }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      while #1 begin_modifier=false @1
                        statements
                          break target=#1 @1
                            value
                              integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "for a next that passes a value" do
        let(:jump) { with_children(described_class::NextNode.new(span:, target: while_node), value: [one]) }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      while #1 begin_modifier=false @1
                        statements
                          next target=#1 @1
                            value
                              integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with a return without a value at the top level" do
      let(:statements) { [described_class::ReturnNode.new(span:, target: nil)] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    return @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a retry in a rescue clause" do
      let(:begin_node) { described_class::BeginNode.new(span:, else_present: false) }
      let(:rescue_node) { described_class::RescueNode.new(span:, variable: nil) }
      let(:retry_node) { described_class::RetryNode.new(span:, target: begin_node) }
      let(:rescue_clause) { with_children(rescue_node, statements: [retry_node]) }
      let(:statements) { [with_children(begin_node, rescue_clauses: [rescue_clause])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    begin #1 @1
                      rescue_clauses
                        rescue @1
                          statements
                            retry target=#1 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a begin that has a rescue clause" do
      let(:begin_node) { described_class::BeginNode.new(span:, else_present:) }
      let(:body) { receiver }
      let(:name) { :StandardError }
      let(:exception) { described_class::ConstantReadNode.new(span:, name:, qualified: false) }
      let(:rescue_clause) { with_children(rescue_node, exceptions: [exception], statements: [one]) }

      let(:rescue_node) { described_class::RescueNode.new(span:, variable: nil) }

      context "with a variable, else and ensure" do
        let(:else_present) { true }
        let(:e) { described_class::VariableDefinitionNode.new(span:, name: :e) }
        let(:program_variables) { [e] }
        let(:rescue_node) { described_class::RescueNode.new(span:, variable: e) }
        let(:ensure_value) { described_class::NilNode.new(span:) }
        let(:clauses) { { rescue_clauses: [rescue_clause], else_clause: [two], ensure_clause: [ensure_value] } }
        let(:statements) { [with_children(begin_node, statements: [body], **clauses)] }

        let(:expected_text) { <<~TEXT }
          root
            programs
              program path="main.rb" @1
                scope
                  scope @1
                    variables
                      variable_definition #1 name=e @1
                    body
                      begin @1
                        statements
                          constant_read name=R qualified=false @1
                        rescue_clauses
                          rescue variable=#1 @1
                            exceptions
                              constant_read name=StandardError qualified=false @1
                            statements
                              integer value=1 @1
                        else_clause
                          integer value=2 @1
                        ensure_clause
                          nil @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with an empty else clause before ensure" do
        let(:else_present) { true }
        let(:clauses) { { rescue_clauses: [rescue_clause], ensure_clause: [two] } }
        let(:statements) { [with_children(begin_node, statements: [body], **clauses)] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      begin @1
                        statements
                          constant_read name=R qualified=false @1
                        rescue_clauses
                          rescue @1
                            exceptions
                              constant_read name=StandardError qualified=false @1
                            statements
                              integer value=1 @1
                        else_clause
                        ensure_clause
                          integer value=2 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with nil in the else clause" do
        let(:else_present) { true }
        let(:nil_node) { described_class::NilNode.new(span:) }
        let(:clauses) { { rescue_clauses: [rescue_clause], else_clause: [nil_node] } }
        let(:statements) { [with_children(begin_node, statements: [body], **clauses)] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      begin @1
                        statements
                          constant_read name=R qualified=false @1
                        rescue_clauses
                          rescue @1
                            exceptions
                              constant_read name=StandardError qualified=false @1
                            statements
                              integer value=1 @1
                        else_clause
                          nil @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "without a variable" do
        let(:else_present) { false }
        let(:statements) { [with_children(begin_node, statements: [body], rescue_clauses: [rescue_clause])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      begin @1
                        statements
                          constant_read name=R qualified=false @1
                        rescue_clauses
                          rescue @1
                            exceptions
                              constant_read name=StandardError qualified=false @1
                            statements
                              integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "with a variable defined in the rescue clause and the class the clause catches" do
        let(:else_present) { false }
        let(:e) { described_class::VariableDefinitionNode.new(span:, name: :e) }
        let(:rescue_node) { described_class::RescueNode.new(span:, variable: e) }
        let(:rescue_clause) { with_children(rescue_node, exceptions: [exception], variables: [e], statements: [one]) }
        let(:statements) { [with_children(begin_node, statements: [body], rescue_clauses: [rescue_clause])] }

        before { rescue_node.exception_class = :ArgumentError }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      begin @1
                        statements
                          constant_read name=R qualified=false @1
                        rescue_clauses
                          rescue variable=#1 exception_class=ArgumentError @1
                            exceptions
                              constant_read name=StandardError qualified=false @1
                            variables
                              variable_definition #1 name=e @1
                            statements
                              integer value=1 @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with a rescue modifier" do
      let(:rescue_modifier) { described_class::RescueModifierNode.new(span:) }
      let(:statements) { [with_children(rescue_modifier, expression: [one], rescue_expression: [two])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    rescue_modifier @1
                      expression
                        integer value=1 @1
                      rescue_expression
                        integer value=2 @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end

    context "with a definition whose body is a scope" do
      let(:constant) { described_class::ConstantReadNode.new(span:, name: :C, qualified: false) }
      let(:outer_constant) { described_class::ConstantReadNode.new(span:, name: :A, qualified: false) }
      let(:x) { described_class::VariableDefinitionNode.new(span:, name: :x) }
      let(:parameter) { described_class::ParameterNode.new(span:, variable: x) }
      let(:return_variable) { described_class::VariableDefinitionNode.new(span:, name: nil) }
      let(:method_names) { { name: :m, kind: :def, function: nil, namespace: nil } }
      let(:method_attributes) { { span:, **method_names, forwarding: false, return_variable: } }
      let(:scope_variables) { [] }
      let(:scope) { with_children(described_class::ScopeNode.new(span:), variables: scope_variables, body: [constant]) }

      context "for a class with a superclass" do
        let(:definition) { described_class::ClassNode.new(span:) }
        let(:superclass) { described_class::ConstantReadNode.new(span:, name: :B, qualified: false) }
        let(:sub_code_blocks) { { constant_path: [outer_constant], superclass: [superclass], body: [scope] } }
        let(:statements) { [with_children(definition, **sub_code_blocks)] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      class @1
                        constant_path
                          constant_read name=A qualified=false @1
                        superclass
                          constant_read name=B qualified=false @1
                        body
                          scope @1
                            body
                              constant_read name=C qualified=false @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "for a module" do
        let(:definition) { described_class::ModuleNode.new(span:) }
        let(:statements) { [with_children(definition, constant_path: [outer_constant], body: [scope])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      module @1
                        constant_path
                          constant_read name=A qualified=false @1
                        body
                          scope @1
                            body
                              constant_read name=C qualified=false @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "for the singleton class of self" do
        let(:definition) { described_class::SingletonClassNode.new(span:) }
        let(:expression) { receiver }
        let(:statements) { [with_children(definition, expression: [expression], body: [scope])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      singleton_class @1
                        expression
                          constant_read name=R qualified=false @1
                        body
                          scope @1
                            body
                              constant_read name=C qualified=false @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "for a method on self with required, optional, keyword and block parameters" do
        let(:definition) { described_class::MethodDefinitionNode.new(**method_attributes) }
        let(:a) { described_class::VariableDefinitionNode.new(span:, name: :a) }
        let(:b) { described_class::VariableDefinitionNode.new(span:, name: :b) }
        let(:c) { described_class::VariableDefinitionNode.new(span:, name: :c) }
        let(:d) { described_class::VariableDefinitionNode.new(span:, name: :d) }
        let(:scope_variables) { [a, b, c, d, return_variable] }
        let(:required) { described_class::ParameterNode.new(span:, variable: a) }
        let(:optional) { with_children(described_class::ParameterNode.new(span:, variable: b), value: [one]) }
        let(:keyword) { with_children(described_class::ParameterNode.new(span:, variable: c), value: [two]) }
        let(:block_parameter) { described_class::ParameterNode.new(span:, variable: d) }
        let(:parameters) { { positional_parameters: [required, optional], keyword_parameters: [keyword] } }
        let(:sub_code_blocks) { { receiver: [receiver], **parameters, block_parameter: [block_parameter] } }
        let(:statements) { [with_children(definition, **sub_code_blocks, body: [scope])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      method_definition name=m kind=def forwarding=false return_variable=#5 @1
                        receiver
                          constant_read name=R qualified=false @1
                        positional_parameters
                          parameter variable=#1 @1
                          parameter variable=#2 @1
                            value
                              integer value=1 @1
                        keyword_parameters
                          parameter variable=#3 @1
                            value
                              integer value=2 @1
                        block_parameter
                          parameter variable=#4 @1
                        body
                          scope @1
                            variables
                              variable_definition #1 name=a @1
                              variable_definition #2 name=b @1
                              variable_definition #3 name=c @1
                              variable_definition #4 name=d @1
                              variable_definition #5 @1
                            body
                              constant_read name=C qualified=false @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "for a method that forwards its arguments with ..." do
        let(:definition) { described_class::MethodDefinitionNode.new(**method_attributes, forwarding: true) }
        let(:scope_variables) { [return_variable] }
        let(:statements) { [with_children(definition, body: [scope])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      method_definition name=m kind=def forwarding=true return_variable=#1 @1
                        body
                          scope @1
                            variables
                              variable_definition #1 @1
                            body
                              constant_read name=C qualified=false @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "for a block with a trailing comma and a block local variable" do
        let(:definition) { described_class::BlockNode.new(span:, trailing_comma: true, return_variable:) }
        let(:y) { described_class::VariableDefinitionNode.new(span:, name: :y) }
        let(:scope_variables) { [x, y, return_variable] }
        let(:statements) { [with_children(definition, positional_parameters: [parameter], body: [scope])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      block trailing_comma=true return_variable=#2 @1
                        positional_parameters
                          parameter variable=#1 @1
                        body
                          scope @1
                            variables
                              variable_definition #1 name=x @1
                              variable_definition name=y @1
                              variable_definition #2 @1
                            body
                              constant_read name=C qualified=false @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end

      context "for a lambda" do
        let(:definition) { described_class::LambdaNode.new(span:, return_variable:) }
        let(:scope_variables) { [x, return_variable] }
        let(:statements) { [with_children(definition, positional_parameters: [parameter], body: [scope])] }

        let(:expected_text) { <<~TEXT }
          #{source_header}
                      lambda return_variable=#2 @1
                        positional_parameters
                          parameter variable=#1 @1
                        body
                          scope @1
                            variables
                              variable_definition #1 name=x @1
                              variable_definition #2 @1
                            body
                              constant_read name=C qualified=false @1
        TEXT

        it { is_expected.to eq(expected_text) }
      end
    end

    context "with a native method definition with a namespace whose return value has a type" do
      let(:return_variable) { described_class::VariableDefinitionNode.new(span:, name: nil).tap { it.type = :Int } }
      let(:scope) { with_children(described_class::ScopeNode.new(span:), variables: [return_variable]) }
      let(:native_names) { { name: :+, kind: :native_def, function: :add, namespace: "BareRuby::Integer" } }
      let(:method_attributes) { { span:, **native_names, forwarding: false, return_variable: } }
      let(:definition) { described_class::MethodDefinitionNode.new(**method_attributes) }
      let(:statements) { [with_children(definition, body: [scope])] }

      let(:expected_text) { <<~TEXT }
        #{source_header}
                    method_definition name=+ kind=native_def function=add namespace="BareRuby::Integer" forwarding=false \
        return_variable=#1 @1
                      body
                        scope @1
                          variables
                            variable_definition #1 type=Int @1
      TEXT

      it { is_expected.to eq(expected_text) }
    end
  end
end
