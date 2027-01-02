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

    let(:fixtures_path) { "fixtures/bareruby/compiler/pass/brast/infer_types/type_inferrer/infer/instances" }
    let(:fixtures) { File.expand_path("../../../../../../../#{fixtures_path}", __dir__) }
    let(:source) { File.read(File.join(fixtures, "#{fixture}.rb")) }
    let(:expected_dump) { File.read(File.join(fixtures, "#{fixture}.dump.yml")) }

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with instance variables of an object that its methods and an included module assign and read" do
      let(:fixture) { "instance_variables_that_methods_and_included_module_assign_and_read" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with attribute declarations of a class and of a module it includes" do
      let(:fixture) { "attribute_declarations_of_class_and_included_module" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with a class variable that a class body, its methods and its singleton class body assign and read" do
      let(:fixture) { "class_variable_that_class_body_methods_and_singleton_class_body_use" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with a class variable of a module that the classes including it assign and read" do
      let(:fixture) { "class_variable_of_module_that_including_classes_use" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with a class whose initialize receives a positional and a keyword argument" do
      let(:fixture) { "class_whose_initialize_receives_positional_and_keyword_argument" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with a class that does not define initialize" do
      let(:fixture) { "class_that_does_not_define_initialize" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with two classes that create their objects" do
      let(:fixture) { "two_classes_that_create_their_objects" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with Object.new" do
      let(:fixture) { "object_new" }

      it { is_expected.to eq(expected_dump) }
    end

    context "with Class#new that creates an object through Primitive.new_instance " \
            "with classes whose initialize does not take the arguments of new" do
      let(:fixture) { "classes_whose_initialize_does_not_take_arguments_of_new" }

      it { is_expected.to eq(expected_dump) }
    end
  end

  describe "#infer read by to_tree" do
    include BrastTree

    subject(:tree) { bareruby_ast.to_tree }

    let(:program) { children(tree, :programs).fetch(0) }
    let(:scope) { children(program, :scope).fetch(0) }
    let(:variable_definitions) { children(scope, :variables) }

    context "with Class#new that creates an object through Primitive.new_instance" do
      let(:class_new_prelude) { <<~RUBY }
        class BasicObject
          def initialize; end
        end
        class Object < BasicObject
        end
        class Class
          def new(...)
            Primitive.new_instance(...)
          end
        end
      RUBY

      context "with a block that initialize yields to" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(n)
              @v = yield(n)
            end
            def v = @v
          end
          x = Foo.new(1) { |a| a }
          y = x.v
        RUBY

        let(:yields) { nodes_of_kind(tree, :yield) }
        let(:block) { nodes_of_kind(tree, :block).fetch(0) }
        let(:reads) { nodes_of_kind(block, :local_variable_read) }

        it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Foo Int32]) }
        it { expect(yields.map { it[:fields].fetch(:type) }).to eq(%i[Int32]) }
        it { expect(reads.map { it[:fields].fetch(:type) }).to eq(%i[Int32]) }
      end

      context "with a block that breaks out of new" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(flag)
              yield if flag
            end
          end
          x = Foo.new(true) { break nil }
        RUBY

        it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Foo?]) }
      end

      context "with a block that always breaks out of new" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize
              @v = yield
            end
          end
          x = Foo.new { break 2 }
        RUBY

        let(:new_method) { nodes_of_kind(tree, :method_definition).find { it[:fields][:name] == :new } }
        let(:result) { children(children(new_method, :body).fetch(0), :variables).fetch(1) }

        it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Int32]) }
        it { expect(result[:fields].fetch(:type)).to eq(:never) }
      end

      context "with an initialize that creates another object of its class" do
        let(:source) { <<~RUBY }
          #{class_new_prelude}class Foo
            def initialize(flag)
              @next = flag ? Foo.new(false) : nil
            end
            def next = @next
          end
          x = Foo.new(true)
          y = x.next
        RUBY

        it { expect(variable_definitions.map { it[:fields].fetch(:type) }).to eq(%i[Object Foo Foo?]) }
      end
    end
  end
end
