# frozen_string_literal: true

require "tmpdir"
require_relative "../../../../support/brast_tree"

RSpec.describe BareRuby::Compiler::Pass::ASTIR::CreateBareRubyAST do
  around { |example| Dir.mktmpdir { |directory| Dir.chdir(directory) { example.run } } }

  before { File.write("main.rb", source) }

  describe "#run" do
    subject(:dump) { described_class.new(compile_context("main.rb")).run.result.dump }

    let(:fixtures_path) { "../../../../fixtures/bareruby/compiler/pass/ast_ir/create_bareruby_ast" }
    let(:fixtures) { File.expand_path(fixtures_path, __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with an empty source" do
      let(:fixture) { "empty_source" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with nil" do
      let(:fixture) { "nil" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with true" do
      let(:fixture) { "true" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with false" do
      let(:fixture) { "false" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an integer literal" do
      let(:fixture) { "integer_literal" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a float literal" do
      let(:fixture) { "float_literal" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a string literal" do
      let(:fixture) { "string_literal" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a symbol literal" do
      let(:fixture) { "symbol_literal" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with statements on two lines" do
      let(:fixture) { "statements_on_two_lines" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an assignment to a local variable and a read of it" do
      let(:fixture) { "assignment_to_local_variable_and_read" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments to two local variables" do
      let(:fixture) { "assignments_to_two_local_variables" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an operator assignment to a local variable" do
      let(:fixture) { "operator_assignment_to_local_variable" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an or-assignment to a local variable" do
      let(:fixture) { "or_assignment_to_local_variable" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an and-assignment to a local variable" do
      let(:fixture) { "and_assignment_to_local_variable" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call without a receiver or arguments" do
      let(:fixture) { "call_without_receiver_or_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call with positional arguments" do
      let(:fixture) { "call_with_positional_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call with a receiver" do
      let(:fixture) { "call_with_receiver" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a binary operator" do
      let(:fixture) { "binary_operator" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a safe navigation call" do
      let(:fixture) { "safe_navigation_call" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call with a positional and a keyword argument" do
      let(:fixture) { "call_with_positional_and_keyword_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a string with interpolated statements and an instance variable" do
      let(:fixture) { "string_with_interpolated_statements_and_instance_variable" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with adjacent string literals" do
      let(:fixture) { "adjacent_string_literals" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with adjacent string literals with interpolation" do
      let(:fixture) { "adjacent_string_literals_with_interpolation" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an array literal" do
      let(:fixture) { "array_literal" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a range literal" do
      let(:fixture) { "range_literal" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an endless range literal that excludes its end" do
      let(:fixture) { "endless_range_literal_that_excludes_its_end" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with reads of an instance variable, a class variable and a global variable" do
      let(:fixture) { "reads_of_instance_class_and_global_variables" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with reads of a constant, a qualified constant and a constant from the top level" do
      let(:fixture) { "reads_of_constants" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments to an instance variable, a class variable and a global variable" do
      let(:fixture) { "assignments_to_instance_class_and_global_variables" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with operator assignments to an instance variable, a class variable and a global variable" do
      let(:fixture) { "operator_assignments_to_instance_class_and_global_variables" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with or-assignments to an instance variable, a class variable and a global variable" do
      let(:fixture) { "or_assignments_to_instance_class_and_global_variables" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with and-assignments to an instance variable, a class variable and a global variable" do
      let(:fixture) { "and_assignments_to_instance_class_and_global_variables" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments to a constant, a qualified constant and a constant from the top level" do
      let(:fixture) { "assignments_to_constants" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with operator assignments to a constant, a qualified constant and a constant from the top level" do
      let(:fixture) { "operator_assignments_to_constants" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with or-assignments to a constant, a qualified constant and a constant from the top level" do
      let(:fixture) { "or_assignments_to_constants" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with and-assignments to a constant, a qualified constant and a constant from the top level" do
      let(:fixture) { "and_assignments_to_constants" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with assignments to an attribute and an index" do
      let(:fixture) { "assignments_to_attribute_and_index" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with operator, or- and and-assignments to an attribute" do
      let(:fixture) { "operator_or_and_and_assignments_to_attribute" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with operator, or- and and-assignments to an index" do
      let(:fixture) { "operator_or_and_and_assignments_to_index" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a class with a superclass whose body reads a constant" do
      let(:fixture) { "class_with_superclass_whose_body_reads_constant" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a class whose name is qualified" do
      let(:fixture) { "class_whose_name_is_qualified" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a module whose body reads a constant" do
      let(:fixture) { "module_whose_body_reads_constant" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with the singleton class of self whose body reads a constant" do
      let(:fixture) { "singleton_class_of_self_whose_body_reads_constant" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method with required, optional, keyword and block parameters" do
      let(:fixture) { "method_with_required_optional_keyword_and_block_parameters" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method on self" do
      let(:fixture) { "method_on_self" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that forwards its arguments with ..." do
      let(:fixture) { "method_that_forwards_its_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a native method definition with the type of self" do
      let(:fixture) { "native_method_definition_with_type_of_self" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a native method definition that returns nil without the type of self" do
      let(:fixture) { "native_method_definition_that_returns_nil_without_type_of_self" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a native method definition that declares the exceptions it raises" do
      let(:fixture) { "native_method_definition_that_declares_exceptions" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a built-in method definition" do
      let(:fixture) { "built_in_method_definition" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a primitive call" do
      let(:fixture) { "primitive_call" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a proc call that forwards the arguments of its method with ..." do
      let(:fixture) { "proc_call_that_forwards_arguments_of_its_method" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a new instance that forwards the arguments of its method with ..." do
      let(:fixture) { "new_instance_that_forwards_arguments_of_its_method" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a raise exception that forwards the arguments of its method with ..." do
      let(:fixture) { "raise_exception_that_forwards_arguments_of_its_method" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a raise exception that passes an argument" do
      let(:fixture) { "raise_exception_that_passes_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an if with elsif and else" do
      let(:fixture) { "if_with_elsif_and_else" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a modifier if" do
      let(:fixture) { "modifier_if" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a conditional operator" do
      let(:fixture) { "conditional_operator" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an unless with else" do
      let(:fixture) { "unless_with_else" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a case with a value, a when clause with two conditions and else" do
      let(:fixture) { "case_with_value_when_clause_with_two_conditions_and_else" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a case without a value" do
      let(:fixture) { "case_without_value" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with short-circuit operators" do
      let(:fixture) { "short_circuit_operators" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a while loop" do
      let(:fixture) { "while_loop" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an until loop" do
      let(:fixture) { "until_loop" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a for loop" do
      let(:fixture) { "for_loop" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call with a block with parameters and a block local variable" do
      let(:fixture) { "call_with_block_with_parameters_and_block_local_variable" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call with a block with a trailing comma after its parameter" do
      let(:fixture) { "call_with_block_with_trailing_comma_after_its_parameter" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a block that reads a local variable and a constant from outside it" do
      let(:fixture) { "block_that_reads_local_variable_and_constant_from_outside_it" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a call with a block argument" do
      let(:fixture) { "call_with_block_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a lambda" do
      let(:fixture) { "lambda" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super with a positional, a keyword and a block argument" do
      let(:fixture) { "super_with_positional_keyword_and_block_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super without arguments and parentheses with a block in a method with parameters" do
      let(:fixture) { "super_without_arguments_with_block_in_method_with_parameters" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super without arguments and parentheses in a method that forwards its arguments with ..." do
      let(:fixture) { "super_without_arguments_in_method_that_forwards_its_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super without arguments and parentheses at the top level and in the body of a class" do
      let(:fixture) { "super_without_arguments_at_top_level_and_in_class_body" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with super with and without a block in methods with and without a block parameter" do
      let(:fixture) { "super_with_and_without_block_in_methods_with_and_without_block_parameter" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with yield with a positional and a keyword argument in a method without a block parameter" do
      let(:fixture) { "yield_in_method_without_block_parameter" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with yield in a block in a method with a block parameter" do
      let(:fixture) { "yield_in_block_in_method_with_block_parameter" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with block parameters without names in a method, a block and a lambda" do
      let(:fixture) { "block_parameters_without_names" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with block_given? in a method without a block parameter" do
      let(:fixture) { "block_given_in_method_without_block_parameter" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with block_given? at the top level" do
      let(:fixture) { "block_given_at_top_level" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method that forwards its arguments to a call and super with ..." do
      let(:fixture) { "method_that_forwards_its_arguments_to_call_and_super" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with break with a value and next without a value in a loop" do
      let(:fixture) { "break_with_value_and_next_without_value_in_loop" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with return with a value in a method" do
      let(:fixture) { "return_with_value_in_method" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with break and return in a block in a method" do
      let(:fixture) { "break_and_return_in_block_in_method" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with break in the default value of a block parameter in a loop" do
      let(:fixture) { "break_in_default_value_of_block_parameter_in_loop" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with break in the default value of a lambda parameter in a loop" do
      let(:fixture) { "break_in_default_value_of_lambda_parameter_in_loop" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with return in a lambda" do
      let(:fixture) { "return_in_lambda" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with return at the top level" do
      let(:fixture) { "return_at_top_level" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with begin with a rescue clause with a variable, else and ensure" do
      let(:fixture) { "begin_with_rescue_clause_with_variable_else_and_ensure" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a begin expression that rescues an exception without an else clause" do
      let(:fixture) { "begin_that_rescues_without_else_clause" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a begin expression that rescues an exception with an empty else clause" do
      let(:fixture) { "begin_that_rescues_with_empty_else_clause" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a begin expression that rescues an exception with nil in the else clause" do
      let(:fixture) { "begin_that_rescues_with_nil_in_else_clause" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a begin expression that rescues an exception with an empty else clause before ensure" do
      let(:fixture) { "begin_that_rescues_with_empty_else_clause_before_ensure" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an empty ensure clause" do
      let(:fixture) { "empty_ensure_clause" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with an empty else clause in a method body" do
      let(:fixture) { "empty_else_clause_in_method_body" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with begin with two rescue clauses" do
      let(:fixture) { "begin_with_two_rescue_clauses" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a method whose body has a rescue clause" do
      let(:fixture) { "method_whose_body_has_rescue_clause" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with begin without rescue or ensure as the value of an assignment" do
      let(:fixture) { "begin_without_rescue_or_ensure_as_value_of_assignment" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a loop that tests its condition after its body" do
      let(:fixture) { "loop_that_tests_its_condition_after_its_body" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with a rescue modifier" do
      let(:fixture) { "rescue_modifier" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with parenthesized statements as the value of an assignment" do
      let(:fixture) { "parenthesized_statements_as_value_of_assignment" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with parenthesized statements as an argument" do
      let(:fixture) { "parenthesized_statements_as_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with keyword arguments with two parenthesized statements, one and none" do
      let(:fixture) { "parenthesized_statements_as_keyword_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with block arguments with two parenthesized statements, one and none" do
      let(:fixture) { "parenthesized_statements_as_block_arguments" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with empty parentheses and an empty begin after other statements" do
      let(:fixture) { "empty_parentheses_and_empty_begin_after_other_statements" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with empty parentheses and an empty begin as default values" do
      let(:fixture) { "empty_parentheses_and_empty_begin_as_default_values" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with empty parentheses before ::" do
      let(:fixture) { "empty_parentheses_before_double_colon" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  # Long examples keep all checks for one input together so the compiler runs once per input.
  describe "#run read by to_tree" do
    include BrastTree

    subject(:tree) { described_class.new(compile_context("main.rb")).run.result.to_tree }

    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:statements) { children(scope, :body) }

    context "with a native method definition whose types are paths of constants" do
      let(:source) { <<~RUBY }
        Primitive.native_def :swap, function: :swap, returns: ::Led, parameters: { self: Board::Led, other: ::Board::Led }
      RUBY

      let(:scope_node) { children(statements.fetch(0), :body).fetch(0) }
      let(:types) { children(scope_node, :variables).to_h { [it[:fields].fetch(:name), it[:fields].fetch(:type)] } }

      it { expect(types).to eq({ self: :"Board::Led", other: :"::Board::Led", nil => :"::Led" }) }
    end

    context "with native method definitions before and after Primitive.namespace = and with namespace:" do
      let(:source) { <<~RUBY }
        class Led
          Primitive.native_def :on, function: :on, returns: nil, parameters: {}
          Primitive.namespace = "Board::Led"
          Primitive.native_def :off, function: :off, returns: nil, parameters: {}
          Primitive.native_def :flip, function: :flip, namespace: "Board::Flip", returns: nil, parameters: {}
          Primitive.native_def :dim, function: :dim, returns: nil, parameters: {}
          Primitive.builtin_def :fade, returns: nil, parameters: {}
          def blink = nil
        end
      RUBY

      let(:led_scope) { children(statements.fetch(0), :body).fetch(0) }
      let(:definitions) { children(led_scope, :body) }
      let(:namespaces) { definitions.to_h { [it[:fields].fetch(:name), it[:fields].fetch(:namespace)] } }

      let(:row_namespaces) { { on: nil, off: "Board::Led", flip: "Board::Flip", dim: "Board::Led" } }
      let(:expected_namespaces) { { **row_namespaces, fade: nil, blink: nil } }

      it { expect(namespaces).to eq(expected_namespaces) }
    end

    context "with native method definitions in a nested class and a reopened class after Primitive.namespace =" do
      let(:source) { <<~RUBY }
        class Led
          Primitive.namespace = "Board::Led"
          class Color
            Primitive.native_def :red, function: :red, returns: nil, parameters: {}
          end
          Primitive.native_def :on, function: :on, returns: nil, parameters: {}
        end
        class Led
          Primitive.native_def :off, function: :off, returns: nil, parameters: {}
        end
      RUBY

      let(:definitions) { nodes_of_kind(tree, :method_definition) }
      let(:namespaces) { definitions.to_h { [it[:fields].fetch(:name), it[:fields].fetch(:namespace)] } }

      it { expect(namespaces).to eq({ red: nil, on: "Board::Led", off: nil }) }
    end

    context "with yield in the default values of methods with a block parameter" do
      let(:source) { <<~RUBY }
        def f(x = yield, &b) = x
        def g(x = yield, &) = x
        def h(x: yield, &b) = x
        def i(x: yield, &) = x
      RUBY

      let(:method_scopes) { statements.map { |method| children(method, :body).fetch(0) } }
      let(:block_parameters) { statements.map { |method| children(method, :block_parameter).fetch(0) } }
      let(:yield_nodes) { statements.map { |method| nodes_of_kind(method, :yield).fetch(0) } }
      let(:block_variables) { block_parameters.map { |parameter| parameter[:fields].fetch(:variable) } }
      let(:f_b_definition) { children(method_scopes.fetch(0), :variables).fetch(2) }
      let(:h_b_definition) { children(method_scopes.fetch(2), :variables).fetch(2) }

      it do
        expect(statements.map { |method| children(method, :block_parameter).size }).to eq([1, 1, 1, 1])
        expect(method_scopes.map { |scope| children(scope, :variables).size }).to eq([4, 4, 4, 4])
        expect(block_parameters.map { |parameter| parameter[:line] }).to eq([1, 2, 3, 4])

        expect(f_b_definition[:fields].fetch(:name)).to eq(:b)
        expect(block_variables.fetch(0)).to eql(f_b_definition.fetch(:id))
        expect(h_b_definition[:fields].fetch(:name)).to eq(:b)
        expect(block_variables.fetch(2)).to eql(h_b_definition.fetch(:id))

        expect(yield_nodes.map { |node| node[:fields].fetch(:block_parameter) }).to eq(block_variables)
      end
    end

    context "with block_given? and super in the default values of methods with a block parameter" do
      let(:source) { <<~RUBY }
        def f(x = block_given?, &b) = x
        def g(x = super(), &b) = x
        def h(x = super, &) = x
      RUBY

      let(:method_scopes) { statements.map { |method| children(method, :body).fetch(0) } }
      let(:block_parameters) { statements.map { |method| children(method, :block_parameter).fetch(0) } }

      it do
        expect(statements.map { |method| children(method, :block_parameter).size }).to eq([1, 1, 1])
        expect(method_scopes.map { |scope| children(scope, :variables).size }).to eq([4, 4, 4])
        expect(block_parameters.map { |parameter| parameter[:line] }).to eq([1, 2, 3])
      end
    end

    context "with super without arguments and parentheses in the default values of methods" do
      let(:source) { <<~RUBY }
        def f(a, x = super, y = 5, k: 1) = x
        def g(a, x = 1, k: super, j: 2) = k
        def h(x = super, z, k:) = x
        def i(x = f(1) { super }, y = 5) = x
      RUBY

      let(:method_scopes) { statements.map { |method| children(method, :body).fetch(0) } }
      let(:variables) { method_scopes.flat_map { |method_scope| children(method_scope, :variables) } }
      let(:variable_names) { variables.to_h { |variable| [variable.fetch(:id), variable[:fields].fetch(:name)] } }
      let(:super_nodes) { statements.map { |method| nodes_of_kind(method, :super).fetch(0) } }
      let(:argument_lists) { super_nodes.map { |super_node| children(super_node, :arguments) } }
      let(:arguments) { argument_lists.flatten }
      let(:read_nodes) { arguments.map { |argument| children(argument, :value).fetch(0) } }
      let(:read_names) { read_nodes.map { |node| variable_names.fetch(node[:fields].fetch(:variable)) } }

      it do
        expect(argument_lists.map(&:size)).to eq([4, 4, 3, 2])
        expect(arguments.map { |argument| argument[:fields].fetch(:name) })
          .to eq([nil, nil, nil, :k, nil, nil, :k, :j, nil, nil, :k, nil, nil])
        expect(read_nodes.map { |node| node[:kind] }).to all(eq(:local_variable_read))
        expect(read_names).to eq(%i[a x y k a x k j x z k x y])
      end
    end

    context "with ... in a call after another argument and in a call in a block" do
      let(:source) { <<~RUBY }
        def f(a, ...)
          g(a, ...)
          h { g(...) }
        end
      RUBY

      let(:f_method) { statements.fetch(0) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:f_parameter) { children(f_method, :block_parameter).fetch(0) }
      let(:g_call) { children(f_method_scope, :body).fetch(0) }
      let(:h_call) { children(f_method_scope, :body).fetch(1) }
      let(:h_block) { children(h_call, :block).fetch(0) }
      let(:h_block_scope) { children(h_block, :body).fetch(0) }
      let(:g_call2) { children(h_block_scope, :body).fetch(0) }
      let(:block_arguments) { [g_call, g_call2].flat_map { children(it, :block) } }
      let(:reads) { block_arguments.flat_map { children(it, :expression) } }

      it { expect(children(f_method, :block_parameter).size).to eq(1) }
      it { expect(children(g_call, :arguments).size).to eq(1) }
      it { expect(children(g_call2, :arguments)).to be_empty }
      it { expect(block_arguments.map { it[:kind] }).to eq(%i[block_argument block_argument]) }
      it { expect(block_arguments.map { it[:line] }).to eql([2, 3]) }
      it { expect(reads.map { it[:fields].fetch(:variable) }).to eql([f_parameter[:fields].fetch(:variable)] * 2) }
    end

    context "with & without an expression in a call, in a call in a block and in super" do
      let(:source) { <<~RUBY }
        def f(&) = g(&)
        def h(&)
          g { g(&) }
          super(&)
        end
      RUBY

      let(:f_method) { statements.fetch(0) }
      let(:f_method_scope) { children(f_method, :body).fetch(0) }
      let(:f_parameter) { children(f_method, :block_parameter).fetch(0) }
      let(:f_call) { children(f_method_scope, :body).fetch(0) }
      let(:block_argument_node) { children(f_call, :block).fetch(0) }
      let(:local_variable_read_node) { children(block_argument_node, :expression).fetch(0) }
      let(:h_method) { statements.fetch(1) }
      let(:h_method_scope) { children(h_method, :body).fetch(0) }
      let(:h_parameter) { children(h_method, :block_parameter).fetch(0) }
      let(:outer_call) { children(h_method_scope, :body).fetch(0) }
      let(:block_scope) { children(children(outer_call, :block).fetch(0), :body).fetch(0) }
      let(:inner_call) { children(block_scope, :body).fetch(0) }
      let(:block_argument_node2) { children(inner_call, :block).fetch(0) }
      let(:local_variable_read_node2) { children(block_argument_node2, :expression).fetch(0) }
      let(:super_node) { children(h_method_scope, :body).fetch(1) }
      let(:block_argument_node3) { children(super_node, :block).fetch(0) }
      let(:local_variable_read_node3) { children(block_argument_node3, :expression).fetch(0) }

      it do # rubocop:disable Metrics/BlockLength
        expect(children(f_method, :block_parameter).size).to eq(1)
        expect(children(f_method_scope, :variables).size).to eq(3)
        expect(children(f_call, :block).size).to eq(1)

        expect(block_argument_node[:kind]).to eq(:block_argument)
        expect(block_argument_node[:line]).to eql(1)
        expect(block_argument_node[:fields].compact).to be_empty
        expect(populated_blocks(block_argument_node).keys).to contain_exactly(:expression)
        expect(children(block_argument_node, :expression).size).to eq(1)

        expect(local_variable_read_node[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node[:line]).to eql(1)
        expect(local_variable_read_node[:fields].compact.size).to eq(1)
        expect(local_variable_read_node[:fields].fetch(:variable)).to eql(f_parameter[:fields].fetch(:variable))
        expect(populated_blocks(local_variable_read_node)).to be_empty

        expect(children(h_method, :block_parameter).size).to eq(1)
        expect(children(h_method_scope, :variables).size).to eq(3)

        expect(block_argument_node2[:kind]).to eq(:block_argument)
        expect(block_argument_node2[:line]).to eql(3)
        expect(children(block_argument_node2, :expression).size).to eq(1)

        expect(local_variable_read_node2[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node2[:line]).to eql(3)
        expect(local_variable_read_node2[:fields].fetch(:variable)).to eql(h_parameter[:fields].fetch(:variable))

        expect(super_node[:kind]).to eq(:super)
        expect(block_argument_node3[:kind]).to eq(:block_argument)
        expect(block_argument_node3[:line]).to eql(4)
        expect(children(block_argument_node3, :expression).size).to eq(1)

        expect(local_variable_read_node3[:kind]).to eq(:local_variable_read)
        expect(local_variable_read_node3[:line]).to eql(4)
        expect(local_variable_read_node3[:fields].fetch(:variable)).to eql(h_parameter[:fields].fetch(:variable))
      end
    end

    context "with a retry in a block in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          [1].each { retry }
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:3: Invalid retry/) }
    end

    context "with a retry in a lambda in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          -> { retry }
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:3: Invalid retry/) }
    end

    context "with a retry in a for loop in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          for i in [1]
            retry
          end
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:4: Invalid retry/) }
    end

    context "with a retry in an ensure clause in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          begin
          ensure
            retry
          end
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:5: Invalid retry/) }
    end

    context "with a retry in a rescue clause in a block in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          [1].each do
            begin
            rescue
              retry
            end
          end
        end
      RUBY

      let(:inner_begin_node) { nodes_of_kind(tree, :begin).fetch(1) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(inner_begin_node.fetch(:id)) }
    end

    context "with a retry in a while loop in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          while true
            retry
          end
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id)) }
    end

    context "with a retry in an else clause in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          begin
          rescue
          else
            retry
          ensure
          end
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id)) }
    end

    context "with a retry in the rescue expression of a rescue modifier" do
      let(:source) { "1 rescue retry" }

      let(:rescue_modifier_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(rescue_modifier_node.fetch(:id)) }
    end

    context "with a retry in the rescue expression of a rescue modifier in a block" do
      let(:source) { "[1].each { 1 rescue retry }" }

      let(:rescue_modifier_node) { nodes_of_kind(tree, :rescue_modifier).fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(rescue_modifier_node.fetch(:id)) }
    end

    context "with a retry in the rescue expression of a rescue modifier in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          1 rescue retry
        end
      RUBY

      let(:rescue_modifier_node) { nodes_of_kind(tree, :rescue_modifier).fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(rescue_modifier_node.fetch(:id)) }
    end

    context "with a retry before the rescue of a rescue modifier in a rescue clause" do
      let(:source) { <<~RUBY }
        begin
        rescue
          retry rescue 1
        end
      RUBY

      let(:begin_node) { statements.fetch(0) }
      let(:retry_node) { nodes_of_kind(tree, :retry).fetch(0) }

      it { expect(retry_node[:fields].fetch(:target)).to eql(begin_node.fetch(:id)) }
    end

    context "with an assignment to a constant in a method" do
      let(:source) { <<~RUBY }
        def never
          KEPT = 1
        end
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, "main.rb:2: dynamic constant assignment") }
    end

    context "with a method definition without an end" do
      let(:source) { <<~RUBY }
        def unclosed
          1
      RUBY

      it { expect { tree }.to raise_error(BareRuby::Compiler::Error, /\Amain\.rb:1: expected an `end`/) }
    end

    context "with parenthesized statements as the receiver of a call" do
      let(:source) { "(1; 2).m" }
      let(:receiver_nodes) { children(statements.fetch(0), :receiver) }
      let(:body_nodes) { children(receiver_nodes.fetch(0), :body) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
      it { expect(body_nodes.map { it[:fields].fetch(:value) }).to match([1, 2]) }
    end

    context "with begin with two statements as the receiver of a call" do
      let(:source) { "begin; 1; 2; end.m" }
      let(:receiver_nodes) { children(statements.fetch(0), :receiver) }
      let(:body_nodes) { children(receiver_nodes.fetch(0), :body) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
      it { expect(body_nodes.map { it[:fields].fetch(:value) }).to match([1, 2]) }
    end

    context "with one parenthesized statement as the receiver of a call" do
      let(:source) { "(1).m" }
      let(:receiver_nodes) { children(statements.fetch(0), :receiver) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:integer]) }
    end

    context "with empty parentheses as the receiver of a call" do
      let(:source) { "().m" }
      let(:receiver_nodes) { children(statements.fetch(0), :receiver) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
      it { expect(children(receiver_nodes.fetch(0), :body)).to be_empty }
    end

    context "with parenthesized statements as the receiver of an assignment to an attribute" do
      let(:source) { "(1; 2).m = 3" }
      let(:target_node) { children(statements.fetch(0), :target).fetch(0) }
      let(:receiver_nodes) { children(target_node, :receiver) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
    end

    context "with parenthesized statements as the receiver of an assignment to an index" do
      let(:source) { "(1; 2)[0] = 3" }
      let(:target_node) { children(statements.fetch(0), :target).fetch(0) }
      let(:receiver_nodes) { children(target_node, :receiver) }

      it { expect(receiver_nodes.map { it[:kind] }).to match([:statements]) }
    end
  end
end
